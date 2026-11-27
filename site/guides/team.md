---
title: Use it in a team
description: What is known about using the practice with more than one person, how each person sets it up, and what has not been tested.
sidebar:
  order: 11
---

Use this guide when you lead a team and want to know how the practice fits more than one person. It gives the set-up, and it says plainly what has not been tested.

## What has been measured

The measured use is one operator who runs many agents. Nobody has run the practice with a team of people, and there is no data on how it changes a team's speed or quality. To get your own data, run a [pilot](/explanation/evidence-and-safety#run-a-pilot) with one developer first.

## What each person does

Each person runs their own agent with the same practice.

1. Each person clones the practice to the **same path**, so the import line in their instructions file is the same on every machine.
2. Each person runs the install for their agent: [Set up Pi](/start/set-up-pi) or [Set up Claude Code](/start/set-up-claude-code). The install is global to that person's home folder.
3. The team keeps one [environment file](/reference/terms#e) for the organisation, outside any repo. Each repo takes its shared answers from it.
4. Each repo is made from the template, or brought in as in [Bring the practice to an existing codebase](/guides/existing-codebase). `.copier-answers.yml` records the template version, and `copier update` moves a repo to the newest release.
5. Each person updates their clone with `git pull`. [Set up the practice for daily use](/guides/deploy) says what to do after a pull.

## Where people stay in charge

- The last layer of the [quality funnel](/explanation/quality-funnel) is human review. The practice does not replace it. It tries to leave your reviewers only what a machine cannot decide.
- An agent works under its operator's own login on the forge. A merge that the agent makes is that person's merge. Each report names the checks, the commit they ran on, and what the agent did not check, so the operator can answer for it. The practice has no rule about how many people must approve a pull request. Your forge's branch protection sets that.
- The gate and the CI jobs run on every pull request, whoever wrote it, so a teammate's pull request meets the same checks.
- To stop the agent from merging or deploying, put one line in the repo's `CLAUDE.md` or `AGENTS.md`: `Do not merge or deploy without my say.` Branch protection on your forge can enforce it for everyone.

## What your organisation must decide

The practice cannot answer these for you:

- **Whether your provider's data terms suit your code.** The agent sends your code to the model provider that you chose. Ask your own legal or security team, and read the provider's terms. [Evidence and safety](/explanation/evidence-and-safety#where-your-code-and-secrets-go) lists where each kind of data goes.
- **Who covers for the maintainer.** The practice has one maintainer and gives best-effort support. It is MIT-licensed, so your team can keep a copy and change it. See [Licence and support](/explanation/evidence-and-safety#licence-and-support).
- **How a manager sees progress and spend.** Two ways exist. The scorecard script gives merges, lead time and fix share from git. [Sitrep Live](/explanation/sitrep-live) shows what each agent did, what runs now and what waits on a person, if you host it. Spend comes from the agent's own usage page.

## What is not tested

- Two people working with agents in one repo at the same time. The rules cover agents that share a checkout, but not the merge conflicts between two people.
- A team that reviews the agent's pull requests. How much review they need is for you to learn in the pilot.
- A mix of agents: one person on Pi, another on Claude Code. They read the same rules, but nobody has run a team on both.
- Any setup other than Linux.
