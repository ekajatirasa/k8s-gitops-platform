#!/usr/bin/env bash
# Spin up the whole platform on a local k3d cluster:
#   k3d (3 nodes) -> Argo CD -> kube-prometheus-stack -> alerts/dashboards -> ApplicationSets
# Requirements: docker, k3d, kubectl, helm
set -euo pipefail

CLUSTER="${CLUSTER:-platform}"
ARGOCD_VERSION="${ARGOCD_VERSION:-v2.13.2}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

for bin in docker k3d kubectl helm; do
  command -v "$bin" >/dev/null || { echo "missing dependency: $bin" >&2; exit 1; }
done

log "Creating k3d cluster '${CLUSTER}' (1 server + 2 agents, ingress on localhost:80)"
if ! k3d cluster list "$CLUSTER" >/dev/null 2>&1; then
  k3d cluster create "$CLUSTER" --agents 2 -p "80:80@loadbalancer" --wait
fi
kubectl config use-context "k3d-${CLUSTER}"

log "Installing Argo CD ${ARGOCD_VERSION}"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl -n argocd rollout status deploy/argocd-applicationset-controller --timeout=300s

log "Installing kube-prometheus-stack (Prometheus, Alertmanager, Grafana)"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update >/dev/null
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace \
  -f "${ROOT}/observability/kube-prometheus-stack-values.yaml" \
  --wait --timeout 10m

log "Applying alert rules and Grafana dashboard"
kubectl apply -f "${ROOT}/observability/alerts/"
kubectl apply -f "${ROOT}/observability/dashboards/"

log "Registering the platform project and ApplicationSets"
kubectl apply -f "${ROOT}/gitops/argocd/"

ARGO_PWD="$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"

cat <<EOF

Platform is up.

  Argo CD   kubectl -n argocd port-forward svc/argocd-server 8443:443
            https://localhost:8443   user: admin   password: ${ARGO_PWD}
  Grafana   http://grafana.localtest.me          user: admin   password: admin
  Staging   http://orders.stg.localtest.me/api/orders
            http://catalog.stg.localtest.me/api/products

Staging apps sync automatically. Production apps wait for a manual Sync in Argo CD.
EOF
