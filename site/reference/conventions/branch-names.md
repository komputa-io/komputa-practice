---
title: Branch names
description: Every branch is named kind/name. The nine kinds, the issue number on feat and fix, and what checks the name in CI and git hooks.
---

Every working branch is named `<kind>/<name>`. Consistent prefixes make pull request history scannable and tie feature and bug-fix branches directly to their tracking issues.

## The form

- `<kind>` is one of the nine kinds below.
- `<name>` uses lower-case letters, digits, hyphens, underscores, or dots starting with a letter or digit (`[a-z0-9][a-z0-9._-]*`; prefer words joined by `-`).
- A `feat` or `fix` branch starts with its issue number: `fix/312-spec-drift`, `feat/48-invoice-rounding`.
- The other kinds may carry an issue number, or omit it.
- Default branches (`main`, `master`) and detached `HEAD` are exempt.

| Kind | Use it for |
|---|---|
| `feat` | A change that adds or changes user-visible behaviour |
| `fix` | A fix for a defect |
| `docs` | Documentation only |
| `refactor` | Structural change with no behaviour change |
| `chore` | Upkeep: dependencies, config, tooling |
| `perf` | Speed, latency, or size improvement |
| `test` | Test changes only |
| `ci` | CI workflow or build-spec changes |
| `prune` | Reviewed removal of obsolete code or tests |

## Examples

Good:

- `feat/48-invoice-rounding`
- `fix/312-spec-drift`
- `docs/new-here-cta`
- `chore/bump-trivy`

Bad:

- `fix-login`: missing `<kind>/` prefix.
- `fix/login-bug`: `fix/` branch missing its issue number.
- `Feat/48-Sign-In`: upper-case characters.
- `feature/48-sign-in`: `feature` is not a valid kind.

Automated dependency bots (`dependabot/`, `renovate/`) keep their own prefixes.

## Failure output

`scripts/check-branch-name.sh` prints the exact violation and exits 1:

```text
check-branch-name: fix-login is not <kind>/<name> (kinds: feat fix docs refactor chore perf test ci prune)
check-branch-name: fix/login-bug must start with its issue number (<kind>/<N>-<slug>)
```

Rename a local branch with `git branch -m <new-name>` and continue.

## What holds it

- **CI and local git hooks:** `scripts/check-branch-name.sh` enforces this rule in `scripts/ci-pr-checks.sh` (CI) and `.githooks`. It is no longer a PreToolUse guard, so exploratory local branches are never interrupted mid-command, while invalid branch names still cannot commit or merge. Set `KOMPUTA_ALLOW_UNNUMBERED_BRANCH=1` only when an environment explicitly allows unnumbered `feat/` or `fix/` branches.
- **Template gate:** In projects created from the Copier template, `scripts/gate.sh` checks the branch name before commits and pull requests.

See also: [Issues](/reference/conventions/issues) for linking pull requests to issues.
