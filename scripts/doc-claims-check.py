#!/usr/bin/env python3
"""Deterministic documentation claim audit for komputa-practice.

Verifies selected machine-checkable invariants in documentation against the
live repository so docs and enforcement records cannot silently drift:
  1. Every repo-local path cited in docs/enforcement-matrix.md exists.
  2. Every PreToolUse guard in gates/gates.json is documented in
     docs/enforcement-matrix.md, and every gates/block-*.sh script is
     registered in gates/gates.json.
  3. Every scripts/* path cited in site/reference/repo-layout.md exists.

Exit codes:
  0: all enrolled claims verified
  1: one or more claims are stale or missing
  2: invocation or repository read error (fail-closed)
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

_BACKTICK_RE = re.compile(r"`([^`\n]+)`")
_LOCAL_PREFIXES = (
    "gates/",
    "adapters/",
    "watcher/",
    "process/",
    "rules/",
    "docs/",
    "skills/",
    "scripts/",
    ".githooks/",
    ".onedev-buildspec.yml",
)


def _extract_repo_paths(markdown: str, *, skip_template_rows: bool = False) -> list[str]:
    paths: list[str] = []
    for line in markdown.splitlines():
        if skip_template_rows and "| Template " in line:
            continue
        for token in _BACKTICK_RE.findall(line):
            first = token.strip().split()[0] if token.strip() else ""
            if not first or any(ch in first for ch in ("*", "<", ">", "{", "}", "$", "~")):
                continue
            if first.startswith(_LOCAL_PREFIXES):
                paths.append(first.rstrip(".,;:"))
    return sorted(set(paths))


def _check_matrix_paths(repo: Path) -> dict[str, Any]:
    matrix = repo / "docs" / "enforcement-matrix.md"
    if not matrix.is_file():
        return {
            "id": "enforcement.matrix_paths",
            "status": "unresolved",
            "missing": ["docs/enforcement-matrix.md"],
        }
    text = matrix.read_text(encoding="utf-8")
    missing = [
        p for p in _extract_repo_paths(text, skip_template_rows=True) if not (repo / p).exists()
    ]
    return {
        "id": "enforcement.matrix_paths",
        "status": "verified" if not missing else "stale",
        "missing": missing,
    }


def _check_guards_parity(repo: Path) -> dict[str, Any]:
    gates_json = repo / "gates" / "gates.json"
    matrix = repo / "docs" / "enforcement-matrix.md"
    if not gates_json.is_file() or not matrix.is_file():
        return {
            "id": "enforcement.guards_parity",
            "status": "unresolved",
            "details": "missing gates.json or matrix",
        }

    manifest = json.loads(gates_json.read_text(encoding="utf-8"))
    registered: set[str] = set()
    for entry in manifest.get("PreToolUse", []):
        for hook in entry.get("hooks", []):
            cmd = str(hook.get("command", ""))
            name = Path(cmd).name
            if name.startswith("block-") and name.endswith(".sh"):
                registered.add(name)

    on_disk = {
        p.name
        for p in (repo / "gates").glob("block-*.sh")
        if p.is_file() and not p.name.endswith(".test.sh")
    }
    matrix_text = matrix.read_text(encoding="utf-8")

    unregistered = sorted(on_disk - registered)
    missing_on_disk = sorted(registered - on_disk)
    undocumented = sorted(g for g in registered if f"gates/{g}" not in matrix_text)

    ok = not (unregistered or missing_on_disk or undocumented)
    return {
        "id": "enforcement.guards_parity",
        "status": "verified" if ok else "stale",
        "unregistered_guards": unregistered,
        "missing_guard_files": missing_on_disk,
        "undocumented_guards": undocumented,
    }


def _check_repo_layout_scripts(repo: Path) -> dict[str, Any]:
    layout = repo / "site" / "reference" / "repo-layout.md"
    if not layout.is_file():
        return {
            "id": "site.repo_layout_scripts",
            "status": "unresolved",
            "missing": ["site/reference/repo-layout.md"],
        }
    text = layout.read_text(encoding="utf-8")
    first_col = "\n".join(line.split("|")[1] for line in text.splitlines() if line.startswith("|"))
    cited = [
        p for p in _extract_repo_paths(first_col) if p.startswith("scripts/") and p != "scripts/"
    ]
    missing = [p for p in cited if not (repo / p).exists()]
    return {
        "id": "site.repo_layout_scripts",
        "status": "verified" if not missing else "stale",
        "missing": missing,
    }


def run_audit(repo: Path) -> dict[str, Any]:
    claims = [
        _check_matrix_paths(repo),
        _check_guards_parity(repo),
        _check_repo_layout_scripts(repo),
    ]
    ok = all(c["status"] == "verified" for c in claims)
    return {
        "schema_version": "documentation_claim_audit/v1",
        "ok": ok,
        "repo": str(repo),
        "claims": claims,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify deterministic documentation claims against the repo."
    )
    parser.add_argument(
        "--repo", default=".", help="Repository root path (default: current directory)."
    )
    parser.add_argument("--json", action="store_true", dest="as_json", help="Emit JSON output.")
    args = parser.parse_args(argv)

    repo = Path(args.repo).resolve()
    if not repo.is_dir():
        print(f"doc-claims-check: repository path is not a directory: {repo}", file=sys.stderr)
        return 2

    try:
        report = run_audit(repo)
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        print(f"doc-claims-check: error reading repository files: {exc}", file=sys.stderr)
        return 2

    if args.as_json:
        print(json.dumps(report, indent=2))
    else:
        for claim in report["claims"]:
            print(f"{claim['id']}: {claim['status']}")
            if claim["status"] != "verified":
                for key, val in claim.items():
                    if key not in {"id", "status"} and val:
                        print(f"  {key}: {val}", file=sys.stderr)

    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
