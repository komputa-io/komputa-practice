---
title: Design by interview
description: How to design the screens of a new app by answering an agent's questions in Open Design or Claude Design, with no drawing made first.
sidebar:
  order: 12
---

Use this guide when you have an idea and no design. [The tutorial](/guides/tutorial-habit-tracker) shows the steps in one recorded run, with screenshots. You do not draw screens. An agent interviews you, a design tool turns your answers into screens, and you choose. The choice is then the design that the agent builds and checks.

This is the screens step of the [new app playbook](/guides/playbooks/new-app). The guide comes from the tools' own documentation and prompts and from the practice's rules. Nobody has timed a full run of it for this page.

## The two tools

| Tool | What it is | How the agent drives it |
|---|---|---|
| [Open Design](https://github.com/nexu-io/open-design) | An open-source design workspace. It runs a design agent against a **design system** (colours, type, spacing, components) and makes HTML pages. | The [`open-design`](/reference/playbook-skills#open-design) skill, from the command line. This is the tool that the playbook names. |
| Claude Design (claude.ai/design) | Anthropic's design product. Designs live in projects with a preview link, and you can leave comments on them. | The `design` skill of the `@nicknisi/pi-claude-design` Pi package, through its MCP server. It is not one of the practice's skills, and no playbook names it. |

Both work the same way for you: you answer questions, you see pages, you say what to change. Use the one that you have.

## Get a design tool running

**Claude Design** needs no install. You need a claude.ai account whose plan includes it. In Claude Code, sign in to it with `/design-login`. In Pi, install the `@nicknisi/pi-claude-design` package and follow its README. In the [second tutorial](/guides/tutorial-tip-splitter) I connected it by hand, so `/design-login` itself is not tested here.

**Open Design** runs on your own machine. These steps come from its own Quickstart (`QUICKSTART.md` in its repo). The practice's author runs it from a source checkout and has not repeated the install on a clean machine, so read its Quickstart first and trust it over this page.

1. Install Node 24 and enable Corepack, which selects the pnpm version that the repo pins: `corepack enable`.
2. Clone the repo, then install and start it:

   ```sh
   git clone https://github.com/nexu-io/open-design.git ~/Code/open-design
   cd ~/Code/open-design
   pnpm install
   pnpm tools-dev run web
   ```

   The command prints two web addresses on `127.0.0.1`: the app, then its daemon. The ports change each time, so read them from the output. Open the first one in a browser. With Docker instead, its Quickstart has a `docker compose` route that needs no Node.
3. Give it a model. Open Design runs its design agent through a coding agent that is already on your machine (it lists Claude Code, Codex and others, and finds them on your `PATH`), or through an API key that you enter in its Settings (BYOK, bring your own key). Without one of the two it cannot make a page. A run costs whatever that model costs.
4. For the agent to drive it from the command line, as in the [habit tracker tutorial](/guides/tutorial-habit-tracker), the [`open-design`](/reference/playbook-skills#open-design) skill needs the address of the daemon in `OD_DAEMON_URL`.

You can also use either tool alone, in its own web page, with no repo and no agent session. The practice adds the interview before it, saving the choice in the repo, and the check of the build against it.

## The order

1. **The idea interview.** Before any design, the agent runs [`forge-idea`](/reference/playbook-skills#forge-idea) and writes the [brief](/reference/terms#b) with [`app-brief`](/reference/playbook-skills#app-brief). The brief names three screens. A design tool made from a vague brief gives a vague design.
2. **The design interview.** The agent starts the design tool with the brief. The tool asks its own questions.
3. **Two or three directions.** The tool makes distinct options for each screen.
4. **You choose.** You pick one for each screen and say why.
5. **The choice goes in the repo.** The agent saves the chosen pages in the repo, for example under `docs/design/`, and writes the choice in the brief's screens section.
6. **Build and check.** The agent builds to the chosen pages. The Reviewer runs the app, takes a full-page screenshot and lists each difference from them. A difference waits for your yes. This is the [board](/reference/terms#b) of the ui-change playbook.

## How the design tool interviews you

Open Design's own prompt sets the rules, and they are a good guide to a good interview:

- **It asks only what changes the result.** When your brief already answers a question, it skips it. When nothing is unclear, it builds at once. Expect no form at all for a clear brief.
- **It asks once.** One form, with five questions at most, each with a recommended answer already filled in. You can accept the whole form, and change only what is wrong.
- **It does not ask about colours and type when a design system is active.** The design system has already settled them.
- **It uses real brand values.** When you give a brand guide or a reference site, it reads the real colours and fonts from them. It does not guess them from memory.
- **It plans before it builds, and it checks its own work.** It shows its plan and its progress while it works, and a critique step scores the result.

A tool that asks ten questions, or the same question again, is not following these rules. Say so, and tell it to build.

## How to answer

- **Say who it is for and the one task.** "Me, on my phone, to note a book in under ten seconds" gives more than "a reading list app".
- **Name a feel by example, not by adjective.** Give a site or an app that you like, and say what you like about it. "Simple" means nothing until you say what it leaves out.
- **Ask for two or three different directions.** Do not take the first design. Directions that differ in layout, not only in colour, show you what you actually want.
- **Choose with a reason.** "A, because the list is the first thing I see." The agent writes the reason in the brief, and the Reviewer checks it later.
- **Say what you will not accept.** "No sign-in screen" is a decision that the agent keeps.
- **Set a design system first when you have one.** Without one, the tool picks a direction for you. A design system also makes the second screen match the first.

## What to give the agent in your prompt

```text
New app: a small tool that tracks my reading list. Interview me first.
Make the screens in Open Design, show me two directions for each, and save
the one I choose under docs/design/. Do not merge or deploy until I say.
```

Replace "Open Design" with "Claude Design" if you use that tool.

## Check the result

Open the saved pages in a browser. Check that each screen of the brief has a chosen page, and that the brief says why you chose it. If a screen has no saved page, the Reviewer has nothing to compare the build with.

## What is not tested

- A full run from the first question to a merged app with Claude Design. The practice has no playbook step for it.
- How many rounds of changes a typical screen needs.
- Open Design's results depend on the model and the design system that you configure in it, and the cost of a run is the cost of that model.

## Next steps

- [Start your own project](/guides/start-your-own-project): the whole path from the idea.
- [The six roles](/explanation/roles): what the Designer hands on.
- [Skills by role](/reference/playbook-skills): `open-design`, `design-review` and the other design skills.
