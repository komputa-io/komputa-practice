---
title: Run large work as a program
description: Plan a new app or a large feature as a set of pull requests, and run it over hours or days with clean handovers.
sidebar:
  order: 2
---

Use this guide for work that spans multiple pull requests: a new app, a major feature, or a migration. A program is an ordered set of pull requests driven to completion one green merge at a time.

## Before you start

- You know how to [build one change](/guides/build-a-change).
- The repo uses the project template. Start a new repo from it with:

  ```sh
  uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
    https://github.com/komputa-io/komputa-practice.git <new-repo>
  ```

## Steps

1. **Ask for the plan, not the code.** Run `/grill-me` first if requirements are fuzzy (available natively in Antigravity and installed for Claude Code and Pi via `scripts/install.sh` or [Practice Lite](/guides/practice-lite)), or use native `/plan` when requirements are already clear:

   ```text
   Plan the CSV import feature as a program. Give each pull request its tier,
   acceptance checks, and ranked risks, plus the size of the whole program.
   Do not start until I say go.
   ```

2. **Review the size before saying go.** Before coding, the plan states the tier per PR, total PR count, verifier plan, and expected wall time. Whenever expected wall time exceeds two hours, it also proposes the smallest version that meets the goal. Cut scope here, before branches exist.

3. **Say go.** On reversible work, the session moves forward without stalling: it settles ambiguities with a run where possible, or picks a sensible default, records it under `Default taken:`, and keeps moving. It stops only for irreversible actions (destructive deletes, security boundaries, money, or messages to external people).

4. **Merge one pull request at a time.** Each pull request goes through [Build a change](/guides/build-a-change), merges on a green head commit, and deletes its branch and worktree. The next pull request starts from the updated `main` so diffs stay small and reviewable.

5. **Set a threat model for milestone work.** Document the threat model and severity scale (`likelihood × impact`) in your architecture doc. Each milestone gets one review and one fix round, plus the `Security review` job before milestone close or deploy.

6. **Hand over before the context grows stale.** Long sessions write a structured handoff file before hitting the context cap (250k tokens for interactive leads, 300k for workers) so a fresh session resumes cleanly without dragging an oversized history. For unattended Herdr sessions, `watcher/practice-watch` requests the handoff and starts the fresh session automatically (capped at `WATCH_MAX_HANDOVERS`, default `3`; auto-adoption via `WATCH_AUTO_ADOPT` is opt-in and off by default). See [Run a session overnight](/guides/overnight).

## Check it worked

- Every pull request merged into `main` with required CI checks green on its head commit and verifier PASS on every Tier 2/3 PR.
- Run the deterministic morning digest to inspect waiting terminals, open PRs, and recent commits on the repo:

  ```sh
  ~/Code/komputa-practice/scripts/sitrep-brief.py --since 24 --repo .
  ```

  See [Operator Inbox](/guides/operator-inbox) for live pane monitoring and webhook alerts.

## What can go wrong

- **Too many tiny pull requests.** Each PR carries CI and verification overhead. Group tightly coupled changes into coherent vertical slices.
- **An ambiguous prompt stalls an overnight run.** State your merge/deploy policy and acceptable defaults clearly in your "go" message. Remember that a conditional permission ("if you need to, you may…") is not scope — the agent avoids it or stops to ask.
- **You want live visibility into parallel workers.** In Antigravity, track progress with `update_steps` and delegate independent verification via `invoke_subagent` (`Workspace: "share"`). When you want visible terminal panes for long builds, spawn workers with the `herdr` skill and supervise them through [Operator Inbox](/guides/operator-inbox).

## Next steps

- [Run a session overnight](/guides/overnight): unattended execution with `/goal` or `watcher/practice-watch`.
- [Operator Inbox](/guides/operator-inbox): Herdr local inbox, alert webhooks, and morning brief.
- [Context economics](/explanation/context-economics): why handoff budgets and context caps exist.
