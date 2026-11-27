---
title: FAQ
description: Short answers to the questions people ask first, each with a link to the page that holds the detail.
sidebar:
  order: 6
---

## Do I need herdr?

No. [herdr](/reference/terms#h) is a terminal manager. It is for a worker in a pane that you can watch. One Claude Code session needs none of it. See [The life of a program](/explanation/life-of-a-program).

## Does it work with another agent, such as Codex CLI?

Partly. The house skills are plain Agent Skills, so any agent that reads skills can use them. The secret hook also reads Codex's `apply_patch`. A tool that cannot read [`@` imports](/reference/terms#a) needs the rules pasted into its own instructions. See [Set up the practice for daily use](/guides/deploy#links-or-copies).

## When is there no verifier?

A [verifier](/reference/terms#v) is a second agent that runs a pull request's checks. There is none for a tier 1 change: a fix, docs or a refactor, with nothing a user sees changing. You read the diff and the run instead. See [Build a change](/guides/build-a-change).

## A hook blocked something I needed. What do I do?

Read the `BLOCKED:` line: it says what the hook allows instead. A hook refuses only what must never run or cannot be undone. If the hook is wrong, change it in a pull request with a test; do not switch it off. See [Gates](/reference/gates).

## Can I use it on a codebase without tests?

Yes. The gate fails at first, and says so. Add tests that follow risk: the domain rules and the happy path of each feature first. See [Bring the practice to an existing codebase](/guides/existing-codebase).

## How do I update my setup after a `git pull`?

Linked skills and imported rules update at once. Copy the hooks again and run `gates/check-live.sh`. See [Configuration](/guides/configure#after-a-pull-of-the-practice).

## Which languages does it support?

The house skills cover C# and .NET, Python, TypeScript and shell scripts, plus architecture, services and delivery in any language. The project template also sets up Rust. A language gets a house skill when an active repo uses it.

## Can the agent merge or deploy without asking?

By default it merges a pull request when every check passed, and it deploys through the repo's own deploy path. To stop that for good, put one line in the repo's `CLAUDE.md` (Claude Code) or `AGENTS.md` (Pi): `Do not merge or deploy without my say.` The rules let a repo's file forbid a merge. See [Start your own project](/guides/start-your-own-project#merge-and-deploy-you-set-the-limit).

## Which agent and which plan should I pick?

Pi is the agent the practice runs on first. Claude Code runs it too. Both work with the same rules and guards. Pi talks to the model provider that you set up in it. Claude Code signs in with a Claude subscription or an API key. The docs do not rank plans, and nobody has compared them. Start with the plan you have. [What it costs](/start/cost) shows the spend of one real run, so you can size your own, and [Choose a model](/start/set-up-claude-code#choose-a-model) says where to spend more.

## Can I use only the design part?

Yes. Open Design and Claude Design have their own web pages, and you can use them with no repo. What the practice adds is the interview before the design, the chosen pages saved in the repo, and a check of the build against them. See [Design by interview](/guides/design-by-interview#get-a-design-tool-running).

## How do I see the app that the agent built?

Build it and serve it, or start its dev server. For the tutorial apps: `npm run build`, then `python3 -m http.server 4173 --directory out`, and open `http://localhost:4173`. Or run `npm run dev` and open the address it prints. Stage 10 of [the habit tracker tutorial](/guides/tutorial-habit-tracker#stage-10-run-it-yourself) has the steps with screenshots.

## The first commit of a new TypeScript project failed. What now?

Read the `Cannot find package` line. A template made before the seeded `package.json` has no packages for the hook to lint with. Run `npm install` in the project, add the dev packages that the error names, or update the template with `copier update`. A current template installs them itself. See [stage 2 of the habit tracker tutorial](/guides/tutorial-habit-tracker#stage-2-install-the-packages-then-commit).

## The agent ignored the design tool I installed. Why?

It decides from the words of your prompt. When you say you have no drawings, it may think that no design tool is needed. Name the tool in the prompt, for example "use Open Design" or "use the claude-design tools". Both tutorials hit this.

## A check failed, or the agent stopped. What now?

A failed check is normal. The agent reads it and fixes it, and the report says what it fixed. If the same check fails twice, ask the agent why before it changes more. If the agent stops or loops, interrupt it (Esc in Claude Code), ask where it stopped, and run `git status`. Merges are undone with `git revert -m 1 <merge commit>`. See [When it goes wrong](/guides/tutorial-tip-splitter#when-it-goes-wrong).

## Can my agent search these docs?

Yes. The site serves an MCP server at `https://docs.komputa.io/mcp`. In Claude Code: `claude mcp add --transport http komputa-docs https://docs.komputa.io/mcp`. In Pi, add `"komputa-docs": { "url": "https://docs.komputa.io/mcp" }` under `mcpServers` in `~/.pi/agent/mcp.json`. The `practice-help` skill uses it to say which tier, playbook and skills fit a task. It only searches. The rules still come from the files that your agent loads and from the checks.

## Next steps

- [Quickstart](/start/quickstart): install the practice.
- [Guides](/guides): the tasks you do with it.
