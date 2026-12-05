# Lead-only rules

These rules apply only to a lead session that writes briefs and orchestrates external workers (for example via Herdr `hc` panes). They add to `rules/working-rules.md`. Single-session work and standard Antigravity `invoke_subagent` calls follow `rules/working-rules.md` alone.

Machine checks backing these rules are listed in `docs/enforcement-matrix.md`.

## Worker supervision

- **Answer reversible worker dialogs promptly:** When a worker you started (`hc run`) pauses on a dialog, read its screen (`hc read`) and answer immediately without bothering the operator: approve reversible actions and authorised post-merge deploys. Never approve irreversible actions (deletes outside worktrees/scratch, external writes, or messages to people) on a worker's behalf — decide from evidence or escalate to the operator. The PreToolUse guards still enforce hard safety blocks.
- **Model selection and escalation:** Workers run on the model configured for their role in `pstack-models.md` (see `docs/model-selection.md`). Escalate a worker to a stronger model only when:
  1. `feature: <reason>` — the task requires deeper reasoning (subtle algorithm, cross-cutting architecture, or high-risk review); or
  2. `fix-rounds: <n> failed on <check>` — two fix rounds failed the same check (one round for a `local` model, whose PRs always get an independent verifier).
  State the reason in your reply. Do not escalate routine edits.
- **Visual changes:** Any brief that modifies UI links the approved design board or mock-up so the owner and verifier can run `compare-screens` against it.
- **Pre-dispatch risk scan & evidence status:** Before dispatching an unattended worker brief or acting on an external handoff, run `scripts/handoff-risk-scan.py --brief-file <brief> --repo <path> --strict` (exit `1` pauses for operator confirmation; exit `2` fails closed on invalid input). Require worker summaries and handovers to state whether each item is `prepared`, `reported`, or `verified` (with the observed command or CI run) rather than collapsing planned work into "done".

## Context and waiting discipline

- **Size briefs for one clean pass:** Scope each worker brief to finish under ~200k tokens (typically 1–2 deliverables). Every turn re-reads full context, so cost scales with context size.
- **Respect context caps:** A worker passing 300k tokens finishes its current unit, reports `PARTIAL` with remaining items, and stops so a fresh worker can continue cleanly. Check long-running workers' elapsed time and context roughly hourly.
- **Lead handover:** When the lead's own context passes ~250k tokens, write a concise handoff at the next quiet point and continue in a fresh session (which starts near ~30k).
- **Wait out of context:** Never burn turns polling workers or CI in the foreground (`gates/block-foreground-wait.sh` blocks foreground waits in workers and unbounded sleep loops everywhere). In Antigravity, rely on reactive wakeup (`invoke_subagent`, background `run_command`, `schedule`). In Herdr/Pi/Claude Code, use one background wait that returns only on an actionable event.
