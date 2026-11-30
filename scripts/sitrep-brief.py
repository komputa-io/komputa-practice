#!/usr/bin/env python3
"""Deterministic on-demand operator briefing collector for Komputa Practice.

Gathers real facts in seconds without running any server:
  1. Waiting, blocked, and live Herdr terminals (if `hc` is installed)
  2. Active and recent Antigravity conversations (if ConversationService env is set)
  3. Recent commits and open PRs (GitHub `gh` or OneDev `odev`) across target or active repos
  4. Clean Markdown (default) or JSON (`--json`) to stdout, or webhook post (`--post`)

Usage:
  scripts/sitrep-brief.py [--since HOURS] [--repo DIR ...] [--all-active] [--json | --post]
"""

from __future__ import annotations

import argparse
import http.client
import ipaddress
import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import UTC, datetime, timedelta
from pathlib import Path

HERE = Path(__file__).resolve().parent


def run(cmd: list[str], cwd: Path | None = None, timeout: int = 15) -> tuple[int, str]:
    try:
        done = subprocess.run(
            cmd,
            cwd=str(cwd) if cwd else None,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return done.returncode, done.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""


def _parse_iso(ts: object) -> datetime | None:
    if not isinstance(ts, str) or not ts:
        return None
    try:
        dt = datetime.fromisoformat(ts)
    except ValueError:
        return None
    return dt if dt.tzinfo is not None else dt.replace(tzinfo=UTC)


def _is_loopback(host: str | None) -> bool:
    if not host:
        return False
    if host == "localhost":
        return True
    try:
        return ipaddress.ip_address(host).is_loopback
    except ValueError:
        return False


def _git_root(path: Path) -> Path | None:
    if not path.exists():
        return None
    rc, out = run(["git", "rev-parse", "--show-toplevel"], cwd=path, timeout=5)
    return Path(out).resolve() if rc == 0 and out else None


def collect_terminals() -> tuple[list[dict], list[dict]]:
    """Return (waiting_terminals, all_live_terminals) from Herdr `hc ls --json`."""
    if not shutil.which("hc"):
        return [], []
    rc, out = run(["hc", "ls", "--json"])
    if rc != 0 or not out:
        return [], []
    try:
        data = json.loads(out)
    except json.JSONDecodeError:
        return [], []
    if not isinstance(data, dict):
        return [], []
    waits: list[dict] = []
    live: list[dict] = []
    for t in data.get("terminals") or []:
        if not isinstance(t, dict) or t.get("state") != "live":
            continue
        labels = t.get("labels") if isinstance(t.get("labels"), dict) else {}
        status = t.get("status")
        st = status.get("state") if isinstance(status, dict) else str(status or "")
        watch = str(labels.get("watch") or "")
        role = str(labels.get("role") or ("lead" if labels.get("lead") == "1" else ""))
        entry = {
            "address": str(t.get("address") or "?"),
            "name": str(t.get("name") or t.get("address") or "?"),
            "status": str(st or "unknown"),
            "cwd": str(t.get("cwd") or ""),
            "role": role,
        }
        live.append(entry)
        if watch == "waits" or st == "blocked" or labels.get("watch.alerted"):
            waits.append(
                {
                    **entry,
                    "reason": "blocked" if st == "blocked" else f"watch={watch or 'alerted'}",
                }
            )
    return waits, live


def collect_conversations(since_hours: int) -> list[dict]:
    """Query local Antigravity ConversationService when env vars are present."""
    raw_addr = os.environ.get("ANTIGRAVITY_LS_ADDRESS", "").strip()
    token = os.environ.get("ANTIGRAVITY_CSRF_TOKEN", "").strip()
    if not raw_addr or not token:
        return []
    url_base = raw_addr if "://" in raw_addr else f"http://{raw_addr}"
    parsed = urllib.parse.urlparse(url_base)
    if parsed.scheme != "http" or not _is_loopback(parsed.hostname) or not parsed.netloc:
        return []

    current_id = os.environ.get("ANTIGRAVITY_CONVERSATION_ID", "").strip()
    cutoff = datetime.now(UTC) - timedelta(hours=since_hours)
    url = f"http://{parsed.netloc}/product.v1.ConversationService/ListConversations"
    body = json.dumps({"pageSize": 30, "includeArchived": False}).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=body,
        headers={
            "Content-Type": "application/json",
            "Connect-Protocol-Version": "1",
            "x-antigravity-csrf-token": token,
        },
        method="POST",
    )
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(req, timeout=3) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except (
        OSError,
        urllib.error.URLError,
        http.client.HTTPException,
        json.JSONDecodeError,
        ValueError,
    ):
        return []

    if not isinstance(payload, dict):
        return []
    results: list[dict] = []
    for conv in payload.get("conversations") or []:
        if not isinstance(conv, dict):
            continue
        cid = str(conv.get("id") or "")
        if not cid:
            continue
        state = conv.get("state") if isinstance(conv.get("state"), dict) else {}
        ann = conv.get("annotations") if isinstance(conv.get("annotations"), dict) else {}
        updated = _parse_iso(state.get("updateTime"))
        run_state = str(state.get("runState") or "").replace("RUN_STATE_", "").lower() or "unknown"
        if updated and updated < cutoff and run_state != "running":
            continue
        title = str(ann.get("title") or str(state.get("summary") or "")[:72] or cid)
        results.append(
            {
                "id": cid,
                "title": title,
                "run_state": run_state,
                "updated": str(state.get("updateTime") or ""),
                "current": cid == current_id,
            }
        )
    return results


