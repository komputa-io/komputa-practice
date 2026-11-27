---
title: Files and tests
description: The test-file names the gate knows, the size cap for a source file, and the test budget.
---

## Test files

The gate counts a file as a test when it is named `test_*.py`, `*_test.py`, `*.test.*`, `*.spec.*`, `*Test.cs`, `*Tests.cs`, or sits in a `tests`, `test`, `__tests__` or `*.Tests` folder. Fixtures count as test lines. Name a test this way, so the gate and the test budget can find it. **What holds it:** `scripts/gate.sh` in a project made from the template.

## The size cap

A source file over 5,000 tokens (bytes ÷ 4) is allowed, but the gate asks for a refactor issue that names the file and its size. Documents (HTML, Markdown, CSS) never count. Put tests in their own file. **What holds it:** `scripts/gate.sh --fast` asks for the issue when a staged file passes the cap. Opening the issue is prose.

## The test budget

A pull request adds no more test lines than source lines. The report gives both counts. A pull request that needs more stops and says why. **What holds it:** prose. The tests that the rules ask for are in "Tests follow risk" in [The rules](/reference/rules).
