---
title: Komputa Practice
description: How Komputa engineers production software with governed AI coding agents — deterministic guards, independent verification, and a five-layer quality funnel.
# The home page is outside the tabs, so a sidebar would hold only itself.
mode: center
---

Komputa Practice is the engineering method [Komputa](https://komputa.io) uses to ship production software with AI coding agents. Engineers set direction, architecture, and risk appetite. Agents execute inside deterministic guards, an independent verifier tests the running software, and CI enforces the same standards on every pull request.

Built for engineering teams and individual technical leads alike, the practice separates concerns across six roles so velocity never comes at the expense of reliability, security, or code ownership.

<img class="figure-light" src="/figures/roles.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">

## What you get

- **A repeatable path from idea to shipped software.** Scope, architecture, plan, implementation, verification, and release follow documented playbooks scaled to risk tier.
- **Independent verification on every behaviour change.** A separate verifier agent — never the agent that wrote the code — runs acceptance checks against the real artifact and reviews the diff.
- **Deterministic guards that never rely on willpower.** Forced pushes, destructive deletes, secret writes, credential reads, and unsafe process kills are refused automatically before execution.
- **One repository gate across every language.** A Copier project template wires formatting, linting, static typing, dependency vulnerability scanning, secret scanning, and duplication checks into local commits and CI.

## What you need

- An AI coding agent. The practice ships a native plugin for **Antigravity** (our primary client) with full parity for **Pi** and **Claude Code**. See [Set up your agent](/start/set-up). All house skills use the open Agent Skills format.
- A Linux or macOS machine (or Windows with WSL) with `bash`, `git`, `jq`, and `uv`. Tested continuously on Linux.
- A model subscription or API key. [What it costs](/start/cost) shares real benchmark spend from intensive parallel delivery.

## Where to start

| You want to | Read |
|---|---|
| Understand the engineering model | [Introduction](/start) |
| Install for Antigravity, Pi, or Claude Code | [Set up your agent](/start/set-up) |
| Try every layer in 30 minutes | [Quickstart](/start/quickstart) |
| Start a new project from the template | [Start your own project](/guides/start-your-own-project) |
| Adopt the practice in an existing repo | [Bring the practice to an existing codebase](/guides/existing-codebase) |
| Roll it out across an engineering team | [Use it in a team](/guides/team) |
| Review evidence, security, and risk controls | [Evidence and safety](/explanation/evidence-and-safety) |

Every rule rests on one principle: catch each mistake at the highest layer that can hold it. See [The quality funnel](/explanation/quality-funnel).

[Komputa](https://komputa.io) is an engineering consultancy that builds production software and equips client teams with governed agentic workflows. This site publishes the exact method we run in production.
