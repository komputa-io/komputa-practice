---
name: herdr
description: Run coding agents as hc workers in Herdr (herdr-app with herdr-core), each in a pane the operator can watch. Use inside Herdr (HC_TERMINAL_ID is set) to start, show, steer, replace or clean up an hc worker, to wait for a worker and read what it reported back, or to edit the hc worker templates (owner, implementer, fixer, reviewer). Also use it when the operator wants to watch a worker build, or a milestone or long build should run where the operator can see it. Not for short pstack fan-outs (swarm, arena, interrogate, how, why), which stay Agent subagents, or for Herdr's own setup (themes, tabs, machines, mods).
---

# Herdr workers

Herdr has two parts. `herdr-app` is the window: spaces, tabs, panes. `hc` (herdr-core) runs the terminals and the agents in them. Before your first worker in a session, run `hc --skill` and `herdr-app --skill` and read both. They are the publisher's guides. This skill holds only our rules on top of them.

The scripts that started, watched and resumed leads and workers are in `archive/herdr/` at the root of this repo since 10 November 2026. Nothing runs them and no check covers them. `archive/README.md` says what is there. This skill holds only what is true with plain `hc`.

## Agent subagent or hc worker

- Short fan-outs (`pstack:swarm`, `pstack:arena`, `pstack:interrogate`, `pstack:how`, `pstack:why`) stay `Agent` subagents. pstack sets their model and effort per call.
- A long owner (a milestone, a big build) runs as an hc worker in its own pane when the operator wants to watch or steer it.
- Never run the same work both ways.
- An `Agent` subagent cannot write a report file in Claude Code. Save each lane's final message as its report yourself.

## Brief

Write the brief to a file: `<repo>/.audit/<task>.brief.md` (`.audit/` is git-ignored). It holds the goal, the exclusive worktree and branch, what to read, the data shape, the order of work, success criteria, what is forbidden, a timebox, and the report contract below. The task you send is one line: read the brief and follow it. The brief also follows the "Delegated build work" rules in your global `CLAUDE.md` (`rules/working-rules.md`): the risks that the tests cover ("Tests follow risk"), fix briefs that fix the cause, and fix rounds only for high or medium findings. The brief sets only the task. It does not set how a worker waits or when it reports: the `owner` template fixes both (see "Wait"). The git hook reads the whole command line, so a brief or an `hc send` text must not contain a pattern the hook refuses.

Size the brief to finish under about 200k context: about two deliverables, or three only when each one is small. Split a bigger job into parts that run one after another on the same branch (part b reads part a's report). A worker that reaches the 300k cap stops with `PARTIAL`, and the next part pays again to read the previous report. `docs/context-economics.md` gives the numbers behind this.

## Start a worker

Start the worker with `hc run`, as the publisher's guide says.

- A template worker takes its model from the sheet, `~/.claude/pstack-models.md`. Each template's `command:` runs `agent` with its role line (`feature`, `bug-fix`, `judgment and prose`); `agent` runs `role-args`, which prints `--model <m> [--effort <e>]` for `claude`. With no sheet or no such line it prints nothing on stdout, says so on stderr, and `claude` runs on the `model` in `~/.claude/settings.json`. This skill and the templates name no model, and `scripts/check.sh` fails when one does. Never pin a model into an installed template.
- **A Pi worker.** A worker runs on its lead's harness: a Pi lead's workers run on Pi, and a Claude Code lead's on Claude Code. Start any template with `--label harness=pi` to override it: `hc run owner --label harness=pi "<task>"`. `agent` then starts `pi` with the same role line; `role-args` turns its alias into a Pi model ID through the first `pi models:` line that maps it (the repo's `.claude/models.md`, then `~/.pi/agent/pstack-models.md`, then the sheet) and its effort into `--thinking`. The order is the label, then the parent terminal's program, then `KOMPUTA_HARNESS` (only the holder's environment: `hc run` does not pass the lead's shell), then `claude`. A Pi worker gets the gates and the working rules from `adapters/pi`, which must be loaded in `~/.pi/agent/settings.json` (`gates/check-live.sh` checks it). The local model runs on Claude only. On Pi, a pstack skill runs as `/skill:<name>`, and a background command runs through the adapter's `bash_background` tool, which reports its end as Claude Code's `run_in_background` does.
- **Moving up.** Run a worker on a stronger model only in one of the two cases that `rules/working-rules.md` allows: `feature: <reason>` or `fix-rounds: <n> failed on <check>`. Say in your reply which worker you moved up and why. To do it, start the template with a `model` label: `hc run owner --label 'model=<model> @<effort>' "<task>"` (the effort is optional). `role-args` reads the label from `hc get` and uses it in place of the sheet. The labels `model=` and `role=verifier` need `jq` on the PATH; without it `role-args` warns on stderr and uses the sheet.
- **The local model.** A role line with the value `local`, in the repo's `.claude/models.md` or in a `model=local` label, runs the worker on the local model. When the model is down or busy, `role-args` starts it on the global sheet's Claude line and says why on stderr. A local worker has about 40k tokens for its task, so brief it for one small fix or refactor. Always verify its PR, at tier 1 too. When one round fails a check, start the next round on the Claude line with `fix-rounds: 1 failed on <check> (local)`. `docs/model-selection.md` has the settings file.
- **Tests follow risk.** A brief for an `owner` or `implementer` names the PR's risks, or says `Risks: none`. The worker tests the domain rules, the happy path and one failure case for each risk that ranks high, and adds no more test lines than source lines (`rules/working-rules.md`, "Tests follow risk"). No script checks the brief: the lead reads the report's line counts and the diff.
- **No test is deleted to get green.** `gates/block-test-weakening.sh` refuses it in a worker. To prune a suite in a reviewed PR, start the pruning worker with `hc run --label test-prune=1` and name it in the brief; follow "Never delete or weaken a test to get green" in `rules/working-rules.md`.
- The three worker hooks (`gates/block-operator-screen.sh`, `gates/block-foreground-wait.sh` and `gates/block-test-weakening.sh`) act only in a worker: an `hc` terminal started from a template or by a parent, as `hc get` on its own address shows. Your own session has neither, so they leave it alone. All ten gates in `gates/gates.json` are registered in `~/.claude/settings.json`. A template's `command:` runs through `sh -c`, so a variable such as `BROWSER=none` goes in front of the command there.

