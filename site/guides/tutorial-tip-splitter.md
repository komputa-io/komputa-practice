---
title: "Tutorial: build a tip splitter with Claude Code and Claude Design"
description: A second recorded run, from an empty folder to a merged app, in Claude Code with pstack on and the screens made in Claude Design, with the prompts to type and the real output.
sidebar:
  order: 14
---

This tutorial builds a small web app, start to end: a tip splitter made for a phone screen. You run it on your own computer and look at it at phone size. Nothing is deployed, so it is not on your phone when you finish. It is the same method as [the habit tracker tutorial](/guides/tutorial-habit-tracker), run in Claude Code, with the screens made in Claude Design and with pstack on. You type the prompts below. The output under each one is what the agent printed in a real run, shortened where it was long. Yours will differ in the wording, and the steps will be the same.

## About this recording

| | |
|---|---|
| Recorded | 26 November 2026 |
| Agent | Claude Code 2.1.332, with the practice installed as in [Set up Claude Code](/start/set-up-claude-code), and pstack 0.9.156 |
| Design tool | Claude Design, through its MCP server |
| Forge | GitHub |
| Template | The project template of this practice, with `pstack_plugin` set, so the app turns pstack on |
| Wall time | About 16 minutes from the first prompt to the merge. Your set-up and your reading time come on top |
| Spend | The lead session reports $4.35. Two owner and verifier sessions ran on a cheaper model and are not in that figure. They used about 37,000 output tokens and 4.2 million cached input tokens. At list prices that is about $3 more, my estimate. Read the lead figure as a floor |

I drove Claude Code one message at a time with `claude -p` and `claude -p -c` (print mode, and continue the last session) so that every turn could be recorded. In the Claude Code window you type the same messages and get the same replies. I ran it with permission checks off in a scratch repo. The gate hooks still ran. Nothing here was edited except for length.

## What you will make

<img src="/tutorial/tip-app-dense.png" alt="The finished app on a phone: a bill of 87.40 pounds, a custom 18 percent tip, 3 people, and an orange result card that reads 34.37 pounds each, 2 people pay 0.01 more." width="260">

One screen. You enter the bill, choose a tip and a number of people, and the result updates as you type. The shares always add up to the total: the leftover pence go one each to the first people. Nothing is stored and there is no server.

## What is different from the habit tracker

- **pstack is on.** The project's `CLAUDE.md` imports a mandate. A tier 2 pull request runs pstack's `poteto-mode` (the skill that plans, builds and checks it), which starts an owner (the agent that builds the pull request) and a verifier (a second agent that runs its checks on the real code and did not write it). In the habit tracker run, pstack was off.
- **Claude Design makes the screens.** The agent reaches it through an MCP server (a small program that gives the agent extra tools, here the Claude Design ones), and the boards live on claude.ai. Connect it in stage 1.
- **One pull request.** The app is small. The agent planned one PR, and I accepted it.

## Stage 1: make the project

1. Install pstack in Claude Code: `/plugin marketplace add michael-denyer/pstack-claude`, then `/plugin install pstack@pstack-claude`. Run `claude plugin list` to see its id. For a normal install it is `pstack@pstack-claude`. My machine installs plugins through another tool, so my id was longer.

