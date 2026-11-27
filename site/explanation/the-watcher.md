---
title: The watcher
description: How one small timer keeps a long agent session going while nobody watches it, for example overnight.
---

A long session sometimes stops with work left: it ends a turn on a question,
or waits out a usage limit, and nobody is there to say "carry on". The
watcher is the one process that notices. It is `watcher/practice-watch`, run
every 5 minutes by a systemd user timer. `watcherctl install` turns on linger
for your user, because without it systemd stops a user's timers at logout,
which is when the watcher is needed.

The timer runs the watcher from the release export,
`~/.sitrep-live/runner/current/watcher/practice-watch`, like every other
service the practice runs on your workstation. A change reaches it by a deploy
and then the install, not by a merge to main. `watcherctl install` refuses when
the export is missing. [Running services](/explanation/running-services) gives
the rule and the reason: on 17 Nov 2026 the timer ran from the working
checkout, which sat detached at an old commit, so a merged fix did not run.

There is one watcher, and it stays one. When we need to watch for another
event, it becomes one more case in the same pass, not a second script or a
second timer.

## Use it

To install it, follow [Run a session overnight](/guides/overnight).

## Who is watched

Every session is watched unless it opts out. Each pass first puts each live
top-level agent session (`claude`, `codex` or `pi`, started with no parent) that
has no `watch` label on the watch and marks it the lead (`watch=on`,
`lead=1`), as `practice-watch on` does. These are left alone:

- a session labelled `watch=off` (it opted out) or `watch=waits`;
- a worker, which has a parent and ends with it;
- an old session that a handover left behind (`watch.old=1`);
- a plain shell.

To opt a session out, run `practice-watch off` for it, or
`hc label <terminal> watch=off`.

An opt-out lasts for that agent only. The labels belong to the hc terminal,
not to the agent, so the watcher records the agent's process id in
`watch.pid`. When you restart the agent in the same pane, the new process
has a new id. The old session's `watch=off` or `watch=waits` then does not
bind it, and the next pass puts it on the watch. On 17 Nov 2026 a restarted
session kept the parked session's `watch=off` and ran unwatched all
afternoon.

## What one pass does

The pass reads each terminal that carries the label `watch=on` from `hc`,
and does one thing with each.

| The session is | The pass |
|---|---|
| working | does nothing |
| idle or done for less than 30 minutes | does nothing |
| idle or done for longer | sends a nudge |
| blocked on a prompt | alerts you, once |
| out of nudges (12) | alerts you, once, and stops nudging |
| ended | alerts you, once |
| live, not blocked, with a context past 250k | asks it, once, for a handoff and a handover (in place of a nudge) |

