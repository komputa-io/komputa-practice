---
title: Start your own project
description: Make a new repo from the project template, put it on your forge, and tell the agent your idea. For someone with an idea and no repo yet.
sidebar:
  order: 0
---

Use this guide when you have an idea and no repo. You make an empty project from the template, put it on your forge, and start your agent in it. The agent then runs the [new app playbook](/guides/playbooks/new-app).

If you already have a repo, read [Bring the practice to an existing codebase](/guides/existing-codebase) instead.

## Before you start

- The practice is installed for your agent: [Set up Pi](/start/set-up-pi) or [Set up Claude Code](/start/set-up-claude-code).
- You have `git` and [`uv`](https://docs.astral.sh/uv/). `uv` runs [Copier](/reference/terms#c), the tool that makes a repo from the template. Install them with `sudo apt install git` and `curl -LsSf https://astral.sh/uv/install.sh | sh` (Linux), or `brew install git uv` (macOS).
- You have an account on a [forge](/reference/terms#f) (the service that hosts your repos: GitHub or OneDev) and its command-line tool signed in: `gh` for GitHub, `odev` for OneDev.

You do not need to do the [Quickstart](/start/quickstart) first. It teaches the same ideas on a sample repo, and you can do it later.

## Steps

1. **Make your environment file.** It holds the answers that are the same for every repo you make, so Copier asks about them once. Copy the example to a place outside any repo, and fill it in:

   ```sh
   cp ~/Code/komputa-practice/instances/example.yml ~/komputa-env.yml
   ```

   | Key | What to put |
   |---|---|
   | `vault_command` | The command you would use to read a secret, for example your password manager's command-line tool. The gate and CI only name it in their messages: the template never runs it. With no such tool, any short word works, for example `pass`. The practice never stores a secret in a file. |
   | `forge` | `github` or `onedev`. It decides which CI file the repo gets. |
   | `pstack_plugin` | Leave it empty for no pstack. To build with pstack, give the id of your Claude Code install, usually `pstack@pstack-claude` (the [tip splitter tutorial](/guides/tutorial-tip-splitter#stage-1-make-the-project) does this). |

2. **Make the project.** Copier makes the folder, starts a git repo in it and switches on the git hooks:

   ```sh
   uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
     https://github.com/komputa-io/komputa-practice.git ~/Code/my-tool
   ```

   `--trust` lets Copier run the template's setup commands: `git init` if the folder is not a repo, set `core.hooksPath` to `.githooks`, add a pointer to `scripts/gate.md` to `CLAUDE.md`, make a detect-secrets baseline, and, for Python, run `uv lock`. Read them under `_tasks` in `copier.yml`.

3. **Answer the questions.** Each one with no default is a decision that the architecture rules read. For a small web tool that only you use:

   | Question | Answer |
   |---|---|
   | `kind` | `app` |
   | `tenants_now`, `tenants_later` | `one`, unless other people will each keep separate data (a [tenant](/reference/terms#t) is one separate set of data) |
   | `users_now`, `users_later` | `one`, unless other people will sign in |
   | `languages` | `typescript`. Say yes to the Next.js question for a React front end. |

   The agent does not guess these. When your answer changes later, the data model changes with it. [Template questions](/reference/template-questions) lists every question.

4. **Make the first commit.** The commit hook runs the fast gate, so a pass here shows that the gate works. A new TypeScript project gets a `package.json` and its packages from the template, so the hook passes. If your template is older than that change, the hook fails until you install the packages by hand: the [tutorial](/guides/tutorial-habit-tracker#stage-2-install-the-packages-then-commit) has the commands.

   ```sh
   cd ~/Code/my-tool
   git add -A
   git commit -m "chore: start from the template"
   ```

5. **Put it on your forge.** On GitHub:

   ```sh
   gh repo create my-tool --private --source . --push
   ```

   On OneDev, make the project, add it as `origin` and push `main`: `odev project create my-tool --parent <group>`, then `git remote add origin <clone URL>` and `git push -u origin main`. [GitHub and OneDev commands](/guides/forge-commands) gives each task for both forges. CI and the pull request flow need the repo on the forge.

6. **Start your agent in the repo and say what you want.** Start `pi` or `claude` in `~/Code/my-tool`. Type your idea in plain words, and begin with the words "new app". For example:

   ```text
   New app: a small tool that tracks my reading list. Interview me first, then
   plan it. Do not merge or deploy anything until I say.
   ```

   The words "new app" make the agent follow the [new app playbook](/guides/playbooks/new-app). On Pi the prompt nudge shows a line that confirms the match. The agent interviews you in its own words. To get the brief, type `/skill:app-brief` (in Claude Code `/app-brief`), and name Open Design in your prompt when you want the screens made there. The [tutorial](/guides/tutorial-habit-tracker) shows a full run.

## What happens next

The agent runs the playbook, role by role:

1. It asks questions until the idea is clear, and writes a one-page brief. You answer.
2. It sketches three screens in a design tool, by an interview and not from a drawing that you bring. You look at them. [Design by interview](/guides/design-by-interview) says how to answer.
3. It chooses the structure and, with the language you set, the stack. It tells you what it chose and why.
4. It writes a short plan with the number of pull requests and the size. You say go, or you cut the scope.
5. It builds one pull request at a time. A second agent runs the checks on each one.

Read [Run large work as a program](/guides/large-work) for the full walkthrough.

## Merge and deploy: you set the limit

By default the agent merges a pull request when every check passed on it, and it deploys through the repo's own deploy path. A new repo has no deploy path until the delivery step of the playbook sets one up, so nothing goes live by surprise.

Say this in the session to stop either one:

```text
Do not merge. Open the pull request and stop.
```

```text
Merge, but do not deploy.
```

The statement holds for the session. Say it again in a new session, or make it permanent: put one line in the repo's `CLAUDE.md` (Claude Code) or `AGENTS.md` (Pi):

```text
Do not merge or deploy without my say.
```

The rules let a repo's own file forbid a merge, so the agent obeys the line in every session.
