---
title: Commits and pull requests
description: Merge commits, head-commit pinning, agent comment signing, and the pull request template sections.
---

## Merge with a merge commit

Merge pull requests with a merge commit (never squash), pinned to the exact head commit whose checks passed:

```sh
gh pr merge <number> --merge --match-head-commit <full head sha> --delete-branch
odev pr merge <number> --head <full head sha> --delete-branch
```

The first command is for GitHub; the second is for OneDev. Merge commits preserve branch history so `gates/block-dangerous-git.sh` can confirm every commit is reachable on `main` before allowing branch deletion.

After merging, clean up the remote branch (`--delete-branch`), any worktree (`git worktree remove <path>`), the local branch (`git branch -D <branch>`), and run `git fetch --prune` (unless another open PR stacks on it).

**What holds it:** Branch protection on the default branch requires green CI on the head commit. `gates/block-dangerous-git.sh` refuses unmerged `git branch -D`. The merge-commit and head-pinning discipline is prose in [The rules](/reference/rules).

## Signing agent forge comments

- Agents sign automated issue or pull request comments clearly as agent-generated (for example naming the agent or including an explicit agent footer).
- Because agents act under their operator's forge login, clear signing lets human reviewers and inbox scripts (`scripts/sitrep-brief.py`) distinguish automated updates from operator replies.

**What holds it:** prose in [The rules](/reference/rules).

## The pull request text

Template projects include a pull request template with these sections:

| Section | Holds |
|---|---|
| Why | The problem and approach in one to three short sentences |
| What changed | One to three concise bullets |
| Scope | What the pull request covers and what it leaves out |
| Test plan | Seams under test, plus what is not tested and why |
| Change outline | Required above ~300 production lines or three vertical slices |
| Tradeoffs | Only rejected alternatives a reviewer would ask about |
| Blast Radius | What the change touches and why it is safe or risky |
| Verification | One to three live runs with commands and observed output |
| Grew | Optional: see [Issues](/reference/conventions/issues) |

Every PR summary also reports source and test line counts.

**What holds it:** The template provides `.github/pull_request_template.md` on GitHub and `odev pr template` conventions on OneDev; completing each section is prose.

See also: [Branch names](/reference/conventions/branch-names) and [Tiers and reports](/reference/conventions/tiers-and-reports).
