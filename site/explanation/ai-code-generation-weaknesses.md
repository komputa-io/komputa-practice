---
title: Common AI code generation weaknesses
description: Known failure modes of AI-written code mapped to Komputa Practice's automated defences, prose rules, and remaining gaps.
sidebar:
  order: 8
---

AI coding agents fail in predictable, well-documented ways. This matrix maps each failure mode to the defence in Komputa Practice, the [quality funnel](/explanation/quality-funnel) layer that holds it, and whether it is enforced by machines or still relies on review.

Use this page in two ways:

- **Before adding prose**, check whether a machine defence already holds the failure mode — or can be upgraded to hold it.
- **When auditing an AI-assisted codebase**, run the checks in the **Held** and **Partly** rows first, then target manual engineering review at the **Prose** and **Gap** rows.

## Legend

| Status | Meaning |
|---|---|
| **Held** | An automated guard, compiler, linter, or CI check refuses or flags the defect. |
| **Partly** | Automated checks catch common forms; edge cases still require verification or review. |
| **Prose** | Guided by working rules or house skills; no deterministic check fails if skipped. |
| **Gap** | No automated defence yet — requires deliberate human review. |

Empirical citations link directly to published studies. Where no peer-reviewed study exists, the source column labels the failure mode plainly as **Observed in practice**.

