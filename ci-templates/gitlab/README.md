# GitLab CI template

One shared template (`templates/pipeline.gitlab-ci.yml`) that service repositories `include` with four variables — see `examples/`.

- **build** — `build:node` or `build:dotnet`, selected by `SERVICE_RUNTIME`
- **security** — Semgrep SAST (reported to GitLab's Security tab via `--gitlab-sast`) and Trivy SCA, running in parallel with build (`needs: []`)
- **container** — build, Trivy image scan, push on the default branch only
- **deploy** — bump the image tag in the GitOps repository; Argo CD syncs it

Pinning `ref: v1` on the include keeps 100+ service pipelines stable while the template evolves.

> Illustrative only — the GitHub Actions workflows in `.github/workflows` are what actually runs in this repository.
