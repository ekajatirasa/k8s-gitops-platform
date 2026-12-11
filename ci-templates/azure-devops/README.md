# Azure DevOps templates

The same pipeline design as the GitHub Actions workflows in this repo, written for Azure DevOps Server / Services.

```
templates/
├── node-service.yml        # pipeline template for Node.js services
├── dotnet-service.yml      # pipeline template for .NET services
└── stages/
    ├── security.yml        # SAST + SCA (shared)
    ├── container.yml       # build, scan, push (shared)
    └── gitops-bump.yml     # write image tag to the GitOps repo (shared)
pipelines/
├── orders-api.yml          # service pipeline: extends node-service.yml
└── catalog-api.yml         # service pipeline: extends dotnet-service.yml
```

## How it's meant to be used

1. Put `templates/` in its own repository (e.g. `Platform/pipeline-templates`) and tag releases (`v1`, `v2`…).
2. Each service repo gets a ~20-line pipeline that `extends` a template, pinned to a tag.
3. Changing a stage (say, adding an image-signing step) is one PR to the template repo; services pick it up when they bump the tag.

## Why `extends` instead of copy-pasted YAML

- **One place to fix things.** With 20+ services, copy-pasted pipelines drift within weeks.
- **Guardrails.** `extends` templates can be enforced as *required templates* on protected environments, so a service cannot skip the security stage.
- **Version pinning.** Services move to a new template version deliberately, not by accident.

## Enterprise mapping

| Stage | Here | Typical enterprise tool |
|---|---|---|
| SAST | Semgrep | Fortify SAST, SonarQube |
| SCA | Trivy fs | Sonatype Nexus IQ |
| Registry | any | Harbor |
| Deploy | commit to GitOps repo | Argo CD on RKE2 |

> These templates are illustrative and are not executed by this GitHub repository; the GitHub Actions workflows under `.github/workflows` are the ones that run.
