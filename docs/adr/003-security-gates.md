# ADR-003 — Security gates and tool choices

**Status:** accepted

## Context

Security scanning that only produces reports gets ignored. Scanning that blocks everything gets disabled. The gates need to be strict where findings are actionable and informative where they are noisy.

## Decision

| Gate | Tool | When | Blocking? |
|---|---|---|---|
| SAST | Semgrep (`p/default`, ERROR severity) | every PR and merge | yes |
| SCA | Trivy filesystem scan | every PR and merge | yes, HIGH/CRITICAL with a fix available |
| Image scan | Trivy image scan | before push | yes, HIGH/CRITICAL with a fix available |
| DAST | OWASP ZAP baseline | merge to main + weekly | report only (demo apps) |

- SAST and SCA results are uploaded as SARIF to GitHub code scanning, so findings appear on the PR and in the Security tab.
- `ignore-unfixed` keeps the gate actionable: a developer can always resolve a blocking finding by upgrading.
- Images are only pushed **after** they pass the image scan, so nothing unscanned reaches the registry.

## Why open-source tools here

In enterprise environments the same stages typically call Fortify (SAST/DAST), Sonatype Nexus IQ (SCA) and SonarQube. Those require licences, so this public repo uses open-source equivalents with the same placement in the pipeline. Swapping tools changes one reusable workflow, not every service.

## Consequences

- ✅ Vulnerable dependencies and base images are caught before merge.
- ⚠️ New CVEs published after merge are only caught on the next build or the weekly DAST run; a scheduled registry rescan would close that gap (see roadmap).