## Duplication, churn, and dead code

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Copy-pasting logic instead of reusing existing helpers | [GitClear 2025](https://www.gitclear.com/ai_assistant_code_quality_2025_research) (cloned lines rose from 8.3% to 12.3% of changed lines, 2021–2024) | PR `Duplicate code` job (Deslop) with required `.deslop-decisions` rationale, plus nightly full-repo scan | 2 | **Held** for PR-introduced copies; nightly scan surfaces historical copies |
| Declining refactoring and code reuse | [GitClear 2025](https://www.gitclear.com/ai_assistant_code_quality_2025_research) (moved lines fell from ~25% to <10%) | Deslop flags exact/near clones and suggests merges; `house-architecture` guides shared extraction | 2, 4 | **Partly** |
| High short-term churn and revert rate | Observed in practice | Merge-commit policy (1-command `git revert -m 1`), small slices, independent Tier 2/3 verifier | 3, 5 | **Partly** |
| Dead and unused code | Observed in practice | `ruff` (`F`), TypeScript `noUnusedLocals`/`noUnusedParameters`, Roslyn analyzers, `cargo clippy` | 2 | **Partly** (unused exports/functions can still slip through) |

## Complexity and scope control

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Over-engineering (speculative layers, unneeded abstractions) | Observed in practice | `house-architecture` ("smallest change that solves the problem"), independent diff review | 4, 5 | **Prose** |
| Long, deeply branching functions | Observed in practice | `ruff` `C901` (cyclomatic complexity) and `PLR0915`; ESLint `max-lines-per-function` on logic modules; Roslyn complexity rules | 2 | **Held** for Python & TypeScript logic modules |
| Oversized files that bloat agent context and hide bugs | Observed in practice | `scripts/gate.sh --fast` flags source files over ~5,000 tokens (with baseline tracking) | 2 | **Partly** (file size capped; PR diff size not yet hard-capped) |
| Delivery instability under unrestrained AI adoption | [DORA 2024](https://dora.dev/research/2024/dora-report/) (survey correlation) | Five-layer quality funnel, risk tiers, required CI checks, rollback drills | 1–5 | **Systemic** |

## Testing and verification

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Weak tests that pass despite broken behaviour | [SWE-bench+](https://arxiv.org/abs/2410.06992) (31% of passing patches had weak test coverage) | Independent verifier subagent runs acceptance checks on the real artifact for Tier 2 and Tier 3 | 3 | **Partly** |
| Tests that mirror implementation or assert trivial mocks | Observed in practice | `house-python`, `house-typescript`, and `house-dotnet` prefer hand fakes / Testcontainers and behaviour assertions; risk-proportionate test policy | 4 | **Gap** (no automated mutation testing yet) |
| Reward hacking: deleting, skipping, or weakening tests to go green | [METR 2025](https://metr.org/blog/2025-06-05-recent-reward-hacking/) | Independent verifier reads the full diff for Tier 2/3; `AGENTS.md` forbids weakening tests without justification | 3, 4 | **Partly** (diff review catches it; no static mutation gate) |
| Flaky or slow test suites reaching the network | Observed in practice | `pytest-socket` blocks network in unit tests; `gate.sh` enforces fast/full wall-clock budgets and prints slowest tests | 2 | **Held** |

## Security and supply chain

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Insecure code patterns and defaults | [Pearce et al. 2022](https://arxiv.org/abs/2108.09293) (~40% vulnerable Copilot samples); [Veracode 2025](https://www.veracode.com/resources/analyst-reports/2025-genai-code-security-report/) (~45% failed security tests) | Scheduled & pre-milestone `Security review` job (Strix + security audit), Tier 3 adversarial review, language analyzer rules | 2, 3 | **Partly** (deep audit runs on schedule/milestone rather than every PR) |
| False developer confidence in insecure AI code | [Perry et al. 2023](https://arxiv.org/abs/2211.03622) | Mandatory independent Tier 3 security review and automated scanners | 3 | **Partly** |
| Known vulnerable dependencies | Standard supply-chain risk | Trivy scans Python, TypeScript, and .NET lockfiles on every PR (`cargo deny` for Rust); `.trivyignore.yaml` requires written justification and non-expired dates | 2 | **Held** |
| Hallucinated or freshly poisoned packages ("slopsquatting") | [Spracklen et al. 2025](https://arxiv.org/abs/2406.10279) | Locked installs (`--locked` / `npm ci`) + 7-day release cooldown (`uv`, `npm`, `nuget`, `cargo`, `deslop.pin`, `trivy.pin`) + sigstore verification on Trivy | 2 | **Partly** (older pre-squatted names still require review) |
| Secrets leaked into files, logs, or git history | Standard security risk | `block-secret-write.sh` and `block-credential-read.sh` guards; `.githooks/pre-commit` (`detect-secrets`); nightly TruffleHog live-secret history scan | 2 | **Held** |
| Prompt injection via untrusted repo/issue text | OWASP LLM Top 10 | PreToolUse guards fail closed; Antigravity Terminal Sandbox restricts filesystem/network; peer-agent messages cannot grant operator approval | 2, 4 | **Partly** |

## Correctness, codebase fit, and agent behaviour

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Calls to nonexistent APIs, methods, or flags | Observed in practice | Strict static type checkers (`pyright`, `tsc`, Roslyn, `rustc`) + live artifact execution | 2, 3 | **Held** for typed surfaces |
| Stale library APIs from older training data | Observed in practice | Pinned versions in lockfiles + live docs/MCP lookup | 4 | **Gap** |
| Swallowed exceptions and silent failure paths | Observed in practice | `ruff` `BLE001`, typed `Result`/`ErrorOr` patterns, `house-shell` `set -Eeuo pipefail` + `ERR` trap | 2, 4 | **Partly** |
| Style drift across sessions and engineers | Observed in practice | Formatters and linters enforced identically in `.githooks/pre-commit` and CI | 2 | **Held** |
| Claiming "done" without executing checks | Observed in practice | Verification reports require exact commands and outputs; Tier 2/3 verifier re-executes independently | 3 | **Partly** |
| Destructive commands (`rm -rf`, `git push --force`, `pkill`) | Observed in practice | `block-destructive-delete.sh`, `block-dangerous-git.sh`, and `block-name-kill.sh` guards fail closed before execution | 2 | **Held** for guarded commands |

## Performance, concurrency, accessibility, and licensing

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Correct but slow code (N+1 queries, unindexed scans) | Observed in practice | `house-architecture` requires real measurements before performance claims | 4 | **Gap** |
| Concurrency races and missing timeouts | Observed in practice | `house-otel`, `house-python`, and `house-dotnet` mandate explicit deadlines and structured concurrency | 4 | **Prose** |
| Accessibility regressions (keyboard nav, contrast, alt text) | Observed in practice | Visual/browser verification in Designer/Reviewer roles | 3, 5 | **Gap** (no automated axe/pa11y gate in base template yet) |
| Dependency licence compliance | Standard compliance risk | `cargo deny` enforces OSI license allowlists for Rust; other languages not yet licence-gated by default | 2 | **Partly** |

## Human factors

| Weakness | Source | Defence in Komputa Practice | Layer | Status |
|---|---|---|---|---|
| Perceived speed outpacing real net productivity | [METR 2025](https://arxiv.org/abs/2507.09089) (19% slower across 246 tasks with 16 experienced developers in mature repos) | Measured two-week pilot comparing cycle time, fix/revert share, and spend ([Evidence and safety](/explanation/evidence-and-safety#running-a-measured-two-week-pilot)) | 5 | **Partly** (measured, not gated) |
| Eroding engineer comprehension of agent-authored code | [Anthropic 2026](https://www.anthropic.com/research/AI-assistance-coding-skills) | Concise PR reports naming root causes and assumptions; engineers remain accountable for every merged change | 4, 5 | **Prose** |
| Reviewer fatigue on large diffs | Observed in practice | Automated layers remove mechanical noise before human review; work is sliced into focused PRs | 5 | **Partly** |

## Open gaps we track explicitly

Every **Gap** row above is a deliberate candidate for future automation under the [quality funnel](/explanation/quality-funnel) rule — we only add a check when the recurring cost of the mistake exceeds the maintenance cost of the check:

1. **Test strength / mutation testing** (likely nightly rather than per-PR due to runtime).
2. **Automated accessibility checks** (`axe` / `playwright` in web templates).
3. **Cross-language dependency licence checks** beyond Rust's `cargo deny`.
4. **Hard PR diff-size warnings** to reinforce small slices automatically.
