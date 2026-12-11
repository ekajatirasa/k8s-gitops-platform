# k8s-gitops-platform

[![ci-orders-api](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/ci-orders-api.yml/badge.svg)](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/ci-orders-api.yml)
[![ci-catalog-api](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/ci-catalog-api.yml/badge.svg)](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/ci-catalog-api.yml)
[![platform-checks](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/platform-checks.yml/badge.svg)](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/platform-checks.yml)
[![dast](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/dast.yml/badge.svg)](https://github.com/ekajatirasa/k8s-gitops-platform/actions/workflows/dast.yml)

A production-style delivery platform for microservices on Kubernetes: **reusable CI templates, DevSecOps gates, one generic Helm chart, and GitOps with Argo CD ApplicationSets** — runnable on a laptop with `make up`.

It mirrors the patterns I run day-to-day as a DevOps engineer on an on-prem RKE2 platform (20+ .NET/Node.js services), rebuilt from scratch with open-source tools and two small demo services so it can be shared publicly.

---

## Architecture

```mermaid
flowchart LR
    dev([Developer]) -->|PR / merge| gh[GitHub]

    subgraph CI["CI — GitHub Actions (reusable workflows)"]
        build[Build & test<br/>Node.js / .NET] --> sec[SAST: Semgrep<br/>SCA: Trivy fs]
        sec --> img[Build image<br/>Trivy image scan]
        img --> push[Push to GHCR<br/>tag = git SHA]
        push --> bump[Commit new tag to<br/>gitops/apps/stg]
    end

    gh --> build
    bump --> repo[(This repo<br/>gitops/)]

    subgraph K8s["Kubernetes (k3d locally / RKE2 at work)"]
        argo[Argo CD<br/>ApplicationSets] --> stg[stg namespace<br/>auto-sync]
        argo --> prod[prod namespace<br/>manual sync]
        prom[Prometheus + Grafana<br/>alerts & RED dashboard] -.scrapes.-> stg
        prom -.scrapes.-> prod
    end

    repo -->|pull| argo
    promote[promote.yml<br/>opens PR stg ➜ prod] --> repo
    dast[DAST: OWASP ZAP<br/>weekly + on main] -.-> gh
```

**CI never touches the cluster.** Pipelines only write an image tag to Git; Argo CD pulls the change. The cluster needs no inbound credentials from CI, and Git is the audit log of every deployment.

## Highlights

| | What | Why it matters |
|---|---|---|
| 🧩 | **Reusable "child" workflows** (`_build-node`, `_build-dotnet`, `_security`, `_container`, `_gitops-bump`) wired by a ~60-line "parent" per service | Adding a service doesn't mean copy-pasting a pipeline; fixing a stage fixes it everywhere |
| 🔐 | **DevSecOps gates before anything ships**: Semgrep SAST, Trivy SCA, Trivy image scan (fail on HIGH/CRITICAL), OWASP ZAP DAST; results in GitHub code scanning | Vulnerabilities are caught in the PR, not in production |
| ⎈ | **One generic Helm chart** for every service — Deployment, Service, Ingress, HPA, PDB, ServiceMonitor, probes, topology spread, non-root & read-only root FS | Services differ only by a small values file; best practices are on by default |
| 🔁 | **Argo CD ApplicationSets** generate one Application per `gitops/apps/<env>/<service>/` folder | Onboarding a service = adding one values file; no Argo CD clicks |
| 🚦 | **Environment promotion by PR**: staging auto-syncs; prod changes only via a reviewed PR **and** a manual sync | Two deliberate human gates before production; rollback = revert the PR |
| 📈 | **Observability baked in**: both services expose the same RED metric; alert rules (error ratio, p95 latency, crash loops) and a Grafana dashboard ship with the repo | Every new service gets dashboards and alerts for free |
| 🔀 | **Same pipeline on three CI platforms**: GitHub Actions (runs here), Azure DevOps and GitLab CI templates in `ci-templates/` | The design is portable; the tool is a detail |

## Repository layout

```
apps/
├── orders-api/              # Node.js 22 + Express, /metrics via prom-client, node:test
└── catalog-api/             # .NET 8 minimal API, dependency-free /metrics
charts/generic-service/      # the one Helm chart every service uses
gitops/
├── argocd/                  # AppProject + ApplicationSets (stg auto-sync, prod manual)
└── apps/<env>/<service>/    # one values.yaml per service per environment
.github/workflows/
├── _*.yml                   # reusable "child" workflows
├── ci-<service>.yml         # "parent" pipelines per service
├── promote.yml              # stg ➜ prod promotion PR
├── dast.yml                 # OWASP ZAP baseline scans
└── platform-checks.yml      # helm lint, kubeconform, yamllint, actionlint
ci-templates/
├── azure-devops/            # same design with `extends` templates
└── gitlab/                  # same design with `include`
observability/               # kube-prometheus-stack values, alerts, Grafana dashboard
scripts/bootstrap.sh         # one-shot local environment
docs/adr/                    # design decisions
```

## Pipeline behaviour

| Event | Build & test | SAST + SCA | Image build + scan | Push image | Deploy |
|---|:-:|:-:|:-:|:-:|---|
| Pull request | ✅ | ✅ | ✅ | — | — |
| Merge to `main` | ✅ | ✅ | ✅ | ✅ GHCR, tag = short SHA | **stg** automatically (Argo CD auto-sync) |
| `promote-to-prod` (manual) | — | — | — | — | Opens PR updating **prod** tag → merge → Sync in Argo CD |

## Run it locally

Requirements: Docker, [k3d](https://k3d.io), kubectl, Helm.

```bash
git clone https://github.com/ekajatirasa/k8s-gitops-platform.git
cd k8s-gitops-platform
make up        # k3d cluster + Argo CD + Prometheus/Grafana + both services
```

Then open `http://orders.stg.localtest.me/api/orders` and `http://grafana.localtest.me` (`localtest.me` always resolves to 127.0.0.1). `make down` removes everything.

**Forking this repo?** Replace `ekajatirasa` with your GitHub user in `gitops/`, push to `main` once so CI publishes the first images, and make the two GHCR packages public (or add an `imagePullSecret`).

Other targets: `make test`, `make lint`, `make template`.

## Rollback

Every deployment is a commit. To roll back staging or production, revert the commit (or the promotion PR) — Argo CD converges the cluster to the previous tag.

## Design decisions

- [ADR-001 — One generic Helm chart for all services](docs/adr/001-generic-helm-chart.md)
- [ADR-002 — Pull-based GitOps with ApplicationSets and per-environment sync policies](docs/adr/002-gitops-applicationsets.md)
- [ADR-003 — Security gates and tool choices](docs/adr/003-security-gates.md)

## How this maps to an enterprise setup

| Concern | In this repo | What I use at work |
|---|---|---|
| Kubernetes | k3d | RKE2 (on-prem) |
| CI | GitHub Actions | Azure DevOps, GitLab CI |
| Registry | GHCR | Harbor |
| SAST / SCA / DAST | Semgrep / Trivy / OWASP ZAP | Fortify SAST, Sonatype Nexus IQ, Fortify DAST, SonarQube |
| GitOps | Argo CD ApplicationSets | Argo CD |
| Observability | kube-prometheus-stack | Prometheus, Grafana, ELK, Datadog |

## Roadmap

- [ ] Sign images with cosign and verify signatures at admission (Kyverno)
- [ ] External Secrets Operator for runtime secrets
- [ ] Progressive delivery (canary) with Argo Rollouts and analysis on the RED metrics
- [ ] SLO-based burn-rate alerts instead of static thresholds
- [ ] Terraform module to run the same platform on a managed cloud cluster

---

Built by **Eka Jatirasa** — DevOps Engineer · [LinkedIn](https://www.linkedin.com/in/ekajatirasa)
