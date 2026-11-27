---
title: Introduction
description: What Komputa Practice is, who it is for, the six roles, what you do and what the agent does, and the words you will meet.
sidebar:
  order: 1
---

Komputa Practice is a way to build software with an AI coding agent. It was built and measured with one person in charge. To use it with a team, read [Use it in a team](/guides/team). You bring the idea and make the decisions. The agent does the work. A second agent checks it. Rules and checks stop the mistakes that cost money, data or trust.

This page is for anyone who wants to know what the practice is before they install it. You need no experience with coding agents. To install it straight away, go to the [Quickstart](/start/quickstart).

## The problem

A coding agent writes code faster than a person can review it. When your review is the only check, it fills with mistakes that a cheaper check could have caught, and it becomes the slowest step.

The practice answers with one rule: catch each mistake at the highest layer that can hold it, and keep your review for what only a person can decide.

<img class="figure-light" src="/figures/quality-funnel.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">
<img class="figure-dark" src="/figures/quality-funnel-dark.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">

The top layer is the code itself: a good design makes the mistake impossible to write. The next layers are machines that refuse the mistake, then runs of the real software. Written rules come fourth, because nothing fails when an agent skips one. You are the last layer. [The quality funnel](/explanation/quality-funnel) explains each layer.

## Six roles

A team splits software work between people with different jobs. The practice keeps those jobs and gives them to agents. One agent wears five roles in turn. A different agent plays the sixth, because a reviewer that wrote the code cannot see its own mistakes.

<img class="figure-light" src="/figures/roles.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">

| Role | What it does | Skills it uses |
|---|---|---|
| Shaper | Asks you questions and writes a one-page brief of what to build. | `forge-idea`, `app-brief` |
| Architect | Chooses the structure: where code goes, what the data looks like. | `house-architecture` |
| Designer | Makes the screens and checks them. | `open-design`, `design-review` |
| Developer | Writes the code and the tests. | `house-python`, `house-typescript`, `house-dotnet` |
| DevOps | Builds the pipeline, deploys and watches the service. | `house-delivery`, `house-otel` |
| Reviewer | Runs the checks on the real code and tries to break the change. | the verifier role |

You do not have to start a role by hand. The agent moves between them as the work needs. [The six roles](/explanation/roles) says what each one hands on and what you decide.

## What you do and what the agent does

| You | The agent |
|---|---|
| Say what you want, and answer its questions. | Asks the questions, then writes the brief and a short plan. |
| Read the plan and say go. | Builds one pull request at a time, with tests. |
| Read the report. | Runs the checks and asks a verifier to run them again. |
| Decide what only a person can: money, risk, taste. | Merges when every check passed, and reports each merge. |

You stay in charge. The agent never needs your answer to a question that a run can settle. It makes a sensible choice, records it and tells you.

## Platform and cost

- The practice is tested on Linux only. macOS should work, because the guards are Bash scripts. Windows needs [WSL](/reference/terms#w) (Linux inside Windows). Neither is tested.
- [What it costs](/start/cost) gives the real spend of one run: about $300 a day at API rates for many parallel agents, and about $4 for the median pull request.

## Your first hour

1. Read this page (10 minutes).
2. Install the practice for your agent: [Set up Pi](/start/set-up-pi) or [Set up Claude Code](/start/set-up-claude-code) (15 minutes).
3. Follow the [Quickstart](/start/quickstart). You see a guard refuse a forced push, then you ask for one small feature and read the agent's plan and report (30 minutes).

The smallest useful path stops there. You can leave out each of these, and start again later:

| You can skip | When you need it |
|---|---|
| The [Quickstart](/start/quickstart) | When you want to see each layer work on a sample repo. |
| The project template and Copier | When you start a new app or bring a repo in. You can first talk to the agent in a plain folder, with the guards and the rules installed. |
| pstack | When you want the playbooks or the model for each role. Without it you have the guards and the rules only. |
| The watcher, herdr and Sitrep Live | When you run many agents, or sessions that nobody watches. |

## How the pieces fit

<img class="figure-light" src="/figures/how-it-fits.png" alt="How the pieces fit: the practice repo's rules, hooks and skills link into your agent setup, which your agent loads together with pstack's roles. Your agent sends pull requests to your repo, which the project template started.">
<img class="figure-dark" src="/figures/how-it-fits-dark.png" alt="How the pieces fit: the practice repo's rules, hooks and skills link into your agent setup, which your agent loads together with pstack's roles. Your agent sends pull requests to your repo, which the project template started.">

- **Rules, hooks and skills** live in the practice repo. You link them into your agent's setup.
- **pstack** gives the agent its playbooks and the model for each role.
- **Your agent**, in one session, loads all of it. It plans the work, builds each pull request, asks a verifier to check it, and merges.
- **The project template** starts your repo with its gate, its CI and an instructions file for the agent.

[How it fits](/explanation/how-it-fits) says who owns each part and how a rule changes.

## Words you will meet

| Word | Meaning |
|---|---|
| Operator | You: the person who runs the agent and says go. |
| Agent | The AI coding tool that does the work (Pi or Claude Code). |
| Skill | A folder with a `SKILL.md` file. It tells the agent how to do one kind of job well. The agent loads it when the job matches. |
| Rule | A written instruction, such as "merge only when every check passed". Prose, so an agent can skip it. |
| Hook or guard | A small script that runs before each action the agent takes, such as a command or a file write. It refuses the few actions that must never run, for example a forced push. The agent cannot skip it. |
| Gate | The checks that run on your code before a commit or a merge: formatting, rules for clean code, types and tests. A commit or merge waits until they pass. |
| Tier | The size of the process for one change, set by how much a mistake would cost: 1 (a fix), 2 (a feature), 3 (high risk). The agent picks the tier, says which and why in its reply, and you can change it. Higher tiers get more checks. |
| Verifier | A second agent that runs the acceptance checks of one pull request on the real code and reads its diff. It did not write the change. |
| Forge | The service that hosts your repos and pull requests, such as GitHub or OneDev. |
| Program | One planned piece of work, built as one or more pull requests. |
| Playbook | A written procedure for one kind of job, such as starting a new app. See [Playbooks](/guides/playbooks). |
| pstack | A set of skills and playbooks from a third party, with the model for each role. [Set up Pi](/start/set-up-pi#what-pstack-is-and-whether-you-need-it) says what it adds and whether you need it. |
| Template | The project template: a starting repo with the gate and CI already set up, kept current with `copier update` (Copier is the tool that makes a repo from a template). |

The full list is on the [Terms](/reference/terms) page.

## Next steps

- [Set up Pi](/start/set-up-pi) or [Set up Claude Code](/start/set-up-claude-code).
- [Quickstart](/start/quickstart): make your first verified change.
- [Start your own project](/guides/start-your-own-project): the path from an idea to working software.
- [Changes](/reference/changes): every pull request merged into the practice, by version.
