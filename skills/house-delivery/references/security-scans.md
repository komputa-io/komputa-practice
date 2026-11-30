# Template security-scan wiring

This reference documents how the Copier project template implements the security
scanning rules from [SKILL.md](../SKILL.md). Projects outside the template can
follow the same principles with their own scripts and forge primitives.

## Dependency vulnerability scan (every PR)

- `scripts/gate.sh` installs Trivy via `scripts/install-trivy.sh` using the
  pinned release and SHA-256 in `scripts/trivy.pin` (minimum 7-day release age;
  never v0.69.4 to v0.69.6, CVE-2026-33634).
- `scripts/update-deps.sh` proposes Trivy pin bumps in automated weekly PRs
  only after verifying the release checksum file's Sigstore/cosign signature
  and enforcing `min_age_days=7`.
- Rust projects run `cargo deny` installed via `scripts/install-cargo-deny.sh`.

## Secret scan (nightly)

- The `Secret scan nightly` job runs `scripts/trufflehog-scan.sh` across full
  git history with `--only-verified` and files deduplicated high-priority issues
  via `scripts/trufflehog-issues.sh`.

## Agentic `Security review` job (monthly / manual on `main`)

- `scripts/security-review.sh` runs Strix in source mode alongside the
  Cloudflare security-audit skill for services and apps.
- **Pins (`scripts/security.pin`):** pins `STRIX_VERSION`, the sandbox image by
  `@sha256:` digest (`STRIX_SANDBOX=ghcr.io/usestrix/strix-sandbox@sha256:...`),
  `CLOUDFLARE_SKILL_COMMIT`, and `PRICED_MODELS` (models whose pricing Strix's
  LiteLLM knows, so `--max-budget` cannot silently count spend as `$0`).
  Because this job holds an LLM key and a Docker socket, `scripts/update-deps.sh`
  does not auto-merge bumps to `scripts/security.pin` — open a PR after
  reviewing the changelog and verifying the 7-day cooldown and image digest.
- **Isolation and spend cap:** run Strix on a dedicated scan VM (never a shared
  container runner) with egress limited to the forge, LLM API and image/package
  registries. `--budget` (default `$40`) is mandatory; the script passes it to
  Strix as `--max-budget` and to Claude Code as `--max-budget-usd`, and sets
  `STRIX_TELEMETRY=0`.
- **Issue deduplication:** `scripts/security-issues.sh` opens one issue per
  confirmed finding, deduplicated by a fingerprint in the issue body.
- **Default-branch secret scoping:** a PR branch can edit its own workflow
  guard, so the real boundary is forge secret scoping:
  - **OneDev:** `odev secret set ... --branches main`
  - **GitHub:** a `security-review` environment restricted to the default
    branch, running only on private repos with a private-repo-only `security`
    runner.
