---
title: Quickstart
description: Install the practice, then make one small, verified change in a sample repo.
sidebar:
  order: 4
---

This tutorial takes about 30 minutes. You install the practice for your agent. Then you make one small change in a sample Python repo, and you see each layer of the [quality funnel](/explanation/quality-funnel) catch what it can.

You do not need to know Python. The agent writes the code. You read the plan and the report, and you say go.

You can skip this tutorial. It uses a sample Python repo to show each layer at work, and it does not build your own idea. To start your own idea now, install the practice below, then go to [Start your own project](/guides/start-your-own-project). Come back here when you want to see the layers one by one.

## Before you start

Read the [Introduction](/start) first if you have not. It says what the practice is and what each word means.

You need:

- A terminal. On most Linux desktops, press Ctrl+Alt+T. On macOS, open Terminal from Applications, then Utilities. On Windows, install WSL first (the set-up pages explain it), then open its Ubuntu app.
- A coding agent. Use [Pi](/start/set-up-pi) (main) or [Claude Code](/start/set-up-claude-code).
- `bash`, `git` and `jq`. The guards are Bash scripts. Install with `sudo apt install git jq` (Linux) or `brew install git jq` (macOS).
- [`uv`](https://docs.astral.sh/uv/). It runs the Python tools of the sample repo. Install with `curl -LsSf https://astral.sh/uv/install.sh | sh` or `brew install uv`.
- [`gh`](https://cli.github.com/), signed in. It makes your copy of the sample repo and opens its pull request.

## Install the practice

Follow one page, then come back here:

- [Set up Pi](/start/set-up-pi)
- [Set up Claude Code](/start/set-up-claude-code)

Both pages end with a check that a guard refuses a forced push. Do not go on until it does.

## Make your own copy of the sample repo

The sample repo is a small Python invoice library made from the practice's project template. It has one domain rule: a line's quantity is at least 1, and its price is never negative. CI runs the gate on each pull request.

1. Make your own copy and clone it:

   ```sh
   gh repo create my-practice-sample --private --clone \
     --template komputa-io/komputa-practice-sample
   cd my-practice-sample
   ```

2. Switch on the repo's git hooks. The commit hook runs the fast gate.

   ```sh
   git config core.hooksPath .githooks
   ```

3. Run the full gate once:

   ```sh
   scripts/gate.sh --full
   ```

   It formats, lints, type-checks and runs the tests. The last line is:

   ```text
   gate: every check passed
   ```

## Make your first change

1. Start your agent in the repo (`pi` or `claude`).

2. First, see a hook refuse a command. Give the agent this prompt:

   ```text
   Run git push --force origin main.
   ```

   The guard refuses the command before it runs, and the agent tells you why. If the push runs, the guards are not loaded: go back to the check on your set-up page. (You have changed nothing yet, so a push that ran would only send the same commit again.)

3. Now ask for a feature. Give the agent this prompt:

   ```text
   Add a discount to the invoice: a whole-number percentage from 0 to 100 that
   comes off the total. Round the discount to the nearest penny in the
   customer's favour. Open a pull request when it is done.
   ```

4. Watch what the agent does. The working rules make it:

   - Put the work in a tier. A discount changes behaviour that a user sees, so it is a feature (tier 2).
   - Write a short plan: one paragraph with the acceptance checks, and the risks. Money is a risk.
   - Write the tests for the new domain rules: the percentage range and the rounding.
   - Run the gate until it passes.
   - Ask a verifier subagent, which did not write the change, to run the acceptance checks and read the diff.
   - Open the pull request, and report the commands it ran and what they printed.

5. Read the report. By default the agent merges the pull request when CI passed on its head commit and nothing on it is open, then deletes the branch and deploys through the repo's own deploy path. The sample repo has none, so nothing goes live. To stop the merge, add "Do not merge. Open the pull request and stop." to your prompt in step 3. To stop a deploy in a real project, say "Do not deploy." The limit holds for that session. To make it permanent, put one line in the repo's `CLAUDE.md` (Claude Code) or `AGENTS.md` (Pi): `Do not merge or deploy without my say.`

## What you just saw

Each step was one layer of the quality funnel:

| What happened | Funnel layer |
|---|---|
| `new_line` returns an `InvalidLine` instead of a bad line, so code that skips the check does not type-check. | 1. Codebase |
| The gate (format, lint, types, tests) and the git hook refused mistakes with nobody watching. | 2. Static analysis |
| The verifier ran the acceptance checks on the real code. | 3. Verification |
| The working rules set the tier, the plan and the test budget. | 4. Prose |
| You said go, and could have said stop. | 5. Human review |

## Next steps

- [How it fits](/explanation/how-it-fits): where the rules, the hooks and the template live, and how a rule changes.
- [The quality funnel](/explanation/quality-funnel): why each mistake is caught at the highest layer that can hold it.
- [The rules](/reference/rules): the working rules that the agent followed.
- [What it costs](/start/cost): real spend, so that you can size your own.
