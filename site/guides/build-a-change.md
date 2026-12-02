---
title: Build a change
description: Take a bug fix or a small feature from the prompt to the merge, with the checks that its risk needs.
sidebar:
  order: 1
---

Use this guide for one pull request: a bug fix, a small feature, a refactor, or a docs change. For work spanning multiple pull requests, use [Run large work as a program](/guides/large-work).

## Before you start

- The practice is installed and `~/Code/komputa-practice/gates/check-live.sh` exits 0. See [Set up your agent](/start/set-up) or the [Quickstart](/start/quickstart).
- The repo has the project template's quality gate, `scripts/gate.sh`. To add it, see [Bring the practice to an existing codebase](/guides/existing-codebase).

## Steps

1. **Ask for the change and its checks.** State what must be true when it is done. For example:

   ```text
   Fix the rounding of the invoice total: a line of 3 at 33p must total 99p.
   Open a pull request when it is done.
   ```

2. **Confirm the tier.** The agent classifies the change into a tier and states why before coding. Risk sets the tier, not PR count:

   | Tier | When | Checks |
   |---|---|---|
   | 1. Change | A fix, docs, or refactor adding no user-visible behaviour | Stays in-session: targeted tests, one live run of the real behaviour, and diff review |
   | 2. Feature | A PR adding or changing user-visible behaviour | Short plan (or `/grill-me` Brief) with acceptance checks, plus one independent verifier (`invoke_subagent` with `Workspace: "share"` in Antigravity, `/verify` in Claude Code / Pi, or a `verifier` worker in Herdr) |
   | 3. High risk | Security, money, private content, irrecoverable data, or a shared production service | Tier 2, plus one test per High threat-model risk and one adversarial review on a different model |

   If the tier looks wrong, correct it now before implementation starts.

3. **Let it build.** The agent writes risk-proportionate tests: domain rules, the happy path, and one failure case per High risk. A fix for a user-facing defect includes a regression test that fails before the fix and passes after. It runs the gate as it works:

   ```sh
   scripts/gate.sh          # the sections touched by the change
   scripts/gate.sh --full   # every check before opening the PR
   ```

   The full gate also scans lock files (`uv.lock`, `package-lock.json`, `packages.lock.json`) with Trivy (or `cargo deny` for Rust) and fails on fixable HIGH or CRITICAL vulnerabilities. Upgrade the package or record an accepted exception in `.trivyignore.yaml` with an `id` and `statement`. Pre-commit skips the network scan; CI always runs it.

4. **Read the report.** The agent opens the pull request and reports the exact verification commands and outputs, plus source and test line counts. For Tier 2 and Tier 3, the report includes the independent verifier's live run and findings.

5. **Decide each copy the pull request adds.** In template projects, the `Duplicate code` CI job comments on identical or near-identical copies touching non-test lines and fails until each copy has a decision. Either share the logic or record a decision in `.deslop-decisions` (`<cluster id> keep <shape|boundary|issue:REF> <why>`). A second model reviews every `shape` or `boundary` keep and fails the check if the copies should be shared.

6. **Merge when every check passes on the head commit.** Confirm CI passed on the PR's head commit, then merge using a merge commit pinned to that commit SHA ([Commits and pull requests](/reference/conventions/commits-and-pull-requests)):

   ```sh
   gh pr checks <number>     # GitHub
   odev pr checks <number>   # OneDev
   ```

   See [GitHub and OneDev commands](/guides/forge-commands) for the exact merge commands on each forge.

   On OneDev, projects with `trust_green_ci` run `CI` on the pull request and `CI on main` on push. When the green PR build already tested the exact merged tree, `CI on main` skips re-running the gate (using the `ONEDEV_TOKEN` job secret on `main`).

## Linking issues and estimates

For issue estimation (`Estimate:`), linking pull requests to issues (`feat/<N>-…`, `fix/<N>-…`, `Closes #N`), and recording scope growth (`Grew:`), see [Issues](/reference/conventions/issues) and [Branch names](/reference/conventions/branch-names).

## Check it worked

- Every required CI check passed on the pull request's head commit.
- The report shows a live run of the real behaviour and its output, not only "tests pass".

## What can go wrong

- **A guard refuses a command.** The agent sees `BLOCKED:` with the safe alternative (for example, an unpinned force push is refused; a pinned `--force-with-lease` on a non-default branch passes). Never disable a guard — see [Guards](/reference/guards).
- **The agent proposes deleting or skipping a test to get green.** The working rules forbid weakening or deleting tests to pass CI. Fix the code, or update an incorrect assertion honestly.
- **The agent discovers unrelated work.** Scope stays strictly on what you asked for. Out-of-scope user-facing or risky defects get their own issue; minor observations go in the repo's standing backlog issue.
- **The gate fails on its time budget.** The failure names the slowest step. Only raise a budget alongside an explicit `gate_budget_reason` in `.copier-answers.yml`.

## Next steps

- [The quality funnel](/explanation/quality-funnel): why each check sits at its layer.
- [The rules](/reference/rules): the tier table and test rules in full.
- [Guards](/reference/guards): every PreToolUse guard and what it refuses.
