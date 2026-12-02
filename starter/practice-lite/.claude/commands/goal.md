---
description: Execute an approved Brief or milestone autonomously slice by slice until every acceptance check is green
argument-hint: "<goal, milestones, and constraints>"
---

# Goal — Autonomous Execution Loop

Work autonomously through the full goal below until every acceptance check is proven green — do not stop after the first slice or hand back half-finished work unless you hit an irreversible decision or an external blocker.

Goal: $ARGUMENTS

## Execution rules

1. **Ground yourself first:** Read `AGENTS.md`, any agreed Brief/plan or `DESIGN.md`, and the relevant house skills or repo conventions before writing code.
2. **Stay on a feature branch (and push early on greenfield repos):** Never push directly to `main`/`master`. On a brand-new repo, make an initial commit and push to the remote on Slice 1.
3. **Build slice by slice:**
   - Keep each slice small, cohesive, and testable.
   - Run targeted tests while iterating, then run the full repo build/test suite (or `scripts/gate.sh --full` if present) when a slice is complete.
   - Keep moving on reversible design choices: settle them by inspecting/running the code, or pick a sensible default and note it under `Default taken:`.
4. **Verify independently before finishing:**
   - For every **Tier 2** or **Tier 3** change, run the `/verify` workflow (launch a fresh independent subagent to test the real running app against every acceptance check and audit the diff).
   - If the verifier reports **`FAIL`**, fix every blocking finding and re-verify until **`PASS`**.
   - Never delete, skip, or weaken tests to get green.
5. **Stop immediately and ask the engineer only for:**
   - Irreversible actions (production deploys without explicit sign-off, destructive data migrations, billing/spend, external messages, secret entry).
   - Missing credentials, unreachable services, or genuine ambiguity that changes user-facing scope.
6. **Final report:** Summarize what shipped, exact verification commands and outputs, verifier verdict (`PASS`), head commit SHA, any `Default taken:` notes, and any out-of-scope follow-ups.
