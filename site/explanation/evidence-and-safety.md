---
title: Evidence and safety
description: Empirical delivery benchmarks, code and secret boundaries, deterministic guards, rollback mechanics, and how to run a measured two-week pilot.
sidebar:
  order: 3
---

Engineering leaders evaluating an agentic workflow ask three direct questions: **does it deliver measurably, what are its security boundaries, and how fast can you recover when something goes wrong?** This page answers all three plainly — separating measured results from open variables.

## Empirical delivery benchmark

Across a 13-day intensive build window (14–26 November 2026) on the `komputa-practice` repository itself — one lead engineer directing parallel agents under these rules and CI gates:

| Measure | Observed value |
|---|---|
| Pull requests merged | 239 over 290 wall-clock hours (~20/day) |
| Median commit-to-merge time | ~12 minutes (0.2 hours) |
| Fix PR share | 29% |
| Automated test count | Grew from 261 to 674 tests |

Interpret these numbers honestly:

- **Throughput is not defect-free delivery.** A 29% fix share reflects rapid iteration and immediate hardening — including catching real regressions quickly — not zero bugs.
- **PR granularity matters.** Small, focused slices keep median review and merge cycles short; multi-day feature slices naturally take longer.
- **Context matters.** These figures come from one lead engineer on internal tooling; team-wide telemetry should always be benchmarked on your own codebase in a pilot.

See [What it costs](/start/cost) for the corresponding token spend.

## Data, code, and secret boundaries

| Asset | Where it travels | Control |
|---|---|---|
| Source code and prompt context | Sent to the model provider configured in your agent (Antigravity, Pi, or Claude Code). | Governed by your provider's enterprise/API data agreement. |
| Git commits, branches, and PRs | Your forge (GitHub or OneDev). | Standard repository access control and branch protection. |
| Secrets and credentials | Never written to code, logs, or agent commands by design. | `block-secret-write.sh` and `block-credential-read.sh` PreToolUse guards; `.githooks/pre-commit` (`detect-secrets`); nightly TruffleHog history scans. |
| Framework telemetry | **None.** Komputa Practice is local scripts, rules, and templates — zero phone-home telemetry. | Auditable plain-text scripts in this repository. |

## What deterministic guards enforce — and their limits

PreToolUse guards in `gates/` run before every matching tool call across Antigravity, Pi, and Claude Code, failing closed on parse or runtime errors. They block forced pushes (except pinned `--force-with-lease`), destructive deletes outside the workspace, secret writes, credential file reads, name-based process kills (`pkill`/`killall`), foreground polling loops in workers, and workers opening operator browser windows. See [Guards reference](/reference/guards) and the [Enforcement matrix](/reference/enforcement).

Guards are defence in depth, not a replacement for OS sandboxing:

- **Pair guards with sandboxing.** Antigravity runs commands inside its **Terminal Sandbox** by default (workspace-scoped writes, no network unless approved). On harnesses without built-in sandboxing, run untrusted work inside containers or isolated VMs.
- **Guards inspect tool calls, not arbitrary nested binaries.** A guard cannot statically prove what a compiled binary does once invoked — which is why repo CI gates, branch protection, and sandboxing sit beside them.
- **Prose guides judgment; machines enforce invariants.** Whenever a serious mistake slips past prose, we promote the defence up the [quality funnel](/explanation/quality-funnel).
- **Evidence-labelled status & doc-claim audits.** Status updates, PR summaries, and handovers distinguish `prepared` (planned, not run), `reported` (claimed done without an observed check), and `verified` (backed by an observed test, CI job, or live command), keeping unknown facts literal `unknown`. In CI, `scripts/doc-claims-check.py` verifies that enforcement-matrix paths, registered guards, and repo-layout script references match the live tree so documentation cannot silently drift.
- **Pre-dispatch handoff risk scan.** Before dispatching an unattended worker brief or acting on an external handoff, `scripts/handoff-risk-scan.py --brief-file <brief> --repo <path> --strict` runs a bounded, fail-closed static scan for destructive git/delete directives, credential access, production mutations, protected-branch pushes, and approval-bypass phrases (exit `1` pauses for operator confirmation; exit `2` fails closed on invalid input).

### Real-world example: turning an incident into a guard

On 26 November 2026 an unattended agent ran `pkill -f` matching a service name, inadvertently terminating a live process on the same host (no data loss, 54 minutes downtime). The response was not a stronger warning in prose — it was a deterministic guard (`gates/block-name-kill.sh`) that blocks `pkill`, `killall`, and `pgrep`-piped `kill` in every session while allowing exact PID kills (`kill <pid>` and `pkill -P <pid>`).

## Safe merges and clean rollbacks

Every template repository enforces three merge invariants via forge branch protection:

1. Required CI checks (`gate`, security/duplication checks) must pass on the exact head commit.
2. No force-pushes or deletion of `main`.
3. Merge commits (never squash-and-merge that obscures reviewable commits), pinning the exact verified commit into history.

Reverting any merged pull request is a single, predictable command:

```sh
git revert -m 1 <merge-commit>
```

Deployments run a post-deploy smoke/health check and roll back automatically to the last good release if it fails. Irreversible data or security changes are classified **Tier 3**, adding an independent adversarial review before merge.

## Running a measured two-week pilot

Before standardizing across a department, run a two-week pilot with one to three engineers on an active repository:

1. **Baseline two weeks of git history** (`git log --merges --since="2 weeks ago"`): record merged PR count, cycle time, fix/revert rate, and CI failure rate.
2. **Onboard the pilot engineers** via [Set up your agent](/start/set-up) and apply the Copier template on a branch ([Bring the practice to an existing codebase](/guides/existing-codebase)).
3. **Run two normal sprint weeks** using the tier model, local gates, and independent verification on Tier 2/3 slices.
4. **Compare outcomes**: cycle time, fix/revert share, security/lint findings caught before human review, token spend from your provider dashboard, and any guard false positives.

## Open-source licence and Komputa consultancy

- **Open-source repository:** Komputa Practice is published openly under the MIT licence (`LICENSE`). Anyone can adopt, fork, and adapt it freely; community issues on the public repository are handled on a best-effort basis.
- **Commercial adoption & engineering engagements:** [Komputa](https://komputa.io) helps engineering organisations deploy governed agentic delivery — customizing guards, CI templates, security gates, and team enablement, or delivering production software alongside your engineers. Use **Work with Komputa** in the header to get in touch.

## Next

- [The quality funnel](/explanation/quality-funnel)
- [Enforcement matrix](/reference/enforcement)
- [Use it in a team](/guides/team)