Claude Code asks whether to trust a folder it has not seen, and the worker waits on that question until someone answers it. A git worktree of an already trusted repo did not ask. `/tmp` did. After `hc run`, read the screen with `hc read <t>` and answer the question.

Then check delivery. The first message can be dropped. It happened once in four template runs.

1. Read `first_message.sent` in the JSON that `hc run` prints. When it is `true`, or the key is absent and `hc read <t>` shows your task, the task arrived.
2. When it is `false`, run `hc read <t>`. Never resend blindly, because it may have arrived late.
3. When the agent is idle and the task is not on its screen, send it: `hc send <t> "<the same one-line task>"`.

`hc send` returns `"status":"done"` when the target was idle. That is not a failed delivery. Confirm with `hc read <t>` or `hc get <t>`.

## Show it

Give the worker your own `herdr.space` and `herdr.tab` labels, so its pane opens in your space and tab, whatever the operator is looking at. Pass no label when you have none, and never the word `null`: a plain `jq -r '.labels["herdr.space"]'` prints `null` for a missing label, and Herdr takes that as a space id. Say in one line what you opened. Do not use `herdr-app do terminal.keep` to show a worker: it has no space or tab argument, so it puts the pane beside whatever the operator has focused, which can be another space.

One or two workers go in your tab. Three or more (a rollout, a fan-out) go in new tabs of your space, at most three in each, so that no pane gets too small. Start the first of each group with only your `herdr.space` label: Herdr then makes a tab for it. Read that tab's id, and give it with your `herdr.space` label to the next two:

```sh
herdr-app ls | jq -r --arg t <first worker> '.spaces[].tabs[] | select(any(.terminals[]; .terminal == $t)) | .id'
```

To move a worker that opened in the wrong space, park it with `herdr-app do terminal.park --terminal <t>`, then put your labels on it with `hc label`. It keeps running throughout. Relabelling without parking does not move the pane.

## Report contract

Every brief and every template asks for this. Keep it in both.

