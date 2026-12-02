---
description: Launch a fresh independent verifier subagent to test the running app and audit the diff
argument-hint: "[acceptance checks or base branch]"
---

# Independent Verification

Verify the current branch's changes **independently** — never self-certify in the same context that wrote the code.

Extra focus / checks: $ARGUMENTS

## Instructions

1. Gather the base branch (usually `origin/main`), current `HEAD` SHA, changed files (`git diff --stat origin/main...HEAD`), and the agreed Brief / acceptance checks.
2. Launch a **fresh subagent** (using the Agent / Task tool) with a strict verification prompt that includes:
   - The Brief and exact acceptance checks.
   - The git diff range (`origin/main...HEAD`) and repository build/test/run commands from `AGENTS.md`.
   - Instructions to act as an **independent skeptical reviewer**:
     1. Run the real build and test suite (or `scripts/gate.sh --full` if present) — report exact commands and exit codes.
     2. Exercise the **real running application** (API calls, CLI invocations, or rendered UI checks) against every acceptance check in the Brief.
     3. Audit `git diff origin/main...HEAD` for bugs, missing error handling, edge cases, hardcoded secrets, injection/auth flaws, and unintended scope creep.
     4. Return a clear verdict: **`PASS`** or **`FAIL`** with exact `file:line` citations for every finding.
3. Wait for the verifier subagent's report:
   - If **`FAIL`**: fix every blocking issue, commit, and re-run verification in a fresh check until **`PASS`**.
   - If **`PASS`**: include the verifier's verdict, tested commands, and head SHA in the pull request description.
