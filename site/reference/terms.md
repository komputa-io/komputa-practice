---
title: Terms
description: Every word of the practice that a new reader may not know, in alphabetical order, with a link to where it is explained.
---

Use this page to look up a word. A word in **bold** inside an entry has its own entry. For the eleven words that you need first, read [Words you will meet](/start#words-you-will-meet).

## A

**Agent.** The AI coding tool that does the work in your session. Pi and Claude Code are agents. Also used for one run of an agent: "a verifier agent".

**Acceptance check.** One statement that a run of the real software can show to be true or false, such as "a discount of 10% takes 10% off the total". A **plan** lists them. The **Reviewer** runs them.

**`@` import.** A line in an instructions file, such as `@~/Code/komputa-practice/rules/working-rules.md`, that makes the agent read another file as part of it. Claude Code reads it itself. Pi has none, so the adapter expands it.

## B

**Board.** The design that you chose for one screen in the design interview: a page or a screenshot that the agent saved in the repo. The agent builds the screen to it, and the Reviewer lists each difference. See [Design by interview](/guides/design-by-interview).

**Brief.** The one-page file (`docs/brief.md`) that says what to build and how you will know it is done. The Shaper role writes it. See [`app-brief`](/reference/playbook-skills#app-brief).

## C

**CI (continuous integration).** The jobs that your forge runs on every pull request, such as the **gate**. A merge waits for them to pass.

**Copier.** The tool that makes a repo from the **template**, and later updates it (`copier update`). See [Start your own project](/guides/start-your-own-project).

**Context window.** The amount of text that a model can read at one time. A long session fills it. See [Context economics](/explanation/context-economics).

**CLAUDE.md.** The instructions file that Claude Code reads at the start of every session. A repo has one, and you have a global one in `~/.claude`. Pi's file of the same kind is `AGENTS.md`. Many agents read `AGENTS.md`.

## D

**Default taken.** A line that the agent writes in its report when it chose a sensible default instead of asking you. It starts with `Default taken:`, so that you can find it and change the choice.

**Deslop.** A CI job on each pull request. It finds code that the pull request copied, and asks for a decision: fix it, or record why it stays.

## E

**Environment file.** A file outside any repo (for example `~/komputa-env.yml`) with the answers that are the same for every repo you make, so **Copier** asks about them once. See [Start your own project](/guides/start-your-own-project).

## F

**Forced push.** A `git push --force`. It overwrites history on the remote. A **guard** refuses it, except in one safe form.

**Forge.** The service that hosts your repos, issues and pull requests. GitHub and OneDev are forges. See [Forge vocabulary](/conventions/forge-vocabulary).

## G

**Gate.** The checks that a repo runs before a commit or a merge: format, lint, types, tests. In a project from the **template** it is `scripts/gate.sh`. Not the same as a **guard**.

**Guard (hook).** A script that runs before each tool call that the agent makes, and refuses what must never run, such as a forced push or a secret written to a file. An agent cannot skip a guard. The word "hook" is the Claude Code name for the same thing. See [Gates](/reference/gates).

## H

**Handoff.** A file that a session writes before it ends, so that the next session continues the work.

**Harness.** The program that runs the model and its tools: Pi or Claude Code. The practice is the same on both. [Set up Pi](/start/set-up-pi) and [Set up Claude Code](/start/set-up-claude-code) cover the difference.

**Herdr.** A terminal manager. A worker runs in a pane that you can watch. `hc` is its command. See the [`herdr`](/reference/playbook-skills#herdr) skill.

## L

**Lead.** A session that starts **workers** and merges their pull requests. A session that works alone is its own lead. See [Lead-only rules](/reference/lead-rules).

## M

**MCP server.** A small program that gives an agent extra tools, for example the Claude Design tools. The agent calls them like its own. You connect one once, in the agent's settings.

**Merge commit.** The way the practice merges a pull request. It keeps each commit of the branch. It never squashes. The merge names the green commit, so that a late push cannot slip in.

## O

**Operator.** You: the person who runs the program, says go and decides what only a person can.

**Owner.** The worker that builds one pull request, from its plan to its report. See [worker templates](#w).

## P

**Pi.** The coding agent from [pi.dev](https://pi.dev) that the practice runs on first. It is an **agent**, and its **harness** is the same program. See [Set up Pi](/start/set-up-pi).

**poteto-mode.** The pstack skill that plans, builds and checks a tier 2 or 3 change, and starts the verifier. See [Set up Pi](/start/set-up-pi#what-pstack-is-and-whether-you-need-it).

**Playbook.** A written procedure for one kind of work, such as starting a new app or fixing a bug. See [Playbooks](/guides/playbooks).

**Plan.** A short text: one paragraph for each pull request, with its tier, its risks and its **acceptance checks**. You read it before you say go.

**Program.** One planned piece of work, built as one or more pull requests by one session. See [The life of a program](/explanation/life-of-a-program).

**pstack.** A set of skills and **playbooks** for coding agents, with a setting for the model of each role. The practice adds its own steps to pstack's playbooks. pstack is made by a third party. [Set up Pi](/start/set-up-pi) installs it.

**Prompt nudge.** An optional hook. When your prompt looks like a **playbook**, it shows one line with the playbook that fits. It is advice and never blocks a prompt. Type `skip` to turn it off for the session.

**Pull request (PR).** A request to merge a branch into `main`. The agent opens one for each unit of work.

## R

**Reviewer.** The role that checks the work on the real software. It is always a different agent from the **Developer**. See [The six roles](/explanation/roles).

**Rule.** A written instruction, such as "merge only when every check passed". A rule is prose, so an agent can skip it. A **guard** cannot be skipped.

## S

**Sitrep Live.** A dashboard that shows what your agents did, what they are doing now and what waits on you. See [Sitrep Live](/explanation/sitrep-live).

**Skill.** A folder with a `SKILL.md` file. It tells the agent how to do one kind of job. See [Skills by role](/reference/playbook-skills).

**Slash-only skill.** A skill that the agent never loads alone. You type its command: `/skill:<name>` in Pi, `/<name>` in Claude Code.

## T

**Template.** The project template: a starting repo with the **gate** and **CI** set up. It also keeps your repo current (`copier update`). See [Template questions](/reference/template-questions).

**Tenant.** One separate set of data, owned by a person or a company. A project with many tenants must keep each tenant's data apart. The template asks about tenants because the data model depends on the answer.

**Tier.** The size of the process for one change, set by risk. The agent picks it and says which and why in its reply, and you can overrule it. 1 is a fix, 2 is a feature, 3 is high risk (security, money, data that cannot be restored). A higher tier gets more checks. See [the rules](/reference/rules).

## V

**`vault_command`.** A question in your **environment file**: the command you would use to read one secret, such as your password manager's command-line tool. The gate and CI only name it in their messages; the template never runs it. With no such tool, any short word works, for example `pass`.

**Verifier.** A **Reviewer** agent that runs the **acceptance checks** of one pull request on the real code and reads its diff. It did not write the change.

## W

**Watcher.** A timer that notices a long session that stopped with work left, and nudges it. See [The watcher](/explanation/the-watcher).

**WSL (Windows Subsystem for Linux).** Linux that runs inside Windows. The practice needs it on Windows. It is not tested.

**Worker.** An agent that a **lead** starts in its own terminal to build or check one thing. Herdr starts it from a **worker template**: owner, implementer, fixer or reviewer. The site says "worker template", and keeps the word "role" for the six jobs.

**Worktree.** A second folder of the same git repo, on its own branch. A session that shares a checkout with another session works in its own worktree.
