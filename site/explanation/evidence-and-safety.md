---
title: Evidence and safety
description: What the practice has measured, what it has not, where your code and secrets go, and what a bad merge costs and how you undo it.
---

This page answers the questions of a careful reader: does it work, is it safe, and what happens when it goes wrong. It gives numbers where they exist, and says so where they do not.

## What the numbers show

The numbers come from `scripts/program-scorecard.py`, which reads the merged pull requests of a repo from git. This run is the practice repo itself, from 14 to 26 November 2026. One operator worked with many parallel agents. The repo holds the practice, its checks and the Sitrep Live app.

| Measure | Value |
|---|---|
| Pull requests merged | 239 in 290 hours of wall time |
| Merged for each day | about 20 |
| Median time from the first commit of a pull request to its merge | 0.2 hours (about 12 minutes) |
| Fix pull requests as a share of all | 29% |
| Test functions in the tree | 261 before the first merge, 674 at the last |

Read these with care:

- **They measure speed, not quality.** A high merge rate with a 29% share of fixes means that about three in ten merged changes repaired something. It does not say how many defects reached a user. Nobody ran a controlled comparison with and without the practice.
- **They come from one operator and one repo.** Your numbers will differ.
- **Many pull requests are small.** The median pull request took 12 minutes because most are one-file fixes and docs changes. A new feature takes longer.

[What it costs](/start/cost) gives the spend for the same period.

## Where your code and secrets go

| What | Where it goes |
|---|---|
| Your code, and what the agent reads in a session | The model provider that you chose for your agent, as part of each prompt. Read its data terms. |
| Your commits, branches and pull requests | Your forge (GitHub or OneDev), as in any project. |
| Secrets | Nowhere by design. The rules say "never put a secret in a file or a command". |
| Telemetry | The practice sends none itself: it is files and scripts on your machine. Sitrep Live is optional, and you host it yourself. Your agent and its model provider have their own terms. |

Two guards back the secret rule. `block-secret-write.sh` refuses a write that holds a secret pattern, such as a token or a private key. `block-credential-read.sh` refuses a read of a credential file. A secret that you must give a script is read at run time by a command that you name once, in `vault_command` ([Start your own project](/guides/start-your-own-project)). The template's CI also scans for verified secrets in history every night.

## What a guard stops and what it does not

A guard is a script that runs before each tool call and refuses what must never run. Examples: a forced push, a delete that cannot be undone, a secret written to a file, killing a process by name, a container that leaves root-owned files. [Gates](/reference/gates) lists each one.

A guard is a net, not a sandbox:

- **It reads one command at a time.** It does not see what a script file does when the agent runs it, a command run over `ssh`, or text piped into a shell. The [rules](/reference/rules) list these gaps for each guard.
- **The agent runs with your user's permissions.** What your account can do, the agent can try. For work that you do not trust, use a separate account, a container or a throwaway machine.
- **A written rule can be skipped.** Only a guard or a CI check holds a rule that must not break. That is why the [quality funnel](/explanation/quality-funnel) moves each lesson up to a machine.

## What a bad merge does, and how you undo it

A merge needs these, and the forge refuses it without them:

- Every required check passed on the head commit. In the practice repo these are `check`, `template`, `docs` and `Duplicate code`.
- No force push and no delete of `main`.
- A merge commit, not a squash. The merge names the green commit, so that a late push cannot slip in.

Because each merge is one commit on `main`, you undo it with one command:

```sh
git revert -m 1 <merge commit>
```

Open a pull request with the revert. The agent can do this for you: "Revert the last merge."

A deploy has its own limit. The rules say to run the repo's live check after each deploy, and to roll back by the repo's own path when it fails, then stop. The deploy script of a repo should back up its data first. A change that touches data which cannot be restored is tier 3: it gets an extra adversarial review before it merges. See [the tiers](/reference/rules).

### A real failure

On 26 November 2026 an unattended agent ran `pkill -f` with the name of an app. The pattern also matched the operator's own live copy, and the app was down for 54 minutes. No data was lost. The fix was a new guard, `block-name-kill.sh`, that refuses `pkill` and `killall` in every session. This is the practice at work: a mistake got through, and a machine now refuses it.

## What this page cannot tell you yet

These figures do not exist, and this site gives none until measured data does:

- The cost of a small run: one person, one agent at a time.
- What a team gains or loses. Nobody has run the practice with a team.
- How many defects reach a user, with and without the practice.

Do not plan from a guess. Measure your own with a pilot, below.

## Run a pilot

Measure it on your own work before you decide. Use one developer and two weeks, in one repo.

1. Before you start, run the scorecard on the repo's last two weeks, for a baseline: `scripts/program-scorecard.py --repo <repo> --since <date> --until <date>`. It needs merge commits or squash commits that name the pull request.
2. The developer uses the practice for two weeks, with the install from [Set up Pi](/start/set-up-pi) or [Set up Claude Code](/start/set-up-claude-code).
3. Run the scorecard on those two weeks. Compare pull requests merged for each day, the median time from the first commit to the merge, and the fix share.
4. Read the spend from the agent's own usage page (see [What it costs](/start/cost#how-to-measure-your-own-spend)).
5. Ask the developer what the guards refused, and whether any refusal was wrong. [Gates](/reference/gates) says how to change a guard that is wrong.

Do not compare the number of pull requests alone. A fix share that climbs means changes are being repaired after they merge.

## Licence and support

The practice is free. It is under the MIT licence (`LICENSE`: "Copyright (c) 2026 Komputa").

Support is best effort. The practice has one maintainer. To report a problem or ask a question, open an issue in the practice repo. There is no response time, and no paid support.

## What you lose if you skip the practice

You can use your agent without the practice. The skills are plain Agent Skills, so any agent can read them. You lose what the practice adds on top: the guards, the verifier that did not write the change, the tier that sizes the checks to the risk, and the rule that each mistake is caught at the highest layer that can hold it. Without them, your own review is the only check, and it becomes the slowest step.

## Next

- [The quality funnel](/explanation/quality-funnel) explains why the layers are in this order.
- [The rules](/reference/rules) lists every rule and what holds it.
