---
title: Issues
description: The Estimate line, the Parent line, how a pull request links to its issue, and the Grew line.
---

Four lightweight conventions tie an issue cleanly to the work that closes it on native GitHub or OneDev boards.

## Estimate

When sizing an issue for planning, record a compact estimate line in the issue body:

```text
Estimate: M (S–L). Basis: #298, #301 (both M, this adds a migration).
```

- **Size:** One of `S`, `M`, `L`, or `XL` (relative to the project's own completed issues), with `low ≤ size ≤ high`. Either `–` or `-` works in the range.
- **Range:** Expresses confidence (`M (M–M)` for a known path, `M (S–L)` for moderate uncertainty, `M (S–XL)` for novel work).
- **Basis:** Cite 3–5 similar closed issues when available, or note that the basis is engineering judgment on a new repo.

**What holds it:** prose and the template's GitHub issue template (sizing is optional for quick triage issues).

## Parent

When breaking a larger initiative into smaller issues, include a `Parent: #<N>` line in each child issue's body so reviewers and agents can trace the hierarchy across both GitHub and OneDev.

**What holds it:** prose.

## Link a pull request to its issue

Link every feature or bug-fix pull request to its issue `#N` in two ways:

1. Start the branch name with the issue number (`feat/<N>-<slug>` or `fix/<N>-<slug>`). See [Branch names](/reference/conventions/branch-names).
2. Include `Closes #N`, `Fixes #N`, or `Resolves #N` in the pull request description so the forge closes the issue on merge.

**What holds it:** `scripts/check-branch-name.sh` enforces the issue number on `feat/` and `fix/` branches in CI (`scripts/ci-pr-checks.sh`), local git hooks, and template `scripts/gate.sh`. Closing keywords in the PR body are prose.

## Grew

When a pull request turns out noticeably larger than its original estimate, record why in one line in the PR description (the template's PR template includes a `Grew` section):

```text
Grew: <reason>
```

Use one of: `hidden dependency`, `wrong assumption`, `scope added`, `infrastructure or flakes`, or `unclear spec`.

**What holds it:** prose.
