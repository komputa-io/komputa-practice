---
title: Komputa Practice
description: A way to build software with AI coding agents, as one person, with checks that make the result safe to trust.
# The home page is outside the tabs, so a sidebar would hold only itself.
mode: center
---

Komputa Practice is a way to build software with an AI coding agent. You bring the idea and make the decisions. The agent does the work, and a second agent checks it. Rules and checks stop the mistakes that cost money, data or trust.

You can work alone. Traditional teams split this work between an architect, a designer, a developer and an operations engineer. In this practice, one agent wears each of those roles in turn, and you stay in charge.

<img class="figure-light" src="/figures/roles.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">

## What you get

- **A path from idea to working software.** You describe what you want. The agent asks questions, writes a one-page brief, plans the work, builds it and tests it.
- **A reviewer that did not write the code.** A separate agent runs the checks on the real software.
- **Guards that always run.** A forced push, a secret written to a file or a delete that cannot be undone is refused before it runs.
- **Rules with reasons.** Each rule says why it exists, what it costs and what holds it.

## What you need

- An AI coding agent. The practice works with [Pi](/start/set-up-pi) and with [Claude Code](/start/set-up-claude-code). Skills use the open Agent Skills format, so other agents can read them.
- A computer with `bash` and `git`. The practice is tested on Linux only. macOS should work, because the guards are Bash scripts. Windows needs WSL. Neither is tested.
- A model subscription or API key. [What it costs](/start/cost) has real numbers.

## Where to start

| You want to | Read |
|---|---|
| Understand what this is | [Introduction](/start) |
| Try it in about 30 minutes | [Quickstart](/start/quickstart) |
| Build a new app from an idea | [Start your own project](/guides/start-your-own-project) |
| Use it in a repo that already exists | [Bring the practice to an existing codebase](/guides/existing-codebase) |
| Know what it costs | [What it costs](/start/cost) |
| Look up a word | [Introduction: words you will meet](/start#words-you-will-meet) |
| Answer a quick question | [FAQ](/start/faq) |

Every rule rests on one idea: catch each mistake at the highest layer that can hold it. See [The quality funnel](/explanation/quality-funnel).

[Komputa](https://komputa.io) is a consultancy that builds software with governed coding agents. This site is the method we use.
