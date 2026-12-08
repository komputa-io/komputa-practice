# Operator Inbox (Lightweight Sitrep)

Komputa Practice replaces the retired Sitrep Live web hub (archived at git tag
`archive/sitrep-live-v0.7.6`) with three small, zero-server primitives that meet
operators where they already work:

1. **At the desk — Local Herdr Inbox (`herdr/sitrep-live/`)**
   Reads Herdr's live `terminals()` and `agents()` snapshots every 3 seconds.
   No server, no tokens, no subprocess polling, no TUI reply-injection hacks.

   - **Top strip:** shows `◆ Nothing waits on you` (working tint) or `◆ N need(s) you` (warm alert tint) with the oldest wait time and terminal names. Clicking opens the **Needs you** panel (oldest first) with each terminal's preview and 1-click **Go to pane**.
   - **Sidebar badges** (published on `sitrep-live.badges` as `{ state, context, role, lead, old, note, over }` for `my-agents`):

     | Pill / signal | Label / state | Meaning |
     |---|---|---|
     | `Needs you` | `status=blocked` or `watch=waits` | Agent paused on an approval prompt or explicitly waiting for operator input |
     | `<role> Needs you` / `<role> Stuck` | `role=<role>` | Spawned Herdr worker (`owner`, `implementer`, `fixer`, `reviewer`) needing attention |
     | `Stuck` | `watch.alerted=out-of-nudges@…` / `max-handovers@…` | Watched session exhausted nudges or handover generations |
     | `Failed` | `status=error` or `watch.alerted=ended@…` | Session errored or ended unexpectedly |
     | `old Needs you` | `watch.old=1` | Previous generation superseded by a handover (queued to auto-close) |

   To auto-label every unlabelled top-level `agy` (Antigravity), `pi`, or `claude` terminal with `lead=1` and `watch=on` on each 5-minute watcher pass, set `WATCH_AUTO_ADOPT=1` in `~/.config/practice-watch.env` (see [Run a session overnight](/guides/overnight)).

2. **Away from the desk — Pluggable Alert Webhook (`scripts/alert-webhook.sh`)**
   Set `WATCH_ALERT_CMD="scripts/alert-webhook.sh"` and `ALERT_WEBHOOK_APPLY=1`
   with `ALERT_WEBHOOK_URL` (Mattermost, Slack, ntfy, or generic JSON). When a
   watched session blocks, runs out of nudges, ends, or enters `watch=waits`,
   the redacted last reply (via `scripts/last-reply.mjs`, supporting Antigravity,
   Pi, and Claude Code transcripts) is delivered straight to your chat/phone.

3. **On-demand operator briefing — `briefing` skill + `scripts/sitrep-brief.py`**
   Ask any agent for a briefing (*"give me a briefing"*, *"sitrep"*, *"what happened overnight"*, *"catch me up"*) using the bundled `briefing` skill (`skills/briefing/`), or run the deterministic collector directly (or via a 06:30 user timer):

   ```sh
   scripts/sitrep-brief.py --since 12 --all-active [--repo /path/to/repo] [--json] [--post]
   ```

   Prints a deterministic Markdown (or JSON) briefing of waiting and live Herdr terminals, active & recent Antigravity conversations, open PRs (GitHub or OneDev), and recent commits. The `briefing` skill enriches this with session transcripts, watcher status, and read-only alert peeks without advancing watermarks. Native OneDev/GitHub boards remain the source of truth for issues and pull requests.
