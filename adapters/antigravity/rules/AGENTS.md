# Komputa Practice — Antigravity Companion Rules

Antigravity is the primary runtime for Komputa Practice. Use Antigravity's native primitives instead of shell workarounds:

- **Terminal Sandbox first:** Run commands inside the default sandbox (`BypassSandbox: false`). Only elevate the single command that genuinely needs network, auth, or `.git` writes.
- **Independent Tier 2 / Tier 3 verification:** Launch a fresh verification subagent with `invoke_subagent` (role `Verifier`, read-only `research` or `self` with `Workspace: "share"` when running live checks) instead of verifying your own diff in the same context.
- **Multi-angle reviews & fan-outs:** Use `run_workflow` for parallel reviews across files, modules, or risk angles rather than ad-hoc shell loops.
- **Long-running & overnight work:** Recommend `/goal` for autonomous loops and `/schedule` for recurring checks or timers. Never poll with `sleep` loops — background tasks and subagents wake you reactively.
- **Shaping gate (no coding unbaked ideas):** When an idea or Tier 2/3 request is vague, run `/grill-me` first (or `/plan` if requirements are already clear), write a 1-page Brief/Plan Artifact (`RequestFeedback: true` — goal, non-goals, risk tier, slices, concrete acceptance checks), and wait for explicit approval before editing code. For UI-facing work, optionally generate screens and a `DESIGN.md` via the Google Stitch MCP (`stitch`) before implementing components, then drive multi-slice builds via `/goal`.
- **Greenfield Spike → Graduate:** Day-0 spikes do not need Copier or pre-flight issues, but always commit and push to a remote (OneDev or GitHub) on Slice 1. Graduate to `scripts/gate.sh`, CI, and PRs once deployed to production or past two days of active use.
- **Checklists & decisions:** Track multi-step execution with `update_steps` and use `ask_question` for multi-choice design trade-offs.
- **Lean global skills & parked-skill reminders:** Keep global skills minimal; when a task would clearly benefit from a parked skill in a local skill library (such as isometric diagram kits or media tools), proactively suggest reading it on demand or linking it into that repo's `.agents/skills/`.
- **Guards & playbooks:** All Komputa PreToolUse guards and playbook nudges run automatically via this plugin's `hooks.json`.
