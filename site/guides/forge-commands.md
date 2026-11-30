---
title: GitHub and OneDev commands
description: "The same task on GitHub and on OneDev, side by side: make a repo, open a pull request, read the checks, rerun one, merge and file an issue."
sidebar:
  order: 10
---

The practice works on GitHub and on OneDev. The agent picks the command for your forge from the `forge` answer in your project. Use this page when you run a command yourself, or when you inspect what an agent ran.

GitHub uses `gh`. OneDev uses `odev`. Sign in to the CLI for your forge before you start.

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

- **The full SHA.** Both merge commands tie the merge to the exact commit whose checks passed. OneDev requires the full 40-character SHA; get it with `git rev-parse origin/<branch>`.
- **The commit in the checks list.** OneDev builds a merge preview, so the commit hash printed by `odev pr checks` is the preview commit, not your branch head. Always pass your branch head SHA (`git rev-parse origin/<branch>`) to `odev pr merge --head`.
- **Issue fields.** OneDev issues use server-defined custom fields (`Type`, `Triage`, `Priority`). GitHub issues use labels. Run `scripts/forge-setup.sh --forge github|onedev` to check or create the required vocabulary.
- **Branch protection.** On GitHub, configure branch protection in repository settings under **Branches**. On OneDev, protect `main` with the template's PR job names:

  ```sh
  odev branch protect main --require-job CI --require-job "Duplicate code" --prevent-force-push --prevent-deletion
  ```

  Add a `--require-job` flag for any other required job in `.onedev-buildspec.yml` (for example, the `komputa-practice` repository itself requires `check`, `template`, `docs`, and `Duplicate code`).
- **Deleting the branch on merge.** Both merge commands pass `--delete-branch` so merged branches do not linger on the forge.

## Next steps

- [Forge vocabulary](/reference/conventions/forge-vocabulary): the triage, priority, state, and type words on OneDev and GitHub.
- [Commits and pull requests](/reference/conventions/commits-and-pull-requests): merge rules, signing lines, and PR template sections.