def _parse_pr_list(raw: str, status_key: str, default_status: str) -> list[str]:
    try:
        items = json.loads(raw)
    except json.JSONDecodeError:
        return []
    if not isinstance(items, list):
        return []
    out: list[str] = []
    for pr in items:
        if not isinstance(pr, dict) or "number" not in pr or "title" not in pr:
            continue
        status = pr.get(status_key) or default_status
        out.append(f"#{pr['number']} [{status}] {pr['title']}")
    return out


def _open_prs(repo: Path, remote: str) -> list[str]:
    if "github.com" in remote and shutil.which("gh"):
        prc, pout = run(
            [
                "gh",
                "pr",
                "list",
                "--state",
                "open",
                "--json",
                "number,title,mergeStateStatus",
                "--limit",
                "15",
            ],
            cwd=repo,
        )
        if prc == 0 and pout:
            return _parse_pr_list(pout, "mergeStateStatus", "UNKNOWN")
    if remote and "github.com" not in remote and shutil.which("odev"):
        prc, pout = run(
            ["odev", "pr", "list", "--state", "open", "--limit", "15", "--json"], cwd=repo
        )
        if prc == 0 and pout:
            return _parse_pr_list(pout, "status", "OPEN")
    return []


def repo_summary(repo: Path, since_hours: int) -> dict:
    cutoff = (datetime.now(UTC) - timedelta(hours=since_hours)).strftime("%Y-%m-%dT%H:%M:%SZ")
    name = repo.name
    rc, remote = run(["git", "remote", "get-url", "origin"], cwd=repo)
    _, commits_raw = run(
        ["git", "log", "--first-parent", f"--since={cutoff}", "--format=%h %s", "-n", "20"],
        cwd=repo,
    )
    commits = [line for line in commits_raw.splitlines() if line.strip()]
    open_prs = _open_prs(repo, remote if rc == 0 else "")
    return {"name": name, "path": str(repo), "commits": commits, "open_prs": open_prs}


def resolve_repos(explicit: list[str], all_active: bool, live: list[dict]) -> list[Path]:
    seen: dict[Path, None] = {}
    for r in explicit:
        seen[Path(r).resolve()] = None
    if all_active:
        for term in live:
            cwd = term.get("cwd")
            if not cwd:
                continue
            root = _git_root(Path(cwd))
            if root:
                seen[root] = None
        if not seen:
            root = _git_root(Path(os.getcwd()).resolve())
            if root:
                seen[root] = None
        return list(seen.keys())
    if not seen:
        cwd = Path(os.getcwd()).resolve()
        root = _git_root(cwd)
        seen[root or cwd] = None
    return list(seen.keys())


