---
title: "Tutorial: build a habit tracker"
description: A complete recorded run, from an empty folder to a merged app, through every role, with the prompts to type, real output, and optional design screenshots.
sidebar:
  order: 13
---

This tutorial builds one small app, start to end: a habit tracker that you open on your phone to tick off the day's habits. You type the prompts below. The output under each one is what the agent printed in a real run, shortened where it was long. Yours will differ in wording, and the steps work the same in **Antigravity**, **Pi**, or **Claude Code**.

## About this recording

| | |
|---|---|
| Recorded | 26 November 2026 |
| Agent | Pi 1.6.1, model `claude-sonnet-5-5`, with the practice installed as in [Set up your agent](/start/set-up) (`pstack` is optional and is left disabled in Stage 1; the same prompts run in Antigravity, Pi, or Claude Code) |
| Design step (optional) | An optional visual sketch pass run headlessly on a hidden display; you can use any design tool you like (such as Stitch, Figma, or plain HTML prototypes) or skip directly from the brief to planning |
| Forge | GitHub |
| Template | The project template of this practice |
| Wall time | About 21 minutes from the first prompt to the second merge. Your set-up and reading time come on top |
| Spend | The lead session's log records about $0.89. Owner, verifier, and optional design runs execute in their own sessions and are not in that figure, so read it as a floor |

I drove Pi one message at a time with `pi -p` and `pi -p -c` (print mode, continuing the last session) so every turn could be recorded verbatim. In Antigravity, Pi, or Claude Code you type the same prompts interactively and follow the same review checkpoints. Nothing in the recorded output was edited except for length.

You need the prerequisites from [Start your own project](/guides/start-your-own-project). No external design tool or third-party skill pack is required to complete the app.

## What you will make

<img src="/tutorial/app-two-ticked.png" alt="The finished app on a phone: Thursday 26 Nov, 2 of 3 done, three habits with checkboxes and streak counts, and an add field." width="260">

One screen. You add habits, tick them, and see a streak for each. The data stays in your browser. A new day starts at local midnight. There are no accounts and no server.

## The roles in this run

| Role | What it does here | Stage |
|---|---|---|
| Shaper | Asks you questions and writes the brief | 3 and 4 |
| Designer | Makes the screens from your answers | 5 and 6 |
| Architect | Chooses the stack and the shape of the code | 7 |
| Developer | Builds each pull request | 8 and 9 |
| Reviewer | A different agent that runs the checks | 8 and 9 |
| DevOps | CI and the gate. This run does not deploy | 8 |

You do not start any role by hand. The agent moves between them.

## Stage 1: make the project

1. Make your environment file, as in [Start your own project](/guides/start-your-own-project). Set `vault_command` to `pass` and `forge` to `github`, and leave `pstack_plugin` empty (`pstack` is optional and not needed here).

2. Make the folder and run the template. Copier asks the questions. These are the answers for this app:

   | Question | Answer |
   |---|---|
   | `project_name` | `habit-tracker` |
   | `description` | A small web app for ticking off daily habits |
   | `kind` | `app` |
   | `tenants_now`, `tenants_later` | `one` |
   | `users_now`, `users_later` | `one` |
   | `languages` | `typescript` |
   | Next.js | yes |

   ```sh
   mkdir -p ~/Code/habit-tracker && cd ~/Code/habit-tracker
   uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
     https://github.com/komputa-io/komputa-practice.git .
   ```

   Copier made `.githooks/`, `.github/`, `scripts/`, `AGENTS.md`, `CLAUDE.md` (importing `@AGENTS.md`), `CONTEXT.md`, `eslint.config.mjs`, `next.config.ts`, `tsconfig.json`, `docs/` and the rest, and started the git repo.

## Stage 2: install the packages, then commit

The template now seeds a `package.json` for a new TypeScript project and runs `npm install`, so with a current template you can skip to the commit. This run used an older template, which had no `package.json`, and the commit hook runs the linter on the staged files. If you commit with an older template, the hook fails with this:

```text
Error [ERR_MODULE_NOT_FOUND]: Cannot find package 'typescript-eslint' imported from .../eslint.config.mjs
gate.sh: line 546: npx --no-install eslint --max-warnings 0 "${list[@]}" exited 2
```

Install the packages first:

```sh
npm init -y
npm pkg set name=habit-tracker private=true type=module
npm install next react react-dom
npm install -D typescript eslint typescript-eslint \
  @eslint-community/eslint-plugin-eslint-comments eslint-config-next \
  prettier vitest @types/react @types/node
```

Then make the first commit and put the repo on GitHub:

