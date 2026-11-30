---
title: Files and tests
description: The test-file patterns the gate recognizes, the 5,000-token source-file warning, and risk-proportionate testing.
---

## Test files

The template quality gate recognizes a file as a test when it matches `test_*.py`, `*_test.py`, `*.test.*`, `*.spec.*`, `*Test.cs`, `*Tests.cs`, or sits inside a `tests`, `test`, `__tests__`, or `*.Tests` directory. Test fixtures count as test lines. Follow these naming patterns so `scripts/gate.sh` and line-count reports classify files accurately.

**What holds it:** `scripts/gate.sh` in projects made from the template.

## The source-file size cap

A staged source file over 5,000 tokens (roughly `bytes ÷ 4`, about 20 KB) is allowed to commit, but `scripts/gate.sh --fast` warns and reminds you to open a high-priority refactor issue naming the file and proposed module split (unless one is already open). Documentation, HTML, and CSS files are excluded. Keep tests in dedicated test files.

**What holds it:** `scripts/gate.sh --fast` prints the reminder; opening the refactor issue is prose.

## Risk-proportionate testing

Tests follow risk rather than a rigid line-count cap:

- Test domain rules, the happy path of each feature, one failure case per High threat-model risk, and each critical invariant at the lowest layer that catches breakage.
- Skip redundant tests that duplicate coverage already guaranteed by the type system, database constraints, or another test.
- Keep test diffs proportionate to the risk and complexity of the change. Every PR summary reports source and test line counts; if test lines substantially exceed source lines (beyond a focused regression test), explain why so the reviewer can judge whether the coverage earns its upkeep.
- Never delete, skip, `xfail`, or weaken assertions just to turn CI green.

**What holds it:** prose in [The rules](/reference/rules) ("Tests follow risk").
