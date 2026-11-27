---
title: Commits and pull requests
description: Merge commits, the head-commit match, the attribution and signing lines, and the pull request text.
---

## Merge with a merge commit

Use a merge commit, not a squash. Tie the merge to the commit whose checks were green:

```sh
gh pr merge <number> --merge --match-head-commit <full head sha> --delete-branch
odev pr merge <number> --head <full head sha> --delete-branch
```

The first line is for GitHub. The second is for OneDev, which is where this repo lives. The git hook allows a branch delete only when its commits are on another branch, and a squash leaves them nowhere else.

After the merge, remove the branch everywhere: the forge branch (the flag above), the worktree, the local branch, then `git fetch --prune`.

**What holds it.** Branch protection on the default branch requires the checks to be green at the head. The forge setting that deletes head branches on merge removes the branch. `gates/block-dangerous-git.sh` holds the branch delete. The merge commit and the head-commit flag are prose.

## Attribution and signing lines

- A git commit message ends with the attribution line that the session's context names.
- A pull request description ends with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- An agent signs every issue or pull request comment with the line `🤖 Generated with [Claude Code]`. Agents comment under the operator's own forge login. Sitrep Live reads a comment under that login without the mark as the operator's answer, which nudges the lead.

**What holds it:** prose.

## The pull request text

A project made from the template has a pull request template with these sections:

| Section | Holds |
|---|---|
| Why | The problem and the approach, in one to three short sentences |
| What changed | One to three short bullets |
| Scope | What the pull request covers, and what it leaves out |
| Test plan | The seams under test, and what is not tested and why |
| Change outline | Required over about 300 production lines or three slices |
| Tradeoffs | Only the rejected alternatives a reviewer would ask about |
| Blast Radius | Who or what the change touches, and why that is safe or risky |
| Verification | One to three real runs and their results |
| Grew | Optional: see [Issues](/conventions/issues) |

The report of a pull request gives the commands it ran and their output, and one line with the lines added: source lines, then test lines.

**What holds it:** the template creates the file on GitHub. Filling it in is prose.

See also: [Branch names](/conventions/branch-names) and [Tiers and reports](/conventions/tiers-and-reports).