Then the pass closes each old session that a [handover](#handover) left
behind, once it has been idle for 3 hours.

A nudge is one message. For a Claude Code session it is typed through `hc send`,
but only when the pane's screen shows an empty input line. A draft, a `!` line,
a menu or a dialog gets no nudge: the pass says so on stderr and tries again
next time. A Pi session gets it as a reply file that its reporter takes, and a
Pi pane with no reporter gets none.

> [practice-watch] This session has been idle for 40 minutes, and it is on the
> watch for unattended work (nudge 1 of 12). If work remains, carry on with the
> plan: take the default on any reversible question and say which one you
> took. If only the operator can decide what comes next, say why and run: hc
> label t7 watch=waits. If the work is finished, run: hc label t7 watch=off

So the session answers for itself. `watch=waits` holds the nudges until you
run `practice-watch on` again; `watch=off` takes it off the watch for good,
and a pass does not put it back.

An alert is a line in the journal (`journalctl --user -u
practice-watch.service`). Set `WATCH_ALERT_CMD` to also send it somewhere you
will see it: the command gets the text as its one argument.

## Settings

The service reads `~/.config/practice-watch.env` when it exists:

| Setting | Default | What it sets |
|---|---|---|
| `WATCH_QUIET_MIN` | 30 | Minutes idle before a nudge, and so the time between nudges |
| `WATCH_MAX_NUDGES` | 12 | Nudges before the watcher gives up and alerts. `practice-watch on` resets the count |
| `WATCH_ALERT_CMD` | none | A command that gets each alert as `$1` |
| `WATCH_CALL_TIMEOUT` | 30 | Seconds for each `hc` call and the alert command; a send gets four times that |
| `WATCH_CTX_K` | 250 | Context, in thousands of tokens, past which a session is asked for a handoff |
| `WATCH_CLOSE_H` | 3 | Hours an old session sits idle after a handover before the pass closes it |

With the defaults, a session that waits out a usage limit is nudged every
half hour for six hours, then you hear about it.

## Why it is safe to leave running

- **It keeps no files.** The watch, the nudge count and the last alert are
  labels on the session's own `hc` terminal, so they end with the terminal.
- **It never types over you.** It reads the screen just before it types and
  types only into an empty input line, so a draft, a `!` line (which would run
  in a shell) or an open menu is left alone. A suggested next prompt in the box
  looks like a draft, so it blocks too. The read and the send are two calls:
  `hc send` itself waits while a person types in an attached client.
- **It tells you once.** Each alert is keyed on the state and the time it
  began, so a session blocked all night is one alert, not a hundred.
- **It gives up.** After `WATCH_MAX_NUDGES` nudges it stops and tells you.
  A nudge that does not go through is not counted.
- **It closes only what a handover left behind.** A pass closes a session
  only when a handover marked it old, it has been idle for `WATCH_CLOSE_H`
  hours, and no worker it started still runs.
- **It decides nothing when `hc` is down.** The pass prints one line and
  waits for the next one.
- **Two passes never overlap.** One `flock` holds the pass, and each call
  has a timeout.
- **A dry run is the default.** `practice-watch pass` prints what it would
  do; only the timer passes `--apply`.

## Handover

When a session's context passes 250k (`WATCH_CTX_K`), the pass asks it to
write a handoff at its next quiet point and then run:

```sh
practice-watch handover <handoff file> <terminal> --apply
```

That starts a fresh session in the same folder, space and tab, with the same
command (`claude`, `codex` or `pi`) and the handoff as its first message, and puts it on the
watch. The fresh session also gets the `lead=1` label, and the old one loses
it, so `hc ls --label lead=1` finds the current lead even after several
handovers.
`practice-watch on` marks the lead too; `off` leaves it. The old session comes
off the watch and is marked old (`watch.old=1`), so it can still pass on a
report that arrives late.

hc cannot move a worker to a new parent (herdr-core #93), so the old
session's workers would go on reporting to it. The handover labels the fresh
session `lead.from=<old>`, and each live worker of the old session (and each
terminal already labelled `lead.to=<old>`) `lead.to=<fresh>`. A worker sends its
reports to the address `~/.config/herdr-core/report-to` prints: its
`lead.to`, else its parent; past an old or ended lead it follows `lead.from`,
else the one live lead in that lead's folder. Once it has been idle for 3 hours (`WATCH_CLOSE_H`),
a pass closes it with `hc kill` and `hc rm`, which also closes its pane. A
pass leaves it open while a terminal it started still runs, or once it is on
the watch or the lead again. Its transcript stays on disk
(`~/.claude/projects/`), so what it last said can still be read. Without
`--apply`, `handover` prints what it would do.

Once the fresh session is up, `handover --apply` also stops the shells the
old session left running in the background (a dev server, say). It finds each
Claude Code shell (`bash -c source .../shell-snapshots/...`) under the old agent
and stops it, with all its child processes, by PID: TERM first, then KILL after
a few seconds. It never touches the shell the handover runs in, or the agent's
other children. `--keep PID` (repeatable) leaves that shell's tree running.
Without `--apply`, it lists what it would stop.

Pi is the exception. Its tool shells are plain `bash -c <command>` children, and
`ps` cannot tell them from its other children, so a Pi handover stops none. It
prints each child of the old Pi agent with its PID, and you stop the ones you
know. A Pi lead also gets its own option table: a value option keeps its value, and
a resume option (`-c`, `-r`, `--session`, `--fork`) is left out. Pi extensions
add options (`--pstack-depth`, say). When the old command has an option that
Pi is not known to take, the handover refuses and leaves the old session on the
watch, since the fresh command would be a guess.

## Where it came from

Until 10 November 2026 the practice ran unattended leads and workers, and
kept them alive with two timers: `resume-tick`, which started a new lead
from its handoff when the old one went quiet, and `watch-tick`, which told
each lead about green pull requests and idle workers. Both are in
`archive/herdr/`. The watcher keeps their best rules: tell each finding
once, never send into a half-typed message, cap the tries, wait when `hc`
does not answer, never overlap, and time out every call. It drops what the
one-session practice does not need: launch records, program stores and
restarting a lead.

The tests are `watcher/practice-watch.test.sh`. `scripts/check.sh` runs them
with the rest.