```sh
git add -A
git commit -m "chore: start from the template"
gh repo create habit-tracker --private --source . --push
```

The commit passes, and so the gate works.

## Stage 3: the idea interview (Shaper)

Open the folder in Antigravity (or start `pi` or `claude` in the folder) and type:

```text
New app: a small web app for ticking off my daily habits. Interview me first,
then plan it. Do not merge or deploy anything until I say.
```

The prompt nudge matches `new-app` and points at the [new app playbook](/guides/playbooks/new-app). (You can also run `/grill-me` here in Antigravity, Claude Code, or Pi to pressure-test the idea interactively.) The agent asks its questions with a default for each:

```text
Before I plan, I need a few answers. I'll take the simple default if you don't have a view.

1. First version: what does one visit look like? My default is a list of habits with a checkbox for today. You tick one and it stays ticked after a reload.
2. Habits: can you add, rename and delete them in v1? My default is add and delete only.
3. History: do you want a streak count, or a 7-day grid, or only today? My default is only today plus a streak number per habit.
4. Day boundary: does a new day start at local midnight? My default is yes, in the browser's time zone.
5. Storage: is one device enough, with data in the browser's localStorage? ...
6. Stack: the repo is set up for TypeScript. My default is Vite, React and vitest, with one Playwright journey.
7. Hosting: where does it run? My default is a static site. I won't deploy anything until you say.
8. Look: do you have a style in mind, or should I skip the design skills and keep it plain and mobile-friendly?

Reply with numbers, or "defaults" for all of them.
```

Answer in your own words. Correct what is wrong. The agent proposed Vite, and the repo is set up for Next.js:

```text
1 to 5 and 7: defaults. 6: use Next.js, the repo is set up for it, not Vite. 8: I have
no style in mind and no drawings. I want to design the screens by answering
questions. Do not plan yet: first I will ask for the brief.
```

## Stage 4: the brief (Shaper)

Ask the agent to interview you on the key screens and write `docs/brief.md` (`/grill-me` works cleanly for this step across Antigravity, Claude Code, and Pi; no extra skill is required):

```text
Interview me on the three screens (main list, edge states, and edit mode),
one screen at a time with a recommendation for each, then write docs/brief.md.
```

The agent skips what is already settled and asks about each screen in turn. Your answers define the brief:

| Screen | The agent asked | You answered |
|---|---|---|
| Main (the dense one) | A plain list, a 7-day strip, or one habit at a time? | `A, with the date at the top and a count like 3 of 5 done.` |
| States (the state-heavy one) | Which of: empty, all done, streak broken, storage unavailable? | `All four, with your recommendations. For all done, make it feel a little warm: one friendly line, still no confetti.` |
| Edit (the simple one) | Delete next to each habit, a separate screen, or an Edit toggle? | `C. I do not want delete buttons next to the habits I tick all day.` |

The agent then writes `docs/brief.md`:

```text
I wrote the brief to docs/brief.md. I didn't plan, merge or deploy anything.

I took four defaults and tagged each [ASSUMPTION]:
- Streak with today unticked: the streak counts back from yesterday, so it doesn't drop to 0 each morning.
- Delete confirm: delete asks for one confirm tap. ...
- Duplicate names: allowed. Names are trimmed to 60 characters.
- PRs: two.

Hosting is TBC. The tier is 2.
```

Open `docs/brief.md`. Its done check is the sentence that the Reviewer will test later:

```text
1. Open the app in a browser. Add three habits.
2. Tick two. The count reads "2 of 3 done" and each ticked row shows a streak of 1.
3. Reload the page. The two ticks and the count are still there.
4. Tick the third. The count reads "3 of 3 done" and the friendly line shows.
5. Tap Edit, delete one habit, and confirm. It is gone after a reload.
```

Change anything now. A change here costs a sentence. A change after the build costs a pull request.

## Stage 5: optional visual sketches (Designer)

