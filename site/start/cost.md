---
title: What it costs
description: Real token spend benchmark from an intensive 13-day parallel delivery run, how to measure your own spend, and how risk tiers keep costs disciplined.
sidebar:
  order: 4
---

Coding agents bill by tokens — either through a seat subscription or metered API usage. This page shares real benchmark spend from an intensive parallel-agent delivery run so engineering leads can size budgets realistically.

All figures below are API-equivalent estimates ("est."). Flat-rate or enterprise plans typically cost significantly less than equivalent metered API rates.

## Benchmark run

- **Scope:** One technical lead running multiple parallel agents over 13 days (14–26 November 2026) building tooling and framework infrastructure.
- **Measurement:** Parsed directly from agent session token logs across the window.

| Measure | Value (est. API equivalent) |
|---|---|
| Total (13 days, parallel fleet) | ~$3,960 |
| Daily average | ~$300 |
| Lightest day | $68 |
| Heaviest day | $548 |

### Model mix

Frontier reasoning models carried the majority of spend (architecture, Tier 2/3 planning, and independent verification), with mid-tier models handling routine implementation slices.

| Split | Share (est.) |
|---|---|
| Frontier reasoning models | ~66% |
| Mid-tier implementation models | ~28% |
| Fast/auxiliary models | ~6% |

Model assignments are configurable per role — see [Model selection](/explanation/model-selection).

## Cost per pull request

Across 104 branch-attributed pull requests (accounting for roughly 20% of total spend; the remaining 80% went to architecture, exploration, verification, and cross-cutting review sessions):

| Branch-attributed spend | Value (est.) |
|---|---|
| Median PR | $4 |
| Upper quartile PR | $10 |
| Largest feature branch | $49 |

Treat branch-attributed spend as a floor: real delivery cost includes planning, review, and verification overhead alongside implementation.

## How to size your own spend

A single engineer working one slice at a time spends a fraction of an intensive multi-agent fleet run. Measure your own baseline during a two-week pilot:

1. Check your agent provider's usage dashboard (Antigravity quota/billing, Anthropic Console, or API provider billing) before and after a representative sprint.
2. Divide total session spend by merged pull requests to get your true fully-loaded cost per shipped slice.
3. Track token spend alongside defect rate and cycle time — not PR count alone.

## How the practice controls token cost

- **Risk-tiered verification.** Tier 1 changes (docs, refactors, isolated fixes) skip the independent verifier subagent and run only the deterministic repo gate.
- **Short context windows and clean handoffs.** Starting fresh sessions between milestones avoids quadratic prompt-cache and context bloat. See [Context economics](/explanation/context-economics).
- **Right-sized models per role.** Reserve frontier models for planning, high-risk Tier 3 slices, and verification; delegate routine research and isolated edits to lighter models.
- **Deterministic guards and repo gates.** Catching lint, typing, and secret errors locally in milliseconds prevents expensive multi-turn CI fix loops.
