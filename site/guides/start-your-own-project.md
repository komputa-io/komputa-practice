---
title: Start your own project
description: Make a new repo from the project template, put it on your forge, and shape and build your idea with Antigravity, Pi, or Claude Code.
sidebar:
  order: 0
---

Use this guide when you have an idea and no repo yet. You create an empty project from the template, push it to your forge, and start your agent in it. The agent then follows the [new app playbook](/guides/playbooks/new-app).

If you already have a repo, read [Bring the practice to an existing codebase](/guides/existing-codebase) instead.

## Before you start

- The practice is installed for your agent: [Set up your agent](/start/set-up) (Antigravity, Pi, or Claude Code).
- You have `git` and [`uv`](https://docs.astral.sh/uv/). `uv` runs [Copier](/reference/terms#c), the tool that creates a repo from the template. Install them with `sudo apt install git` and `curl -LsSf https://astral.sh/uv/install.sh | sh` (Linux), or `brew install git uv` (macOS).
- You have an account on a [forge](/reference/terms#f) (GitHub or OneDev) with its command-line tool signed in: `gh` for GitHub or `odev` for OneDev.

You do not need to finish the [Quickstart](/start/quickstart) first, though it is a fast way to test the guards on a sample repo.

## Steps

1. **Make your environment file.** It holds the answers shared by every repo you create, so Copier asks about them once. Copy the example outside any repo and fill it in:

   ```sh
   cp ~/Code/komputa-practice/instances/example.yml ~/komputa-env.yml
   ```

   | Key | What to put |
   |---|---|
   | `vault_command` | The command you use to read a secret (for example your password manager's CLI). The gate and CI only name it in messages; the template never runs it. With no password manager, any short word works, such as `pass`. |
   | `forge` | `github` or `onedev`. Decides which CI pipeline the repo receives. |
   | `pstack_plugin` | Leave empty by default. Only set this if you explicitly want optional `pstack` workflows for Tier 2 and Tier 3 pull requests. |

2. **Make the project.** Copier creates the folder, initializes git, enables `.githooks`, seeds `AGENTS.md` (with `CLAUDE.md` importing `@AGENTS.md`), and installs the quality gate:

   ```sh
   uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
     https://github.com/komputa-io/komputa-practice.git ~/Code/my-tool
   ```

   `--trust` lets Copier run the setup commands in `copier.yml` (`_tasks`): `git init` if needed, set `core.hooksPath` to `.githooks`, ensure `AGENTS.md` points to `scripts/gate.md`, create `.secrets.baseline`, and install starter lock files for new Python or TypeScript projects.

3. **Answer the questions.** Every question without a default is an architectural decision that the house rules read. For a small personal web tool:

   | Question | Answer |
   |---|---|
   | `kind` | `app` |
   | `tenants_now`, `tenants_later` | `one`, unless other people or organisations keep separate data (a [tenant](/reference/terms#t) is one isolated set of data) |
   | `users_now`, `users_later` | `one`, unless other people will sign in |
   | `languages` | `typescript` (answer yes to Next.js for a React front end), `python`, `dotnet`, or `rust` |

   The agent does not guess these answers, and changing them later updates the expected data model. See [Template questions](/reference/template-questions) for the full list.

4. **Make the first commit.** The pre-commit hook runs `scripts/gate.sh --fast`, proving the gate works before any feature code lands:

   ```sh
   cd ~/Code/my-tool
   git add -A
   git commit -m "chore: start from the template"
   ```

5. **Put it on your forge.** On GitHub:

   ```sh
   gh repo create my-tool --private --source . --push
   ```

   On OneDev:

   ```sh
   odev project create my-tool --parent <group>
   git remote add origin <clone URL>
   git push -u origin main
   ```

   See [GitHub and OneDev commands](/guides/forge-commands) for every forge operation side by side.

6. **Start your agent in the repo and state your idea.** Open the folder in **Antigravity** (or start `pi` or `claude` in `~/Code/my-tool`). Begin with "New app" so the [new app playbook](/guides/playbooks/new-app) triggers:

   ```text
   New app: a small tool that tracks my reading list. Pressure-test the idea with me
   first, write a one-page brief in docs/brief.md, then plan it. Do not merge or
   deploy anything until I say.
   ```

   - **Four-step workflow across every agent (Antigravity, Claude Code, Pi, or [Practice Lite](/guides/practice-lite)):** `/grill-me` to challenge scope and produce a **1-page Brief/Plan Artifact** (`RequestFeedback: true`, or `docs/brief.md`) → optional **Google Stitch (`stitch` MCP)** to lock visual direction and `DESIGN.md` → `/goal` to build slice by slice inside guards and `scripts/gate.sh` → `/verify` (or an independent `Verifier` subagent via `invoke_subagent`) to prove acceptance checks live → `/learn` to turn any recurring correction into a versioned rule.
   - **Day-0 Spike vs. Graduation:** Starting fast without Copier (or dropping in [Practice Lite](/guides/practice-lite) on Windows) is fine for a Day-0 prototype — just make an initial commit and push to a remote (OneDev or GitHub) on Slice 1 so work never sits only on local disk. Once the app is deployed to production or crosses two days of active use, graduate it onto `scripts/gate.sh` (Copier or `starter/practice-lite`), CI, and pull requests.
   - **In Pi or Claude Code:** `scripts/install.sh` installs the same `/grill-me`, `/goal`, `/verify`, and `/learn` commands alongside the playbook prompt nudge (`new-app`).
   - **Lean global skills:** Keep your global skill set minimal; link specialized repo skills (such as isometric diagram kits or media tools) only into the repository's `.agents/skills/` folder where they are needed, or read them on demand.

## What happens next

The agent follows the playbook step by step:

1. **Shaping gate (no coding unbaked ideas):** It challenges ambiguous scope via `/grill-me` and writes a 1-page Brief/Plan Artifact (`RequestFeedback: true`, or `docs/brief.md`) naming goal, non-goals, data/tenant profile, risk tier, PR slices, and concrete acceptance checks — waiting for your explicit go-ahead before editing code.
2. **Optional UI direction:** For user-facing apps, Google Stitch (`stitch` MCP) or a lightweight HTML prototype locks `DESIGN.md` and key screens before component code is written.
3. **Architecture:** Using `house-architecture`, it settles the data model, module boundaries, and public contract.
4. **Autonomous build and independent verification:** It builds one pull request at a time inside Terminal Sandbox, guards, and `scripts/gate.sh` using the matching language skill (`house-python`, `house-typescript`, `house-dotnet`, `house-shell`). For Tier 2 and Tier 3 changes, an independent verifier runs every acceptance check live against the built artifact and audits the diff.

Read [Run large work as a program](/guides/large-work) for the full multi-PR walkthrough, or follow the worked example in [Tutorial: build a habit tracker](/guides/tutorial-habit-tracker).

## Merge and deploy: you set the limit

By default, an agent may merge a pull request once every required CI check passes on the head commit and the verifier reports PASS (for Tier 2/3), and deploy via the repo's own deploy path. A new repo has no deploy path until you add one, so nothing deploys by surprise.

Override this for a single session by saying:

```text
Do not merge. Open the pull request and stop.
```

```text
Merge, but do not deploy.
```

To make the limit permanent for the repo, add one line to the repo's `AGENTS.md` (which `CLAUDE.md` imports via `@AGENTS.md`):

```text
Do not merge or deploy without my say.
```

The working rules honour repo-level restrictions in every session across Antigravity, Pi, and Claude Code.

## Next steps

- [Build a change](/guides/build-a-change): how a single pull request moves from prompt to merge.
- [Run large work as a program](/guides/large-work): driving a multi-PR plan cleanly.
- [Tutorial: build a habit tracker](/guides/tutorial-habit-tracker): a complete recorded run from empty folder to merged app.
