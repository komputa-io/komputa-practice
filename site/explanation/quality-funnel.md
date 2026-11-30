---
title: The quality funnel
description: Five layers that catch a mistake, and the rule to push every recurring defect to the highest layer that can hold it.
sidebar:
  order: 4
---

<img class="figure-light" src="/figures/quality-funnel.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">
<img class="figure-dark" src="/figures/quality-funnel-dark.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">

Catch every mistake at the highest layer in the funnel that can hold it. Upper layers enforce themselves automatically even when an agent rushes or loses context; lower layers depend on attention.

| Layer | What lives here | Why it holds |
|---|---|---|
| 1. Codebase | Domain types, value objects, clear module boundaries, vertical slices. | Invalid states cannot be constructed or compiled. |
| 2. Static analysis & guards | PreToolUse guards, linters, strict type checkers, compilers, unit tests, Trivy/TruffleHog/Deslop in CI. | Machines refuse the mistake before commit or merge. |
| 3. Verification | Independent verifier runs against the real built artifact, browser/API smoke tests, adversarial Tier 3 review. | Live execution proves behaviour matches acceptance criteria. |
| 4. Prose | `rules/working-rules.md`, house skills, repo `AGENTS.md`. | Guides engineering judgment where static rules cannot reach. |
| 5. Human review | Senior engineer and stakeholder review. | Highest-cost, highest-leverage layer — reserved for architecture, risk, and product decisions. |

## The climbing rule

Whenever a defect reaches review or production:

1. Fix the defect (with a regression test when user-facing).
2. Add a defence at the **highest layer** that can catch the class of mistake next time.

Before adding another paragraph to `AGENTS.md` or a skill, verify whether a type constraint, lint rule, gate check, or PreToolUse guard can enforce it instead. Every automated defence is tracked in the [Enforcement matrix](/reference/enforcement).

To see how known failure modes of AI-generated code map onto these five layers, read [Common AI code generation weaknesses](/explanation/ai-code-generation-weaknesses).
