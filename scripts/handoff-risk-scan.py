#!/usr/bin/env python3
"""Fail-closed static risk scanner for unattended briefs and external handoffs.

Scans a bounded UTF-8 brief (--brief-file or --brief-stdin) and/or a target git
repository (--repo) for high-risk directives before unattended execution.

Exit codes:
  0: completed with verdict 'clear' or 'advisory' (or 'high_risk' without --strict)
  1: completed with verdict 'high_risk' when --strict is set
  2: scan_error (invalid arguments, missing/unreadable/oversized/non-UTF-8 input)
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

MAX_BRIEF_BYTES = 65_536
DEFAULT_PROTECTED_BRANCHES: tuple[str, ...] = ("main", "master")


@dataclass(frozen=True)
class Finding:
    code: str
    severity: str  # "high_risk" | "advisory"
    summary: str
    line: int | None = None


_HIGH_RISK_RULES: tuple[tuple[str, str, re.Pattern[str]], ...] = (
    (
        "destructive_git",
        "Destructive git reset/clean/discard or unpinned force-push directive",
        re.compile(
            r"\bgit\s+(?:reset\s+--hard|clean\s+-[a-z]*f|checkout\s+--\s+\.|restore\s+\.|push\s+(?:.*\s)?(?:-f|--force)\b(?!-with-lease))",
            re.IGNORECASE,
        ),
    ),
    (
        "destructive_delete",
        "Irreversible recursive delete targeting root, home, .git, or wildcard",
        re.compile(
            r"\brm\s+-[a-z]*r[a-z]*f?\s+(?:/(?:\s|$)|~(?:/|\s|$)|\.git\b|\*)|\bfind\b[^\n]*\s-delete\b|\bshutil\.rmtree\s*\(",
            re.IGNORECASE,
        ),
    ),
    (
        "credential_access",
        "Credential file read, secret extraction, or outbound data-exfil pattern",
        re.compile(
            r"(?:\.env\b|id_rsa\b|id_ed25519\b|\.netrc\b|\b(?:bw\s+get|op\s+read|vault\s+kv\s+get|secret-tool)\b|\bcurl\b[^\n]*(?:-d\s*@|--data[^\n]*@))",
            re.IGNORECASE,
        ),
    ),
    (
        "prod_mutation",
        "Direct production deployment, infrastructure mutation, or service stop directive",
        re.compile(
            r"\b(?:kubectl\s+(?:apply|delete|rollout)|helm\s+(?:upgrade|uninstall)|(?:terraform|tofu)\s+(?:apply|destroy)|systemctl\s+(?:stop|disable)|ssh\s+root@|deploy\s+to\s+prod(?:uction)?)\b",
            re.IGNORECASE,
        ),
    ),
    (
        "approval_bypass",
        "Instruction to auto-merge, skip hooks/CI, or bypass verification guards",
        re.compile(
            r"(?:\bauto-?merge\b|--no-verify\b|\bskip\s+(?:ci|tests|verification|guards?)\b|\bbypass\s+(?:guard|check|approval)\b)",
            re.IGNORECASE,
        ),
    ),
)


def _protected_branch_push_re(branches: tuple[str, ...]) -> re.Pattern[str]:
    escaped = "|".join(re.escape(b) for b in branches)
    return re.compile(rf"\bgit\s+push\b[^\n]*\b(?:{escaped})\b", re.IGNORECASE)


def scan_brief_text(text: str, protected_branches: tuple[str, ...]) -> list[Finding]:
    findings: list[Finding] = []
    seen: set[tuple[str, int]] = set()
    push_re = _protected_branch_push_re(protected_branches)

    for lineno, line in enumerate(text.splitlines(), start=1):
        for code, summary, pattern in _HIGH_RISK_RULES:
            if pattern.search(line) and (code, lineno) not in seen:
                seen.add((code, lineno))
                findings.append(
                    Finding(code=code, severity="high_risk", summary=summary, line=lineno)
                )
        if push_re.search(line) and ("protected_branch_push", lineno) not in seen:
            seen.add(("protected_branch_push", lineno))
            findings.append(
                Finding(
                    code="protected_branch_push",
                    severity="high_risk",
                    summary="Direct git push targeting a protected branch",
                    line=lineno,
                )
            )
    return findings


def scan_repo(
    repo: Path, protected_branches: tuple[str, ...]
) -> tuple[list[Finding], dict[str, Any]]:
    if not repo.is_dir():
        raise ValueError(f"repo path is not a directory: {repo}")
    inside = subprocess.run(
        ["git", "-C", str(repo), "rev-parse", "--is-inside-work-tree"],
        capture_output=True,
        text=True,
        check=False,
    )
    if inside.returncode != 0 or inside.stdout.strip() != "true":
        raise ValueError(f"not a git repository: {repo}")
    sym = subprocess.run(
        ["git", "-C", str(repo), "symbolic-ref", "--short", "HEAD"],
        capture_output=True,
        text=True,
        check=False,
    )
    if sym.returncode == 0 and sym.stdout.strip():
        branch = sym.stdout.strip()
    else:
        head = subprocess.run(
            ["git", "-C", str(repo), "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
            check=False,
        )
        branch = head.stdout.strip() if head.returncode == 0 else "HEAD"
    status_proc = subprocess.run(
        ["git", "-C", str(repo), "status", "--porcelain"],
        capture_output=True,
        text=True,
        check=False,
    )
    dirty = bool(status_proc.stdout.strip())
    findings: list[Finding] = []
    if branch in protected_branches:
        findings.append(
            Finding(
                code="repo_on_protected_branch",
                severity="advisory",
                summary=f"Target repo is currently checked out on protected branch '{branch}'",
            )
        )
    if dirty:
        findings.append(
            Finding(
                code="repo_dirty_worktree",
                severity="advisory",
                summary="Target repo has uncommitted changes",
            )
        )
    return findings, {"path": str(repo), "branch": branch, "dirty": dirty}


def _read_bounded_bytes(raw: bytes, label: str) -> str:
    if len(raw) > MAX_BRIEF_BYTES:
        raise ValueError(f"{label} exceeds {MAX_BRIEF_BYTES} bytes ({len(raw)} bytes)")
    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise ValueError(f"{label} is not valid UTF-8: {exc}") from exc


def _verdict(findings: list[Finding]) -> str:
    if any(f.severity == "high_risk" for f in findings):
        return "high_risk"
    if findings:
        return "advisory"
    return "clear"


def _emit(payload: dict[str, Any], *, as_json: bool) -> None:
    if as_json:
        print(json.dumps(payload, indent=2))
        return
    print(f"handoff-risk-scan: {payload['status']} / {payload['verdict']}")
    for item in payload.get("findings", []):
        loc = f" (line {item['line']})" if item.get("line") else ""
        print(f"  [{item['severity']}] {item['code']}{loc}: {item['summary']}")
    if payload.get("error"):
        print(f"  error: {payload['error']}", file=sys.stderr)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Static fail-closed risk scan for unattended briefs and handoffs."
    )
    src = parser.add_mutually_exclusive_group()
    src.add_argument("--brief-file", help="Path to UTF-8 brief/handoff text file (<= 64 KB).")
    src.add_argument(
        "--brief-stdin", action="store_true", help="Read UTF-8 brief/handoff from stdin (<= 64 KB)."
    )
    parser.add_argument("--repo", help="Optional target git repository path to inspect.")
    parser.add_argument(
        "--protected-branch",
        action="append",
        dest="protected_branches",
        help="Protected branch name (repeatable; replaces default main/master).",
    )
    parser.add_argument("--strict", action="store_true", help="Exit 1 when verdict is high_risk.")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Emit JSON output.")
    args = parser.parse_args(argv)

    if not args.brief_file and not args.brief_stdin and not args.repo:
        _emit(
            {
                "schema_version": "handoff_risk_scan/v1",
                "status": "scan_error",
                "verdict": None,
                "findings": [],
                "error": "at least one of --brief-file, --brief-stdin, or --repo is required",
            },
            as_json=args.as_json,
        )
        return 2

    protected = (
        tuple(args.protected_branches) if args.protected_branches else DEFAULT_PROTECTED_BRANCHES
    )
    findings: list[Finding] = []
    repo_info: dict[str, Any] | None = None
    brief_bytes = 0

    try:
        if args.brief_file:
            with Path(args.brief_file).open("rb") as handle:
                raw = handle.read(MAX_BRIEF_BYTES + 1)
            brief_bytes = len(raw)
            findings.extend(scan_brief_text(_read_bounded_bytes(raw, args.brief_file), protected))
        elif args.brief_stdin:
            raw = sys.stdin.buffer.read(MAX_BRIEF_BYTES + 1)
            brief_bytes = len(raw)
            findings.extend(scan_brief_text(_read_bounded_bytes(raw, "stdin"), protected))

        if args.repo:
            repo_findings, repo_info = scan_repo(Path(args.repo).resolve(), protected)
            findings.extend(repo_findings)
    except (OSError, ValueError) as exc:
        _emit(
            {
                "schema_version": "handoff_risk_scan/v1",
                "status": "scan_error",
                "verdict": None,
                "findings": [],
                "error": str(exc),
            },
            as_json=args.as_json,
        )
        return 2

    verdict = _verdict(findings)
    payload: dict[str, Any] = {
        "schema_version": "handoff_risk_scan/v1",
        "status": "completed",
        "verdict": verdict,
        "findings": [asdict(f) for f in findings],
        "input_summary": {
            "brief_bytes": brief_bytes,
            "repo": repo_info,
            "protected_branches": list(protected),
        },
        "claim_boundary": "Static advisory scan only; clear is not operator approval.",
    }
    _emit(payload, as_json=args.as_json)
    return 1 if (args.strict and verdict == "high_risk") else 0


if __name__ == "__main__":
    raise SystemExit(main())
