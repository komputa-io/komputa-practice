---
title: The six roles
description: The jobs of a software team, and which agent does each one in the practice. What each role hands on, which skills it uses, and what you decide.
---

A software team splits its work between people with different jobs. Each job asks for a different kind of care. The practice keeps those jobs, and gives them to agents.

One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent plays the sixth, the Reviewer. You do not start a role by hand. The agent moves from one to the next as the work needs it, and the [playbook](/guides/playbooks) for the kind of work sets the order.

<img class="figure-light" src="/figures/roles.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="You, the operator, say go. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. A different agent, the Reviewer, checks the work. Gates and hooks refuse what must never run.">

## Why a different agent reviews

An agent that wrote a change reads it the way it meant it. It does not see its own wrong assumptions. A second agent starts without those assumptions, runs the checks on the real software and tries to break it. The Reviewer should also use a different model from the Developer when you can: two models rarely make the same mistake.

A worker that Herdr starts from a template (owner, implementer, fixer, reviewer) is a different thing. This site calls those **worker templates**, so that the word "role" stays with the six jobs on this page.

## The roles

Each role has a group of skills on the [Skills by role](/reference/playbook-skills) page. A skill is a folder of instructions that the agent loads for one kind of job.

### Shaper

**Job.** Turn an idea into something that can be built. It decides what to build and how you will know it works.

**What it hands on.** A one-page brief (`docs/brief.md`) with the outcome, the done check, the scope, three screens, the risks and the size.

**What you decide.** Whether the idea is worth building, and what is in the first version. The Shaper argues against the idea first, because a cheap "no" is better than a finished build that nobody uses.

**Skills.** [`forge-idea`](/reference/playbook-skills#forge-idea), [`app-brief`](/reference/playbook-skills#app-brief).

### Architect

**Job.** Choose the structure that keeps the next change small: the data model, the public contract and the module boundaries. These cost most to change later.

**What it hands on.** A decision on where the logic goes, what the data looks like and how errors travel. For code that already exists, an explanation of how it works and why.

**What you decide.** The answers to the template questions that the structure depends on, such as how many users and tenants there will be.

**Skills.** [`house-architecture`](/reference/playbook-skills#house-architecture), [`how`](/reference/playbook-skills#how), [`why`](/reference/playbook-skills#why), [`teach`](/reference/playbook-skills#teach).

### Designer

**Job.** Make the screens, and make them feel right.

**What it hands on.** Three sketched screens from the brief, then a chosen design built from two or three options and judged on evidence.

**What you decide.** Taste. The agent shows options. You choose.

**Skills.** [`open-design`](/reference/playbook-skills#open-design), [`impeccable`](/reference/playbook-skills#impeccable), [`hallmark`](/reference/playbook-skills#hallmark), [`design-taste-frontend`](/reference/playbook-skills#design-taste-frontend), and the motion skills such as [`animation-vocabulary`](/reference/playbook-skills#animation-vocabulary).

### Developer

**Job.** Write the code and its tests, with the house rules for the language.

**What it hands on.** One pull request at a time, with tests for the domain rules and the happy path, and a run of the real behaviour.

**What you decide.** Nothing during the build, once you said go. You read the report.

**Skills.** [`house-python`](/reference/playbook-skills#house-python), [`house-typescript`](/reference/playbook-skills#house-typescript), [`house-dotnet`](/reference/playbook-skills#house-dotnet), [`pstack:tdd`](/reference/playbook-skills#tdd).

### DevOps

**Job.** Get the work to users and keep it running: the pipeline, the deploy, the health checks and the alerts.

**What it hands on.** A pipeline whose every pin and credential is explicit, a deploy that ends at the last good state when it fails, and an alert that can fire.

**What you decide.** Where the service runs, and when it goes live.

**Skills.** [`house-delivery`](/reference/playbook-skills#house-delivery), [`house-otel`](/reference/playbook-skills#house-otel), [`house-shell`](/reference/playbook-skills#house-shell).

### Reviewer

**Job.** Check the work on the real software, and try to break it. It never reviews its own work.

**What it hands on.** A pass or fail for each acceptance check, with the commands it ran and what they printed.

**What you decide.** Whether a finding matters. A finding that a user would hit stops the release. A small defect does not.

**How the practice sizes it.** A fix needs no Reviewer: the owner's run and the lead's read are enough. A change that a user will see gets one Reviewer. A change with security, money or data that cannot be restored also gets one adversarial review by a reviewer on another model. See [the rules](/reference/rules) for the tiers.

**Skills.** [`design-review`](/reference/playbook-skills#design-review), [`agent-browser`](/reference/playbook-skills#agent-browser), [`blast-radius`](/reference/playbook-skills#blast-radius), [`benchmark-checklist`](/reference/playbook-skills#benchmark-checklist), [`pstack:create-verification-skill`](/reference/playbook-skills#create-verification-skill).

## Skills that fit no single role

Some skills serve every role: running a long build in a pane you can watch, keeping a decision log, catching you up after a break, and turning a mistake into a check. They are in the **Any role** group on the skills page.

## Next

- [The life of a program](/explanation/life-of-a-program) follows one program through these roles, from the plan to the merge.
- [Start your own project](/guides/start-your-own-project) runs the roles on your idea.
