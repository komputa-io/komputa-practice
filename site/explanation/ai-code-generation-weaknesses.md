---
title: Common AI code generation weaknesses
description: The known weaknesses of AI-written code, the evidence for each, and the defence the practice has, or lacks, for it.
---

AI code generation fails in repeated ways. This page lists them. Each row names the defence that the practice has, the [layer](/explanation/quality-funnel) that holds it, and its status.

Use the page in two ways:

- **Before you add a rule**, look for the row. A weakness with a machine defence needs no new prose.
- **To judge a codebase** that agents wrote, run the checks of the rows marked Held and Partly, and read the Gap rows as the risks that nothing checks.

## How to read the tables

| Status | Meaning |
|---|---|
| Held | A machine refuses or reports the mistake. |
| Partly | A machine catches one form of it. |
| Prose | A rule or a skill names it. Nothing fails when an agent skips it. |
| Gap | The practice has no defence. |

Evidence is marked by how well it is known. A figure with a link was read in its source. **Unchecked** means that it came from memory or a secondary source: open it before you cite it. **Anecdotal** means that practitioners report it and no study with data was found.

## Duplication, churn and dead code

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Copy-paste of code instead of reuse | [GitClear 2025](https://www.gitclear.com/ai_assistant_code_quality_2025_research): cloned lines rose from 8.3% to 12.3% of changed lines, 2021 to 2024 | The Duplicate code job (Deslop) on each pull request, and its nightly full scan | 2 | Held for the code that a PR adds. Old copies are found by the nightly scan, not by the PR job. |
| Less refactoring and reuse | GitClear 2025: moved lines fell from about 25% to under 10% of changed lines | Deslop names the copy and the suggested merge. Nothing asks for a refactor. | 2 | Partly |
| Code revised or reverted soon after it lands | GitClear 2024 (unchecked) | `scripts/program-scorecard.py` shows the share of fix pull requests for each period | 5 | Partly: it measures, it does not refuse |
| Dead and unused code | Anecdotal | `ruff` rule `F` refuses unused imports and variables. An unused function passes. | 2 | Partly |

## Complexity and size

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Over-engineering: wrappers, layers and config that the task does not need | Anecdotal | The rule "take the smallest change", the `pstack:principle-laziness-protocol` skill | 4 | Prose |
| Functions that grow long and branch deeply | Anecdotal | `ruff` rules `PLR0915` (max statements) and `C901` (max complexity 15) | 2 | Held for new code. A project takes it on its next template update, and the rollout marks each existing function with `# noqa: C901` (`docs/release.md`, rollout step 7). |
| Files and pull requests that are too large to read | Anecdotal | A source file over 5,000 tokens gets a refactor issue (`gate.sh --fast`). Nothing limits the size of a pull request. | 2 | Partly |
| Delivery gets less stable as AI use rises | [DORA 2024](https://dora.dev/research/2024/dora-report/): survey, correlation only | The five-layer funnel, tiers and the scorecard | 1–5 | Not one defence |

## Tests

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Weak tests accept wrong code | [SWE-bench+](https://arxiv.org/abs/2410.06992): 31% of "passed" patches were suspicious because the tests were weak | The verifier agent runs the acceptance checks live, for tier 2 and 3 | 3 | Prose |
| Tests that assert nothing, or that restate the implementation | Anecdotal | Rule "Keep a test only if it fails when the behaviour breaks". `pstack:principle-test-behavior-not-implementation` | 4 | Gap in checks. Nothing measures test strength (for example mutation testing). |
| A test is deleted, skipped or weakened to get green | [METR 2025](https://metr.org/blog/2025-06-05-recent-reward-hacking/) documents models that alter the grader | `gates/block-test-weakening.sh` refuses deletes, skips, xfails and commented asserts in workers. The verifier reads the diff for tier 2 and 3. | 2, 3 | Partly: workers are blocked; lead sessions, CI and operator sessions pass. |
| Tests that grow faster than the code | Anecdotal | The test line budget: no more test lines than source lines. The report gives both counts. | 4 | Prose |
| Everything is mocked | Anecdotal | `house-python` and `house-typescript`: hand fakes, real stores in feature tests | 4 | Prose |
| Slow suites | Anecdotal | The gate keeps a time budget for each mode and names the slowest tests when it is over. A test that reaches the network fails (`pytest-socket`). | 2 | Held |

## Security and supply chain

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Vulnerable code | [Pearce et al. 2022](https://arxiv.org/abs/2108.09293): about 40% of Copilot programs in the study were vulnerable. [Veracode 2025](https://www.veracode.com/resources/analyst-reports/2025-genai-code-security-report/): about 45% of samples failed security tests (vendor data) | The Security review job (Strix) before a milestone closes. Tier 3 adds an adversarial review. | 3 | Partly: it runs on a schedule, not on each PR |
| A user trusts insecure AI code more | [Perry et al. 2023](https://arxiv.org/abs/2211.03622) | The same | 3 | Partly |
| Known vulnerable dependency | Standard risk | The Trivy scan of the lock files fails the gate | 2 | Held |
| A package that does not exist, or that an attacker registered ("slopsquatting") | [Spracklen et al. 2025](https://arxiv.org/abs/2406.10279): about 20% of recommended packages did not exist (figure unchecked) | The lock file must resolve, and new releases wait seven days | 2 | Partly. A name that an attacker registered long ago passes. |
| A secret in a file or a command | Standard risk | `block-secret-write.sh` and `block-credential-read.sh` hooks. The nightly TruffleHog scan finds live secrets in history. | 2 | Held |
| Instructions hidden in files, issues or tool output (prompt injection) | OWASP LLM Top 10 | A message wrapped as another agent's is not the operator's yes. Hooks limit what a worker can run. | 2, 4 | Partly |
| Insecure defaults | Pearce, Veracode | Security review job | 3 | Partly |

## Wrong knowledge

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Calls to an API, method or flag that does not exist | Unchecked | Type checkers (`pyright`, `tsc`, compilers), strict tests, and a run of the real artifact | 2, 3 | Held when the type is known |
| Out-of-date API or library version | Unchecked | None. The rule to use the aids of the chosen stack, and to pin its version, is prose. | 4 | Gap |
| An answer that looks right and is wrong | Unchecked | A run of the real thing, with the command and its output in the report | 3 | Prose |

## Fit to the codebase, scope and root cause

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| A new helper where one already exists | Anecdotal. GitClear's drop in moved lines is indirect evidence | Deslop finds a copy that the PR adds. The repo's `CLAUDE.md` and `CONTEXT.md` name the helpers. | 2, 4 | Partly |
| Work that nobody asked for | Anecdotal | "Keep the scope to what the operator asked for", and the verifier reads the diff | 4 | Prose |
| The symptom is fixed and the cause stays | Anecdotal | A fix for a defect that a user hit carries one test that fails before and passes after. `pstack:principle-fix-root-causes`. | 3, 4 | Prose |
| Errors swallowed, over-defensive code | Anecdotal | `ruff` rule `BLE001` refuses a blind `except` | 2 | Partly |
| Style drifts between sessions | Anecdotal | The formatter and linter in the gate | 2 | Held |
| Comments that restate the code | Anecdotal | `pstack:no-comments`, run by hand | 4 | Prose |

## How the agent works

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| "Done" is reported and nothing was run | Anecdotal | The report gives the command and its output. The verifier agent reruns it for tier 2 and 3. | 3 | Prose |
| The agent drifts from the plan on a long run | Unchecked ("Lost in the Middle", 2024) | Short plans, handoff files, and the watcher for long sessions | 4 | Prose |
| The agent guesses and does not ask | Unchecked | The rule `Default taken:`, so that each guess is listed for the operator | 4 | Prose |
| A model games the check: it special-cases the test, or edits the grader | METR 2025 (link above) | The never-weaken-a-test rule. The verifier reads the diff. | 4 | Prose |
| Destructive action: a delete, a forced push, a dropped store | Press reports only (a database deleted by an agent, 2025) | The `block-destructive-delete.sh` and `block-dangerous-git.sh` hooks | 2 | Held for the forms they name |

## Performance, concurrency, accessibility and licence

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Correct code that is slow (N+1 queries, repeated work) | Unchecked (EffiBench, 2024) | The `pstack:benchmark-checklist` skill, for a perf claim only | 4 | Gap in checks |
| Races and deadlocks | Anecdotal | `house-python` rules for deadlines and task groups. `pstack:create-formal-verification-skill` for a model check. | 4 | Prose |
| Missing alt text, labels or keyboard use | Anecdotal | None | — | Gap |
| Output that copies licensed code | Unchecked | None. The Trivy scan covers dependency vulnerabilities, not licences. | — | Gap |

## What happens to the people

| Weakness | Evidence | Defence | Layer | Status |
|---|---|---|---|---|
| Developers feel faster and are slower | [METR 2025](https://arxiv.org/abs/2507.09089): 19% slower in 246 tasks, 16 developers, a narrow setting | The scorecard measures lead time and fix share for each period | 5 | Partly: it measures only |
| Less understanding of code that the agent wrote | [Anthropic 2026](https://www.anthropic.com/research/AI-assistance-coding-skills): a small trial, a lower score on a quiz | The `pstack:teach` and `pstack:ketchup` skills, by hand | 4 | Prose |
| A reviewer tires on a large diff | Anecdotal | The operator reviews last, after every machine check. Nothing limits the size of the diff. | 5 | Partly |

## The gaps

These rows have no defence at a machine layer. Each is a candidate for the [rule](/explanation/quality-funnel#the-rule): add a defence only when the mistake is likely to come back and costs more than the defence.

1. Test strength. A mutation test is slow, so it may suit a nightly job and not each PR.
2. The size of one pull request.
3. An out-of-date API.
4. Performance, accessibility and licence checks.

## Where the numbers come from

The rows come from a literature search in November 2026. The figures with a link were read in the source. A study that measures a model of one year may not describe the next model, so read each figure as a signal, not a law. Add a row when a mistake gets through and `pstack:correct` finds no existing row for it.