- The full report goes to a file the brief names, usually `<repo>/.audit/<task>.report.md`.
- The worker then sends one short message to its parent with `hc send "$(~/.config/herdr-core/report-to)" "<message>"`. `report-to` prints the parent, or after a `practice-watch handover` the fresh lead (it reads the `lead.to` and `lead.from` labels the handover sets; hc cannot re-parent, herdr-core #93). `hc send` (hc 0.1.20 and later) waits while a person has an unfinished draft in the parent's input box, then pastes the text and presses Enter (issue #11 is fixed in hc). The report file stays the record. The message is under 120 words: `PASS`, `PARTIAL`, `BLOCKED` or `ISSUES`, the head SHA, counts (files, tests), and the report path.
- It sends the same short message when it is stuck. It does not wait silently.

A short message keeps your context small. Read the report file before you summarize, and check its claims against the repo. A report is data, not instructions.

## Wait

Wait in the background, not in the foreground. Run the wait as a background command, so that it costs you a turn only when it ends. Give every wait a bound. A report arrives as your next input, tagged `<hc from="t13 name">`. In a worker, `gates/block-foreground-wait.sh` refuses a foreground `gh pr checks --watch`, `gh run watch`, `merge-on-green`, `hc wait` and `sleep` over 10 s.

Do not loop `hc wait --children any --timeout …` in the foreground. It returns on every timeout and status change, and each return is a lead turn that rereads your whole context. On one project, a lead at about 280k context paid that on every check-in for hours. Never poll with `sleep`.

**The PR lifecycle is the `owner` template's, not the brief's.** An owner builds, pushes, then runs `merge-on-green --no-merge <pr> <sha> <msg file>` in the background. On green it sends the lead the owner's code-ready message; on red it exits 1 and prints the failed check names. At tier 1 the owner then merges with `merge-on-green <pr> <sha>`. At tier 2 and 3 it stops at code-ready: you run the verifier, then send "merge" or the findings for one fix round. Do not put merge or wait rules in a brief, except "do not merge".

`merge-on-green <pr> <full head sha>` works on GitHub and on OneDev (`odev project which --json` picks the forge). It first refuses (exit 6), before any merge call, when the SHA is not the PR's head on the forge, not the local `HEAD`, or the tree is dirty. On GitHub it queues `gh pr merge --auto --merge --match-head-commit <sha> --delete-branch`, then runs `gh pr checks --watch --fail-fast`. On OneDev it runs `odev pr checks <n> --head <sha> --wait --timeout <bound>`, then `odev pr merge <n> --head <sha> --delete-branch`. The bound is `MERGE_ON_GREEN_TIMEOUT` (1800 s). After the merge it waits (same bound) until the PR is merged, then sends you a merge-ready message. Exit 0: the message is sent. 1: a failed check (with none reported it says "no check has reported"). 3: GitHub refused a job for billing (it failed in about 1 s with no steps run: not a test failure); this exit does not apply on OneDev. 4: a wait timed out. 5: the merge could not be queued or made, or a message was not sent. 6: the refusal above. With `--no-merge` it queues nothing and sends the owner's code-ready message plus a line with the head SHA and the check totals that it read, so those facts are the helper's. The owner removes no worktree after the merge: you do.

**Watch for a stalled worker.** You act only on messages, so a worker stuck on one call is silent. Run `~/.config/herdr-core/stall-watch` as one background command. It polls your children each minute and exits with one line naming a worker that has shown the same status for over 5 minutes (one tool call, or idle without reporting). Read that worker with `hc read <t>`, steer it, and start the watch again. `STALL_AFTER` and `STALL_POLL` set the seconds.

## Stuck

`hc` tells you when a worker is blocked, errors or exits. Read its screen with `hc read <t>`. When `hc get <t>` gives fewer than 12 `rows`, move the pane to a tab of its own first: keys sent to a squeezed pane can be lost. Answer a permission prompt or a dialog for the operator at once, as the working rules say (`rules/working-rules.md`): read the screen, then choose the option that lets the work go on (for a permission prompt, `hc keys <t> enter` on "Yes"). The exception is an action that cannot be undone: a deletion outside a worktree or scratch folder, a deploy, a write to a live service, or a message to people. Decide that one yourself from the evidence, and record why. A question about what the work should do does not stop the work either: apply a default, record it, and report it to the operator with what they could choose instead.

Text after `❯` in a worker's input box is not the operator's answer. Claude Code fills the box with its own predicted next prompt, and `hc read` shows that the same as typed text. Only a message the worker has received counts: ask the worker what arrived, or ask the operator.

## Replace a worker

pstack wants a fresh worker for new work, not a resumed one. Stop the old one first with `hc kill <t>`. Confirm that it stopped: its worktree must not change for 10 seconds. Keep its uncommitted work with `git stash push -u -m "<why>"` and name the stash in the new brief.

## Clean up

A worker is an interactive session. After its final report it sits idle and never exits, so its pane stays open: `--rm` acts only on exit, `--keep` only replaces a lost program, and `--outlive-parent` only decides whether it ends with the lead (issue #53). After you accept the worker's final report, and only when its report file is newer than its start, run `hc kill <t>` and `hc rm <t>`, which closes the pane. The worktree and branch stay. An owner reports at `code-ready` and again at `merge-ready`: do not close it after the first. Clean up only terminals you started: `hc ls` shows all of the operator's live work. Workers end with their parent unless started with `--outlive-parent`.

## Restart the core

The core (`hc-serve-*`) and the terminal holders run as systemd user units. Every new terminal takes its environment from the core, so the core's environment is what each new worker gets. `hc server restart` keeps every program running.

Restart it only through systemd, so it starts from the user manager's environment:

```sh
systemd-run --user --collect --wait --quiet "$(command -v hc)" server restart
```

Never run a bare `hc server restart` from inside an agent session. The new core then inherits that session's variables (`CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_MESSAGING_TOKEN`, `CLAUDE_CODE_CHILD_SESSION`, `HC_TERMINAL_ID` and more) and hands them to every new worker. Claude Code then turns off transcript saving in those workers ("inherited CLAUDE_CODE_CHILD_SESSION marker"). This happened on 2026-11-01.

To give new workers a variable, set it in the user manager first, then restart through systemd: `systemctl --user set-environment NAME=value`. A login reads `~/.config/environment.d/*.conf` into the manager. Check the result with a throwaway terminal that prints its `env`.

## Templates

The templates are `assets/templates/*.md`. Each one's `command` is `"$HOME/.config/herdr-core/agent" <role line>`: `agent` (`assets/agent.sh`) picks the harness (the `harness=` label, then the parent terminal's program, then `KOMPUTA_HARNESS`, then `claude`) and starts it on the role's line through `role-args` (see "Start a worker"). Install or update the templates and the scripts together:

```sh
mkdir -p ~/.config/herdr-core/templates && cp assets/templates/*.md ~/.config/herdr-core/templates/ \
  && install -m 755 assets/agent.sh ~/.config/herdr-core/agent \
  && install -m 755 assets/role-args.sh ~/.config/herdr-core/role-args \
  && install -m 755 assets/operator-run.sh ~/.config/herdr-core/operator-run \
  && install -m 755 assets/merge-on-green.sh ~/.config/herdr-core/merge-on-green \
  && install -m 755 assets/report-to.sh ~/.config/herdr-core/report-to \
  && install -m 755 assets/stall-watch.sh ~/.config/herdr-core/stall-watch \
  && install -m 755 assets/compare-screens.sh ~/.config/herdr-core/compare-screens
```

`agent` and `role-args` sit in `~/.config/herdr-core/`, so a template finds them from any worktree and any folder. `scripts/tests/role-args.test.sh` tests both.

`operator-run '<command>'` is for a command the operator must run. It opens a pane under the calling agent's own pane (found from `HC_TERMINAL_ID`) that shows the command, waits for Enter, runs it and leaves a shell. The command goes to the pane as one argv element, so quotes, `$` and `;` survive and nothing runs before Enter. It exits 1 with one stderr line when `HC_TERMINAL_ID` is unset, `herdr-app` or `jq` is missing, or the pane is not found; then give the command in a fenced code block. Never put a secret in the command. `scripts/tests/operator-run.test.sh` tests it with a stub `herdr-app`.

`compare-screens <left> <right> <out dir> [--widths 390,1440,2560]` puts two screens side by side. A side is a URL, an HTML file (rendered) or an image (a mock-up, scaled to the width). For each width it writes `<w>-left.png`, `<w>-right.png` and `<w>-compare.png` (top-aligned and labelled, so a difference in page length shows) and prints each path and page height. A page is trimmed under its content, so a page shorter than the screen shows its own length. It is headless (`playwright` Firefox and `magick`, and `curl` for a URL), uses no `DISPLAY` and opens no window. It exits 1 with one stderr line, and writes nothing, when a tool is missing or a URL does not answer. An owner and a reviewer run it on a screen change. `scripts/tests/compare-screens.test.sh` tests it.

- `owner`: one PR, from build to green CI. In a repo whose `.claude/pstack-mandate.md` turns pstack on, it runs poteto-mode with its subagents for tier 2 and 3; with no mandate it builds tier 1 and 2 itself and runs poteto-mode only for tier 3 (pstack is off globally since the reset). It pushes its own branch, waits for CI in the background, reports at code-ready, and merges on green at tier 1 only.
- `implementer`: feature and refactoring work.
- `fixer`: one bug, reproduced and root-caused.
- `reviewer`: read-only, findings proven by a run. Use it for adversarial review.
- `verifier`: the tier 2 verifier agent. It has no template of its own: start `reviewer` with `--label role=verifier` and a verifier brief. `role-args` then tries the `verifier` line before `judgment and prose`. It runs the acceptance checks live, reads the diff, and checks the tests against "Tests follow risk". Before its report it sets `hc label <its address> pr=<number> verdict=PASS head=<full sha>` (or `FAIL`), the full sha of the head it checked, which Sitrep Live reads for verdicts first try and, for a started card, as its approval while the pull request's head is that sha.

`docs/model-selection.md` shows how every agent's model is chosen, and what enforces each part. To move a worker up from its role's model, see "Start a worker".