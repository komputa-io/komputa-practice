---
title: Run a session overnight
description: Keep a long session running while nobody watches it using /goal or the practice-watch systemd timer, with webhook alerts and morning digests.
sidebar:
  order: 4
---

Use this guide when a multi-PR program should keep progressing while you are away from the keyboard.

- **In Antigravity, Claude Code, or Pi:** Use `/goal` for autonomous slice-by-slice execution (built into Antigravity; installed by `scripts/install.sh` and [Practice Lite](/guides/practice-lite) for Claude Code and Pi). Antigravity also provides `/schedule` for recurring checks.
- **In Herdr terminal sessions (Antigravity `agy`, Pi, or Claude Code):** Use `watcher/practice-watch` with `watcher/watcherctl` to label leads, nudge idle terminals, trigger clean context handovers, and send alerts when only a human can decide.

## Before you start (Herdr + `practice-watch`)

- The lead session runs inside an `hc` terminal (Herdr).
- Linux workstation with systemd user timers.
- Your program has its plan, defaults, and merge/deploy policy set ([Run large work as a program](/guides/large-work)).
- Optional: configure `scripts/alert-webhook.sh` so blocked sessions notify your phone or chat ([Operator Inbox](/guides/operator-inbox)).

## Steps

1. **Install the systemd user timer once.** From your practice clone:

   ```sh
   cd ~/Code/komputa-practice
   watcher/watcherctl install            # dry run: prints unit files without writing
   watcher/watcherctl install --apply    # writes practice-watch.service and .timer, enables linger
   watcher/watcherctl enable             # runs practice-watch pass --apply every 5 minutes
   ```

2. **Configure optional watcher settings.** Put overrides in `~/.config/practice-watch.env`:

   | Variable | Default | What it controls |
   |---|---|---|
   | `WATCH_AUTO_ADOPT` | `0` (opt-in) | Set to `1` only if you want every unlabelled top-level agent session automatically placed on the watch |
   | `WATCH_MAX_HANDOVERS` | `3` | Maximum handover generations (`watch.gen`) before alerting instead of spawning another session |
   | `WATCH_CTX_K` | `250` | Context threshold (in thousands of tokens) that triggers a handover request on Claude Code and Pi |
   | `WATCH_AGY_MAX_CHECKPOINTS` | `3` | Auto-compaction (`CHECKPOINT`) count in an Antigravity transcript that triggers a handover request (`0` disables) |
   | `WATCH_AGY_TURNS` | `0` | Optional fallback turn cap for Antigravity when transcript metrics are unavailable (`0` disables) |
   | `WATCH_QUIET_MIN` | `30` | Idle minutes before sending a nudge |
   | `WATCH_MAX_NUDGES` | `12` | Maximum nudges before raising an alert |
   | `WATCH_CLOSE_H` | `3` | Hours an old handed-over session (`watch.old=1`) stays idle before its pane closes |
   | `WATCH_ALERT_CMD` | unset | Command invoked once on blocked, out-of-nudges, ended, or `watch=waits` states — set to `~/Code/komputa-practice/scripts/alert-webhook.sh` with `ALERT_WEBHOOK_APPLY=1` and `ALERT_WEBHOOK_URL` |

3. **Put the lead session on the watch.** Because `WATCH_AUTO_ADOPT` defaults to `0`, opt your session in explicitly from inside its `hc` terminal (or pass its terminal ID):

   ```sh
   ~/Code/komputa-practice/watcher/practice-watch on       # or: ... on t7
   ~/Code/komputa-practice/watcher/practice-watch status   # list watched terminals
   ```

   This labels the terminal `watch=on` and `lead=1`, resetting its nudge counter.

4. **Leave it running.** Every 5 minutes, `practice-watch pass --apply`:
   - Leaves working or recently active terminals alone.
   - Requests a structured handoff when context exceeds `WATCH_CTX_K` (250k tokens on Claude Code/Pi) or when an Antigravity session reaches `WATCH_AGY_MAX_CHECKPOINTS` auto-compactions (default `3`; live `ctx` and `ckpt` counts show in `practice-watch status`), then starts a fresh lead from that handoff via `practice-watch handover` (up to `WATCH_MAX_HANDOVERS`, default `3`), stopping leftover shells by PID unless preserved with `--keep`.
   - Nudges an idle terminal with work remaining only when its input prompt is safe (never typing over you).
   - Fires one alert via `WATCH_ALERT_CMD` (including the redacted last reply from `scripts/last-reply.mjs`) if the session is blocked, out of nudges, ended, or explicitly marked `watch=waits`.

5. **Review when you return.** Ask any agent for a briefing via the bundled `briefing` skill (*"what happened overnight?"* / *"give me a briefing"*), or run the collector directly and inspect the current lead (handovers move `lead=1` to the newest terminal):

   ```sh
   ~/Code/komputa-practice/scripts/sitrep-brief.py --since 12 --all-active
   hc ls --label lead=1
   ```

   Take the lead off the watch once you are back at the desk:

   ```sh
   ~/Code/komputa-practice/watcher/practice-watch off <lead terminal>
   ```

## Check it worked

```sh
watcher/watcherctl status
```

It shows the timer schedule, recent pass logs, and currently watched terminals.

## Stop or remove the timer

```sh
watcher/watcherctl disable            # stop the timer
watcher/watcherctl uninstall --apply  # remove the systemd service and timer
```

## Next steps

- [Operator Inbox](/guides/operator-inbox): local Herdr inbox mod, pluggable webhook alerts, and deterministic morning brief.
- [Run large work as a program](/guides/large-work): structuring multi-PR plans and handoffs.
- [Context economics](/explanation/context-economics): why context budgets and handover caps save tokens and prevent drift.
