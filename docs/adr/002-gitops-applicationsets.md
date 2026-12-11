# ADR-002 — Pull-based GitOps with ApplicationSets and per-environment sync policies

**Status:** accepted

## Context

Push-based deploys (`kubectl`/`helm` from CI) need cluster credentials in CI, make drift invisible, and leave no single record of what is running where.

## Decision

- CI publishes an image and **commits the new tag** to `gitops/apps/stg/<service>/values.yaml`. It never calls the Kubernetes API.
- Argo CD reconciles the cluster from Git.
- Two **ApplicationSets** use the Git *directory* generator, so every folder under `gitops/apps/<env>/` becomes an Application automatically:
  - `platform-stg`: automated sync with prune and self-heal.
  - `platform-prod`: no automated sync.
- Production changes go through `promote.yml`, which opens a PR copying the staging tag to production. Merge + manual Sync are two separate human gates.
- An `AppProject` limits what these Applications may create (namespaced app resources only) and where (stg, prod).

## Consequences

- ✅ Git history is the deployment log; rollback is `git revert`.
- ✅ Onboarding a service requires no Argo CD UI work.
- ✅ Self-heal reverts manual `kubectl edit` changes in staging.
- ⚠️ CI must handle concurrent tag bumps — solved with a `concurrency` group and a pull-rebase retry loop.
- ⚠️ Storing app config and platform config in one repo is fine at this size; at larger scale the `gitops/` folder would move to its own repository with its own access controls.
