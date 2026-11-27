---
title: What it costs
description: Real spend from one operator who built a product with many parallel agents for 13 days. What the numbers show, and what they do not.
sidebar:
  order: 5
---

An agent bills by tokens. You pay for them with a model subscription or with an API key. This page gives the spend of one real run, so that you can size your own.

All numbers are estimates at API rates ("est."). Your real bill depends on your plan. A subscription can cost much less than the API rate.

## The run

- One operator on one machine, 14 to 26 November 2026 (13 days).
- Many agents ran in parallel to build one product.
- [Sitrep Live](/explanation/sitrep-live) measured the spend from each agent's session logs.

| Measure | Value (est.) |
|---|---|
| Total | about $3,960 |
| Average for each day | about $300 |
| Lightest day | $68 |
| Heaviest day | $548 |

## What the money bought

Opus and Sonnet are Anthropic's larger and smaller models. Codex is OpenAI's coding agent, which the practice used in a few sessions.


| Split | Share or amount (est.) |
|---|---|
| Opus models | about 66% |
| Sonnet models | about 28% |
| All other models | the rest, small |
| Claude Code sessions | about $3,437 |
| Pi sessions | about $524 |
| Codex sessions | about $3 |

Most of the cost is the strongest model. The model for each role is a setting, so you can move work to a cheaper model. See [Choose a model](/start/set-up-pi#choose-a-model).

## Cost of one pull request

Sitrep Live ties only $811 (20%) of the spend to a branch. The rest is planning, review, research and sessions that have no branch.

Of 104 branches:

| Branch spend | Value (est.) |
|---|---|
| Median | $4 |
| Upper quartile | $10 |
| Busiest feature branch | $49 |

Read these as a floor for one pull request, not a typical cost. Each pull request also carries a share of the 80% that no branch holds.

## What this page does not tell you

- The cost of a plan or a brief. Nobody measured it apart from the build.
- Your real bill. Check your plan.
- The cost for a smaller run. One person with one agent at a time spends much less than 13 days of parallel work.

## How to measure your own spend

No figure exists for a small run, and this page gives none. Measure yours:

- Read the agent's own usage page: your Claude plan's usage page, or the billing page of the API key that Pi uses. Note the figure before and after a task.
- For one pull request, divide the spend of the session by the pull requests it merged.
- If you host [Sitrep Live](/explanation/sitrep-live), it shows token use for each session.

## How to keep it low

- Start with one agent and one pull request at a time.
- Size the process to the risk. A docs fix needs no verifier. See [the tiers](/reference/rules).
- Ask a verifier agent only for changes that a user will see.
