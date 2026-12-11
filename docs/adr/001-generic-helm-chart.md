# ADR-001 — One generic Helm chart for all services

**Status:** accepted

## Context

With 20+ stateless HTTP services, per-service manifests drift: one service gets probes, another a PDB, a third forgets resource limits. Reviewing changes means reading near-identical YAML many times.

## Decision

All services deploy with `charts/generic-service`. A service is described only by its values file in `gitops/apps/<env>/<service>/values.yaml`.

Defaults encode the platform's standards so they apply without anyone remembering them:

- startup, liveness and readiness probes
- `maxUnavailable: 0` rolling updates and a PodDisruptionBudget
- topology spread across nodes
- non-root, read-only root filesystem, all capabilities dropped, no service-account token
- `image.tag` is **required** — a missing tag fails rendering instead of silently deploying `latest`

Optional features (Ingress, HPA, ServiceMonitor) are switched on per service.

## Consequences

- ✅ A standards change (e.g. adding a security context field) is one PR to the chart.
- ✅ Values files are short and reviewable; differences between stg and prod are obvious in a diff.
- ⚠️ Services with genuinely different needs (stateful workloads, sidecars, CronJobs) need either chart extensions or their own chart. The chart is intentionally scoped to stateless HTTP services.