def render_brief(
    since_hours: int,
    summaries: list[dict],
    waits: list[dict],
    live: list[dict],
    conversations: list[dict],
) -> str:
    now = datetime.now(UTC).strftime("%Y-%m-%d %H:%M UTC")
    lines = [f"# Operator Brief ({now}, last {since_hours}h)", ""]
    lines.append("## Waiting on you")
    if not waits:
        lines.append("- Nothing waits on you.")
    else:
        for w in waits:
            role = f" ({w['role']})" if w["role"] else ""
            lines.append(f"- **{w['name']}** `{w['address']}`{role} — {w['reason']}")
    lines.append("")

    if conversations:
        lines.append("## Active & recent conversations")
        for c in conversations:
            tag = " *(this session)*" if c["current"] else ""
            updated = c["updated"][:19].replace("T", " ") + "Z" if c["updated"] else "?"
            lines.append(
                f"- [{c['title']}](conversation://{c['id']}) — **{c['run_state']}** (updated {updated}){tag}"
            )
        lines.append("")

    if live:
        lines.append("## Live terminals")
        for t in live:
            role = f" ({t['role']})" if t["role"] else ""
            cwd = f" in `{t['cwd']}`" if t["cwd"] else ""
            lines.append(f"- `{t['address']}`{role} — {t['status']}{cwd}")
        lines.append("")

    lines.append("## Repositories")
    if not summaries:
        lines.append("- No active repositories discovered.")
    for s in summaries:
        lines.append(f"### {s['name']}")
        if s["open_prs"]:
            lines.append("Open PRs:")
            for pr in s["open_prs"]:
                lines.append(f"- {pr}")
        if s["commits"]:
            lines.append(f"Recent commits ({len(s['commits'])}):")
            for c in s["commits"][:10]:
                lines.append(f"- `{c}`")
        else:
            lines.append("- No commits in window.")
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Deterministic operator briefing collector.")
    parser.add_argument(
        "--since", type=int, default=24, help="Lookback window in hours (default: 24)"
    )
    parser.add_argument(
        "--repo", action="append", default=[], help="Repository path (repeatable; defaults to cwd)"
    )
    parser.add_argument(
        "--all-active",
        action="store_true",
        help="Auto-discover git repos from live Herdr terminal working directories",
    )
    output_group = parser.add_mutually_exclusive_group()
    output_group.add_argument(
        "--json", action="store_true", help="Emit structured JSON instead of Markdown"
    )
    output_group.add_argument(
        "--post", action="store_true", help="Send via scripts/alert-webhook.sh --apply"
    )
    args = parser.parse_args(argv)
    if args.since < 1:
        print("sitrep-brief: --since must be >= 1", file=sys.stderr)
        return 2

    waits, live = collect_terminals()
    conversations = collect_conversations(args.since)
    repos = resolve_repos(args.repo, args.all_active, live)
    for r in repos:
        if not (r / ".git").exists():
            print(f"sitrep-brief: not a git repo: {r}", file=sys.stderr)
            return 1

    summaries = [repo_summary(r, args.since) for r in repos]
    if args.json:
        payload = {
            "since_hours": args.since,
            "waiting": waits,
            "live_terminals": live,
            "conversations": conversations,
            "repositories": summaries,
        }
        sys.stdout.write(json.dumps(payload, indent=2) + "\n")
        return 0

    brief = render_brief(args.since, summaries, waits, live, conversations)
    if args.post:
        webhook = HERE / "alert-webhook.sh"
        done = subprocess.run([str(webhook), "--apply", brief], check=False)
        return done.returncode
    sys.stdout.write(brief)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
