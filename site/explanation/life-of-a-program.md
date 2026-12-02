---
title: The life of a program
description: One program from scoping and planning to independent verification, merge, and clean handover.
sidebar:
  order: 5
---

A **program** is a planned sequence of pull requests driven by one lead session (Antigravity, Pi, or Claude Code). The session plans, builds, verifies, and merges one slice at a time. Whenever a change alters user-visible behaviour (Tier 2 or Tier 3), an independent verifier agent checks the live artifact and audits the diff so the author never grades its own work.

<img class="figure-light" src="/figures/life-of-a-program.png" alt="The life of a program: plan, build, verify, merge, hand over. Each step names the rule or check that holds it. Verify and merge are where something other than the author checks the work.">
<img class="figure-dark" src="/figures/life-of-a-program-dark.png" alt="The life of a program: plan, build, verify, merge, hand over. Each step names the rule or check that holds it. Verify and merge are where something other than the author checks the work.">

## The five steps

| Step | What happens | What holds it |
|---|---|---|
| 1. Shape & Plan | For vague ideas or Tier 2/3 work, run `/grill-me` (or native `/plan` when requirements are clear) to produce a 1-page Brief/Plan Artifact (`RequestFeedback: true`, or `docs/brief.md`) with tier, risks, slices, and concrete acceptance checks, and optionally lock a Google Stitch `DESIGN.md` before editing code. | Shaping gate and tier rules in [The rules](/reference/rules). |
| 2. Build | Run `/goal` to build slice by slice on a feature branch, writing risk-proportionate tests and running the repo gate until green. | PreToolUse [guards](/reference/guards), `.githooks/pre-commit`, and `scripts/gate.sh`. |
| 3. Verify | Tier 1: the session proves the live behaviour directly. Tier 2+: `/verify` (or an independent `Verifier` subagent) runs acceptance checks on the real artifact and reads the diff. Findings count only with concrete command output. | Independent verifier rule and [Enforcement matrix](/reference/enforcement). |
| 4. Merge & Compound | Merge once required CI checks pass on the exact head commit, delete the branch, and deploy if configured. Run `/learn` (or `standards-feedback`) whenever a recurring correction should become a versioned rule, test, or guard. | Forge branch protection, merge-commit policy, and [The quality funnel](/explanation/quality-funnel). |
| 5. Compact / Hand over | Use native `/compact` between milestones in long sessions, or write a concise handoff near the context budget (~250k tokens) rather than dragging bloated context forward. | Context budget reminder and optional `watcher/practice-watch` ([Overnight & unattended runs](/guides/overnight)). |

Steps 2–4 repeat slice by slice. Each subsequent pull request starts from merged `main`, keeping diffs small and reviewable.

## Running parallel workers in visible panes (optional)

For long builds or multi-stream work you want to watch live, a lead session can delegate isolated slices to `hc` workers via the [`herdr`](/reference/skills) skill (or Antigravity native subagents for in-session fan-out):

- **Brief:** The lead writes scope, branch, risks, and report contract to `.audit/<task>.brief.md`, sized to ~2 deliverables so the worker stays under ~200k tokens.
- **Isolated execution:** The worker develops in its own git worktree, writes its report, and sends one short completion message via `report-to`.
- **Clean shutdown:** The lead verifies the report against the real repo before merging and closes finished worker panes cleanly.

See [Lead-only rules](/reference/lead-rules) and [Operator Inbox](/guides/operator-inbox) for multi-worker operations.

## Context limits that keep delivery fast and economical

- Lead sessions hand over near ~250k tokens.
- Worker briefs target ~2 deliverables to finish under ~200k tokens.
- Workers hitting 300k tokens finish their current atomic unit and report `PARTIAL` cleanly.

See [Context economics](/explanation/context-economics) for the empirical data behind these thresholds.
