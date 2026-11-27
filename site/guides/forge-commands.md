---
title: GitHub and OneDev commands
description: "The same task on GitHub and on OneDev, side by side: make a repo, open a pull request, read the checks, rerun one, merge and file an issue."
sidebar:
  order: 10
---

The practice works on GitHub and on OneDev. The agent picks the command for your forge from the `forge` answer in your project. Use this page when you run a command yourself, or when you read what the agent ran.

GitHub uses `gh`. OneDev uses `odev`, a command-line tool for OneDev. Sign in to the one that you use before you start.

## Commands

| Task | GitHub | OneDev |
|---|---|---|
| Make the repo and push `main` | `gh repo create my-tool --private --source . --push` | `odev project create my-tool --parent <group>`, then `git remote add origin <clone URL>` and `git push -u origin main` |
| Open a pull request | `gh pr create` | `odev pr create -t "<title>" -b "<text>"` |
| See the checks of a pull request | `gh pr checks <number>` | `odev pr checks <number>` |
| Run a failed check again | `gh run rerun <run id> --failed` | `odev build rerun <build number>` |
| Merge | `gh pr merge <number> --merge --match-head-commit <full sha> --delete-branch` | `odev pr merge <number> --head <full sha> --delete-branch` |
| File an issue | `gh issue create --title "<title>" --body "<text>"` | `odev issue create -t "<title>" -b "<text>" --field Type=Task --field Triage=ready-for-agent` |

## Differences that matter

- **The full SHA.** Both merge commands tie the merge to the commit whose checks were green. OneDev accepts only the full 40-character SHA. Get it with `git rev-parse origin/<branch>`.
- **The commit in the checks list.** OneDev builds a preview of the merge, so the commit in `odev pr checks` is not the head of your branch. Do not paste it into the merge command. Use the head of your branch.
- **Issue fields.** A OneDev issue needs its custom fields (`Type`, `Triage` and others). The server names a missing one in its error. A GitHub issue uses labels.
- **Branch protection.** On GitHub, set it in the repo settings, under Branches. On OneDev, run `odev branch protect main --require-job check --prevent-force-push --prevent-deletion`, and add a `--require-job` for each job that must pass.
- **Deleting the branch on merge.** Both commands above take `--delete-branch`. Without it the branch stays on the forge.

The words that each forge uses for an issue (state, priority, type) are on [Forge vocabulary](/conventions/forge-vocabulary). The merge rule and the pull request text are on [Commits and pull requests](/conventions/commits-and-pull-requests).