This stage is optional — if you do not need visual mock-ups before coding, jump straight to [Stage 7: the plan](#stage-7-the-plan-architect). In this recording, the operator asked for two visual directions per screen saved as HTML and screenshots under `docs/design/` (using an optional local design tool run headlessly on a hidden display; you can substitute Stitch, Figma, plain HTML prototypes, or any design tool you prefer):

```text
The brief is good. Sketch the three screens in two visual directions each,
run headlessly on a hidden display so nothing opens on my screen, show me
the pages, and save them under docs/design/. Do not choose for me.
```

The agent rendered six pages headlessly — each saved as HTML plus desktop (1280 px) and mobile (390 px) screenshots:

```text
I made six pages in Open Design and saved them in docs/design/. ...
- A, "Calm paper": warm off-white, a serif date, one brown accent, soft rounded cards.
- B, "Bold ink": dark, heavy sans type, one lime accent, larger tap targets, and an
  uppercase "3 OF 5 DONE".

I ran Open Design on a hidden Xvfb display with no browser opened on your screen.
The run bound no design system, because you have no style yet. ...
```

The main screen in the two directions:

<img src="/tutorial/design-main-a.png" alt="Direction A, Calm paper: a warm off-white page, the date in a serif font, five habit rows with brown checkboxes and streak counts, and an add field." width="260">
<img src="/tutorial/design-main-b.png" alt="Direction B, Bold ink: a dark page, heavy sans type, lime checkboxes, and the same five rows." width="260">

Open Design also has a web page. This 28-second recording shows it: the six pages, then direction A and direction B opened one after the other. The agent recorded it on the hidden display, so the mouse moves by script and not by hand. The red dot is the pointer.

<video src="/tutorial/open-design-artboards.mp4" controls muted playsinline width="720"></video>

The same run made the states and the edit screen:

<img src="/tutorial/design-states-a.png" alt="Direction A states: the empty state with a short message and an add field, and the all done state with 5 of 5 done." width="260">
<img src="/tutorial/design-edit-a.png" alt="Direction A edit mode: the Edit button reads Done and each row has a Delete button." width="260">

The two directions differ in layout and in feel, not only in colour. Open the HTML files in a browser too: they are real pages.

## Stage 6: choose, and keep the choice (Designer)

Pick one direction for each screen and say why. Say what you do not want:

```text
Direction A for all three screens, because I use it in the morning and I want it calm.
Use a text Delete label, not the round minus. Record the choice and the reason in the
screens section of docs/brief.md. Keep only the chosen pages in docs/design/ and remove
direction B.
```

The agent changes the pages, retakes the screenshots and writes the reason into the brief. It removed the nine direction B files. They were untracked, so git cannot bring them back. Next time, commit all directions first, or tell the agent to move the rejected ones to `docs/design/rejected/`.

The chosen pages in `docs/design/` become the visual reference that the Reviewer compares against the built app.

## Stage 7: the plan (Architect)

You can run your client's native `/plan` here, or ask for the plan explicitly:

```text
Write the short plan: the tier, one paragraph for each pull request with its
acceptance checks, the risks, and the owners. Then wait for my go.
```

The agent prints the plan. This is the part you read with care:

```text
Tier 2. The app adds behaviour a user sees. Nothing in it needs tier 3: no money,
no private data, no input from strangers, and no service other people depend on.

Size: 2 PRs, 2 owners (one per PR), 2 verifier agents (one per PR). I expect about
2 hours of wall time. Smallest version that meets the goal: PR 1 alone.

Stack: Next.js, React 19, TypeScript, vitest, and one Playwright journey. ...

PR 1: habits, ticks, streak and storage (main screen)
  ... The domain rules live in a pure module: a habit, a tick keyed by local date,
  the streak, and the add rule. A thin storage module wraps localStorage. ...
  Acceptance checks:
  1. Unit tests on the streak rule: 0 days, today only, a run ending yesterday, and
     a gap that resets to 0. One table test for the day boundary at local midnight.
  2. A test of add on the real storage seam: trim, refuse empty, allow duplicate. ...
  3. A live run (done by the verifier): next dev, add three habits, tick two. ...
  4. scripts/gate.sh --full passes.
  5. Test lines do not exceed source lines. The report gives both counts.

PR 2: edit mode, delete and the states (screens 2 and 3) ...

Risks: wrong streak or day boundary (trust), a tick that does not stick (trust),
delete removes the wrong habit (data), the browser clears localStorage (accepted) ...

Defaults taken: PR 1 has no Edit behaviour, only a placeholder button. Playwright
arrives in PR 2, not PR 1.

Waiting for your go.
```

Check three things: the tier fits the risk, each pull request has checks that a run can show, and the risks are the ones you care about. Your say is the "go" in the next stage. A `Default taken:` line is a choice you may change.

## Stage 8: PR 1 (Developer, Reviewer, DevOps)

```text
Go for PR 1. Put docs/brief.md and the chosen pages in docs/design/ in it. You may
merge it when every check has passed on its head commit and the verifier reports
PASS. Do not deploy. Stop after PR 1 and give me the report.
```

The agent opens an issue, makes a branch and a worktree, and starts an owner. The owner builds the code and the tests, and runs `scripts/gate.sh --full`. CI runs the gate on GitHub. A second agent, the verifier, runs the app on a hidden display and tests the done check. It tells the agent, and the agent reports to you. About six minutes passed here.

```text
PR 1 is merged, and I stopped there. I deployed nothing.

Merge: PR #2 is merged into main as merge commit 61724d0. It was tied to head commit
4f04efb. Issue #1 is closed. The local and remote branches and the worktree are gone.

Checks:
- Gate: scripts/gate.sh --full passed. All three CI checks passed on the head commit.
- Verifier: an independent agent reported PASS. On a hidden display it added three
  habits and ticked two. The page read "2 of 3 done" with 🔥 1 on the ticked rows, and a
  reload kept both ticks. It also checked these cases: unticking works, an empty name is
  refused, bad stored data does not crash the page, ...
- Size: 261 source lines and 89 test lines. 11 tests.

Minor findings for the next PR (none would stop a user):
- Midnight: a tab left open past midnight keeps showing the old day until you reload.
- Add with no storage: adding a habit fails silently when storage is unavailable.
- Date wrapping: a long date such as "Thursday 26 November" wraps to two lines at 390 px.
- ...
```

Read the report the way a reviewer does: the checks name the commit they ran on, the verifier ran the real app, and the minor findings are listed and not hidden. The rules say that the agent merges only then. [The life of a program](/explanation/life-of-a-program) shows the whole flow.

## Stage 9: PR 2 (Developer, Reviewer)

```text
Go for PR 2. Fix the date wrapping and the midnight refresh in it too. Same rules:
merge when every check has passed on its head commit and the verifier reports PASS,
do not deploy, and stop with the report.
```

This pull request adds edit mode, delete with a confirm tap, the four states, and one Playwright journey that follows the done check. The report has the same shape:

```text
PR 2 is merged, and I stopped there. I deployed nothing.
...
- Verifier: PASS. It ran every case live on a hidden display: the full done check,
  cancel keeps a habit, the banner shows when storage throws, the date stays on one line
  at 390 px, and with a faked clock the date and the done state change at midnight.
- Size: 249 source lines against 92 test lines. 17 unit tests.

Things you should know:
- Journey not in CI: npm run e2e runs locally only. CI has no system chromium, and the
  gate files belong to the template. ...
```

## Stage 10: run it yourself

Build the static site and serve it:

```sh
npm run build
python3 -m http.server 4173 --directory out
```

Open `http://localhost:4173` on your phone or in a browser at 390 px wide. Run the brief's done check by hand. These are the screens from the real build:

<img src="/tutorial/app-empty.png" alt="The built app with no habits: the date, the message that there are no habits yet, and the add field." width="260">
<img src="/tutorial/app-all-done.png" alt="The built app with three habits ticked: 3 of 3 done, a friendly line, All done for today. Nice work." width="260">
<img src="/tutorial/app-edit-mode.png" alt="The built app in edit mode: each habit row has a Delete button." width="260">

Compare each one with the chosen design above. The build follows the design in layout, type and colour.

Nothing is deployed. Hosting was left open in the brief. To go live, say where, and the agent runs the repo's own deploy path. Until then the app exists on your machine and in the repo.

## What went wrong, and what it teaches

- **The first commit failed.** Older template versions lacked a starter `package.json`, so ESLint failed until packages were installed. Current templates seed `package.json` automatically.
- **The agent proposed the wrong stack.** It proposed Vite for a repo already configured for Next.js. Read the numbered interview options and correct mismatches early.
- **The agent skipped visual sketches until asked explicitly.** If you want mock-ups before coding, name your preferred design workflow in the prompt.
- **Uncommitted rejected directions were deleted.** Commit generated design options first (or move rejected options to `docs/design/rejected/`) before pruning.
- **A process was stopped that the agent did not start.** The owner of PR 2 stopped an unrelated hidden display with a plain process kill. `gates/block-name-kill.sh` refuses kills by process name and verifies PID ownership in Pi sessions; give each agent its own display number in the brief.

## What is not tested in this recording

- Interactive runs in Antigravity or Claude Code (this specific recording ran Pi in print mode, though the same working rules, guards, and playbooks run across all three harnesses).
- A larger multi-milestone codebase (this example has two pull requests and about 250 lines of source).
- Full aggregate token cost across all sub-sessions (the lead spend above is a floor).

## Next steps

- [Start your own project](/guides/start-your-own-project): scaffold a new project and start the `new-app` playbook.
- [Build a change](/guides/build-a-change): your next pull request in this repo.
- [Evidence and safety](/explanation/evidence-and-safety): what the practice has measured.
