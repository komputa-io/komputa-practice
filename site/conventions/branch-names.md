---
title: Branch names
description: Every branch is named kind/name. The nine kinds, the issue number on feat and fix, and what refuses a bad name.
---

Every branch is named `<kind>/<name>`. The practice counts pull requests by kind, and Sitrep Live links a pull request to its issue by the number in the name.

## The form

- `<kind>` is one of the nine kinds below.
- `<name>` is lower-case words joined by `-`. Dots are allowed.
- A `feat` or `fix` branch starts its name with the issue number: `fix/312-spec-drift`.
- The other kinds may carry an issue number. They need none.

| Kind | Use it for |
|---|---|
| `feat` | A change that adds or changes what a user sees or does |
| `fix` | A fix for a defect |
| `docs` | Documentation only |
| `refactor` | A change of structure with no change in behavior |
| `chore` | Upkeep: dependencies, config, tooling |
| `perf` | A change made for speed or size |
| `test` | A change to tests only |
| `ci` | A change to CI or the build spec |
| `prune` | A reviewed removal of tests or code the practice no longer needs |

## Examples

Good:

- `feat/48-sitrep-sign-in`
- `fix/312-spec-drift`
- `docs/new-here-cta`
- `chore/bump-trivy`

Bad:

- `fix-login`: no kind folder.
- `fix/login-bug`: a `fix` branch has no issue number.
- `Feat/48-Sign-In`: upper case.
- `feature/48-sign-in`: `feature` is not a kind.
- `fix/312_spec_drift`: underscores.

Bots name their own branches. `dependabot/` and `renovate/` pass.

## The refusal

A bad name gets this reply, from the hook, and from the gate in a project made from the template:

```text
BLOCKED [branch name]: 'fix-login' is not <kind>/<name>. Use one of feat|fix|docs|refactor|chore|perf|test|ci|prune, then lower-case words joined by -. A feat or fix branch starts with its issue number: fix/312-spec-drift, feat/48-sitrep-sign-in, docs/new-here-cta.
```

Rename the branch with `git branch -m <new name>` and go on.

## What holds it

- **Hook.** `gates/block-branch-name.sh` refuses a git command that makes, renames or copies a branch with another name. It covers `git switch -c`, `git checkout -b`, `git worktree add -b`, `git branch <new>`, `git branch -m` and `git stash branch`. A repo opts out with `git config komputa.branch-rule off`.
- **CI.** This repo's CI judges each pull request's branch with the same hook.
- **Gate.** In a project made from the template, `scripts/gate.sh` refuses a commit on a bad name and, on GitHub, the pull request. The default branch, `main`, `master` and a detached checkout are not judged.
- **Count.** `scripts/program-scorecard.py` counts pull requests by these kinds.

See also: [Issues](/conventions/issues) for the link between a branch and its issue.