2. Connect Claude Design. You need a claude.ai account whose plan includes it. In Claude Code run `/design-login`, approve in the browser and paste back the code it shows. Claude Design access through this server ends on 14 December 2026. In Pi, use the `@nicknisi/pi-claude-design` package instead ([Design by interview](/guides/design-by-interview#get-a-design-tool-running)). `/design-login` is not tested here: I wired the server in by hand. If it fails for you, the tutorial still works up to stage 5, and you can name Open Design there instead.

3. Make your environment file. Copy `instances/example.yml` from your clone of the practice. Its keys are `vault_command`, `forge` and `pstack_plugin`, and [Start your own project](/guides/start-your-own-project#steps) says what each one is. For this run:

   ```yaml
   vault_command: pass
   forge: github
   pstack_plugin: pstack@pstack-claude
   ```

   This page and that page differ on `pstack_plugin` on purpose. Leave it empty to build without pstack, as in the habit tracker. Set it to the id from step 1 to build with pstack, as here.

4. Run the template. Copier accepts one data file, so add the answers to the same file as the lines above, one `key: value` line each. Any question you leave out, Copier asks at the prompt:

   | Question | Answer |
   |---|---|
   | `project_name` | `tip-splitter` |
   | `description` | A small web app for splitting a restaurant bill with a tip |
   | `kind` | `app` |
   | `tenants_now`, `tenants_later` | `one` |
   | `users_now`, `users_later` | `one` |
   | `languages` | `typescript` |
   | `nextjs` | yes |

   ```yaml
   project_name: tip-splitter
   description: A small web app for splitting a restaurant bill with a tip
   kind: app
   tenants_now: one
   tenants_later: one
   users_now: one
   users_later: one
   languages: [typescript]
   nextjs: true
   ```

   [Template questions](/reference/template-questions) lists every key. Then run:

   ```sh
   mkdir -p ~/Code/tip-splitter && cd ~/Code/tip-splitter
   uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
     https://github.com/komputa-io/komputa-practice.git .
   ```

   With `pstack_plugin` set, Copier also wrote `.claude/pstack-mandate.md` and a `.claude/settings.json` that enables the plugin and prints the mandate at the start of each session.

## Stage 2: install the packages, then commit

The commit hook fails here for the same reason as in the habit tracker run: the template of this run had no `package.json` for a TypeScript project. A current template seeds one and runs `npm install`, so you can skip to the commit.

```text
Error [ERR_MODULE_NOT_FOUND]: Cannot find package 'typescript-eslint' imported from .../eslint.config.mjs
gate.sh: line 546: npx --no-install eslint --max-warnings 0 "${list[@]}" exited 2
```

Install the packages, then commit. To put the repo on GitHub, run `gh repo create tip-splitter --private --source . --push`. The habit tracker page has the other commands, [stage 2 of the habit tracker](/guides/tutorial-habit-tracker#stage-2-install-the-packages-then-commit).

## Stage 3: the idea interview (Shaper)

Start Claude Code in the folder (`claude`) and type:

```text
New app: a small web app for splitting a restaurant bill with a tip. Interview me first,
then plan it. Do not merge or deploy anything until I say.
```

```text
I have some questions before I plan. The repo is the bare template so far: Next.js 16,
React 19 and TypeScript, with no app code. Each question has my default in brackets.
Reply "defaults" to take all of them, or answer only the ones you want to change.

1. Inputs: is it just bill total, tip % and number of people? [yes]
2. Tip choice: preset buttons, a custom %, or both? [presets 10 / 15 / 20 % plus custom]
3. Is the tip worked out on the total before tax or after tax? [on the total entered]
4. Even split only, or can each person pay a different share? [even split only]
5. Rounding: show each share to the cent, or offer "round up"? [to the cent. Any leftover
   cents go to one person, so the shares always add up to the bill]
6. Currency: one fixed currency, or the browser's locale? [the browser's locale]
...
Why these questions: the split rules (5) and the tip base (3) are the money logic, so
those are the parts I will test.
```

This time the agent did not propose the wrong stack. It saw that the repo is set up for Next.js. Answer with what you want:

```text
1 to 11: defaults. 3 and 4 were fine. 12: I have no style in mind and no drawings. I want
to design the screens by answering questions. Do not plan yet: first I will ask for the brief.
```

The agent printed thirteen design questions (layout, look, details), each with a default.

## Stage 4: the brief (Shaper)

In Claude Code the skill is a slash command:

```text
/app-brief
```

```text
The brief is at docs/brief.md. It is uncommitted, on main, and has no plan yet.
...
Currency. Question 6 cannot be done as asked. The browser's language setting cannot tell
the app which currency to show. Default taken: numbers are formatted for the browser's
language, with no currency symbol. You could choose one fixed currency instead.

Leftover cents. With 50 people, that person can pay up to 0.49 more. You could choose to
spread the cents instead, one each.

Size: tier 2 in one PR. ... The done check is one real run: a bill of 87.40 with an
18 % tip for 3 people. Each pays 34.37, and one person pays 0.02 more.
```

The agent caught a request that cannot work and said what it did instead. Answer the open questions, and change what you want to change:

```text
Defaults for all 13, except 6: warm and friendly, and 7: orange. For currency, use a fixed £
(GBP). Spread the leftover cents, one each, not on one person. Update the brief.
```

The agent rewrote the done check to match: £87.40 at 18 % for 3 people is a total of £103.13, and the shares are £34.37, £34.38 and £34.38.

## Stage 5: the screens in Claude Design (Designer)

I first asked without naming a tool:

```text
Both guesses are fine. Now sketch the screens, two directions for each. Save them under
docs/design/ and show me. Do not choose for me.
```

The agent made two directions as a local HTML page and a screenshot. It did not use Claude Design. This is the same mistake as in the habit tracker run, where it skipped Open Design. The agent decides that no design tool is needed. Name the tool:

```text
I wanted these in Claude Design, not as local HTML. Use the claude-design MCP tools: make a
Claude Design project for tip-splitter from the brief, put the two directions as artboards
(A and B, the main screen and the states), and show me the preview links or renders. Save a
PNG of each artboard under docs/design/ and delete your local sketches.html and
sketches.png. Do not choose for me.
```

```text
The two directions are in a Claude Design project called tip-splitter. Open the board here:
https://claude.ai/design/p/<project id>?file=Tip+Splitter+Screens.dc.html

The board has one canvas with 10 artboards: A1–A5 (cards) and B1–B5 (sentence). ...
The PNGs are in docs/design/, one per artboard ...

Changes from the local sketches:
- Default taken: the orange is darker (#c2410c), so text on it has enough contrast.
- All buttons are now at least 44 px, the size a finger needs on a phone.
- B4 says "1 person." instead of "1 people."
```

The agent read its own earlier work with care. It fixed a contrast problem and a small-target problem that you had not asked about. Direction A uses one card for each input and a solid result card. Direction B reads as one sentence with tap chips. This is the main screen in direction A, as Claude Design drew it:

<img src="/tutorial/tip-design-a2.png" alt="Direction A in Claude Design: a Bill card, a Tip card with the Custom button chosen and 18 percent, a People card with minus and plus buttons, and an orange result card." width="260">

This 37-second recording shows the board in Claude Design: direction A, then direction B below it. I signed in once in a browser, then recorded the same profile on the hidden display, with a scripted mouse (the red dot). The yellow banner is real. On 26 November Claude Design said that it moves on 14 December and that you should move your projects to Claude to keep working on them. I closed no dialog that moves a project.

<video src="/tutorial/claude-design-board.mp4" controls muted playsinline width="720"></video>

## Stage 6: choose, and keep the choice (Designer)

```text
Direction A, the cards, because it looks like a form I already know. Record the choice and the
reason in the screens section of docs/brief.md, with the Claude Design link. Keep only the A
PNGs in docs/design/ and remove the B ones.
```

The agent wrote the choice, the reason and the board link into the brief, and removed the five B files. They were untracked, so git cannot bring them back. The B artboards stay on the Claude Design board.

So commit before you choose. Nothing in the run did, and it cost these files:

```sh
git add -A && git commit -m "docs: the two design directions"
```

## Stage 7: the plan (Architect)

```text
Write the short plan: the tier, one paragraph for each pull request with its acceptance
checks, the risks, and the owners. Then wait for my go.
```

```text
Tier 2. The app adds behaviour that a user sees. The money part is only arithmetic: there is
no payment and nothing is stored. So it is not tier 3.

PRs: one. Branch feat/1-tip-splitter-v1 ... Domain tests (vitest): one table test covers the
brief's example, the tip rounding half up, the shares always adding up exactly to the total
from 1 to 50 people, and a bad bill giving no result. ... Line budget: no more test lines than
source lines.

Risks
| A wrong share at the table (trust) | High | Integer pence only, and the domain table test |
| New dev dependency (vitest)        | Low  | At least 7 days old. The gate runs the Trivy scan |

Owners: pstack poteto-mode builds, one verifier agent runs the checks live, this session reads
the diff and runs the live check again.

Defaults taken: the bill field accepts only "." as the decimal mark. Dark mode has no board,
so I will make it from the A colours.
```

The risk table is what pstack's mandate asks for. A wrong share is the one high risk, so the plan puts its test there and nowhere else.

## Stage 8: PR 1 (Developer, Reviewer, DevOps)

```text
Go for PR 1, with both defaults as you took them. You may merge it when every check has passed
on its head commit and the verifier reports PASS. Do not deploy. Stop after PR 1 and give me
the report.
```

The agent opened issue #1, built on a branch, ran the owner and the verifier, waited for CI and merged. About nine minutes passed.

```text
PR 1 is merged and nothing is deployed. Every check on its head commit f3885ac passed, and
the verifier reported PASS. GitHub merged it as merge commit 364e760, and issue #1 is closed.
The branch is gone from GitHub and locally, and no worktree is left.

Checks:
- Gate: scripts/gate.sh --full said "gate: every check passed".
- Tests: npm test passed all 20 tests.
- Live run: I built and served out/ and drove it in a headless browser at phone size.
  £87.40, Custom 18 %, 3 people shows £34.37, "2 people pay £0.01 more", Tip £15.73 and
  Total £103.13. An empty bill and 12..5 show dashes. − is off at 1 person and + is off at 50.
- Line budget: the PR adds 255 source lines (the CSS included) and 56 test lines.

Small findings, none of which a user would hit:
- The custom tip field accepts odd forms such as 0x10 (read as 16 %).
- The orange focus ring on the bill field overlaps the £ sign.
...
I compared A1 and A2 to the boards by image. I checked A3–A5 only by how they behave, and I
did not run a contrast tool on dark mode.
```

The report names the commit that the checks ran on, the real run, the line counts and what it did not check. Read it as a reviewer does.

## Stage 9: run it yourself

I ran it too, so as not to trust the report. This is the real build at phone size, with the numbers from the done check:

<img src="/tutorial/tip-app-empty.png" alt="The built app on first load: a Bill card with a pound sign, tip presets, 2 people, and a result card with dashes." width="260">
<img src="/tutorial/tip-app-dense.png" alt="The built app with a bill of 87.40 pounds, an 18 percent custom tip and 3 people: 34.37 pounds each, 2 people pay 0.01 more, tip 15.73, total 103.13." width="260">

```sh
npm run build
python3 -m http.server 4173 --directory out
```

The page text read `Each person pays | £34.37 | 2 people pay £0.01 more | Tip £15.73 | Total £103.13`. That matches the done check and the board. Nothing is deployed.

## What went wrong, and what it teaches

- **The first commit failed.** The same fault as the habit tracker. The owner also had to add a `.prettierignore` for files that the template owns, and set the `package.json` version to match `VERSION`, before the gate passed on a clean checkout. The template should seed these.
- **The agent skipped the design tool again.** It drew local HTML until I named Claude Design. Name the tool in the prompt.
- **A delete you cannot undo.** The agent removed the rejected PNGs. Commit before you choose.
- **A request that cannot work.** I asked for the browser's currency. The agent said that a browser setting cannot give a currency, and took a default. That is the behaviour you want.

## When it goes wrong

- **A check fails.** The agent reads the failure and fixes it, and the report names what it fixed. The gate tells you which check failed and where. You do not need to fix it yourself. When the same check fails twice, ask the agent: "Why did this fail again? Explain before you change anything."
- **The agent stops or loops.** Press Esc in Claude Code to interrupt it. Then ask: "Where did you stop? What is done and what is left?" Run `git status` to see what changed on disk. Say "continue" only after the answer makes sense.
- **The agent merges something you did not want.** `git revert -m 1 <merge commit>` undoes it. [Evidence and safety](/explanation/evidence-and-safety) says more.

## What is not tested

- Claude Code's interactive window. This run used print mode.
- `/design-login`. I wired the Claude Design server into the project by hand with a token helper. A normal install signs in with `/design-login`. Claude Design access through this server ends on 14 December 2026, as the agent reported.
- Editing in Claude Design's web page. The recording only browses the board. I did not ask Claude Design for changes in its own chat.
- A bigger app. This one has one pull request and about 250 lines of source. Stacked pull requests did not run.
- The cost of the whole run. The spend line above is an estimate and a floor.

## Next steps

- [The habit tracker tutorial](/guides/tutorial-habit-tracker): the same method in Pi with Open Design, and two pull requests.
- [Design by interview](/guides/design-by-interview): how to answer the design interview well.
- [Evidence and safety](/explanation/evidence-and-safety): what the practice has measured.
