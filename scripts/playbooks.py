#!/usr/bin/env python3
"""Check process/playbooks.toml, the source of the prompt nudges and the process docs.

    scripts/playbooks.py check [--skills-root DIR ...]
    scripts/playbooks.py pages OUTDIR     # one docs page for each scenario, plus an index
    scripts/playbooks.py nudge FILE       # the keyword rules the prompt nudge reads (adapters/pi/nudge-rules.json)
    scripts/playbooks.py agents OUTDIR    # one pstack project playbook for each scenario that has anchored steps
    scripts/playbooks.py skills FILE      # the skills page, by role, from process/skills.toml

Fails (exit 1) on a malformed scenario, an id used twice, a skill in a step that [covered] or [standalone]
also claims (their keys are fnmatch globs), a `pstack` stem with no poteto-mode/playbooks/<stem>.md in the
pstack skills root, and, when installed skills can be found, a step that names a skill that is not installed.
Also fails when a skill that a step names has no entry in process/skills.toml (role, value, how, when, example), when
an entry has an empty field or a role that is not in ROLES, and when an entry is for a skill that no step names.
Lists, and does not fail on, each installed skill that no step names and that [covered] and [standalone]
do not claim: that list is the skills the playbooks do not advertise yet. `plugin:skill` is matched on `skill`.
With no installed skill to read (a CI container) it checks the structure and says so.
`check` also fails when the pstack project playbooks committed in the template differ from what `agents` writes,
and, when pstack's check-playbooks.mjs and node are found, when that script rejects them.
Skill roots: --skills-root (repeatable), else PLAYBOOK_SKILL_ROOTS (colon-separated), else the
operator's usual places. A root holds `<skill>/SKILL.md`.
"""

from __future__ import annotations

import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
NUDGE_FILE = Path(
    os.environ.get("PLAYBOOK_NUDGE_FILE") or HERE / "adapters" / "pi" / "nudge-rules.json"
)
TEMPLATE_AGENTS = (
    HERE
    / "template"
    / '{% if pstack_plugin and kind in ["app", "cli"] %}.agents{% endif %}'
    / "playbooks"
)
AGENTS_DIR = Path(os.environ.get("PLAYBOOK_AGENTS_DIR") or TEMPLATE_AGENTS)
SOURCE = Path(os.environ.get("PLAYBOOK_SOURCE") or HERE / "process" / "playbooks.toml")
SKILLS_SOURCE = Path(os.environ.get("PLAYBOOK_SKILLS") or HERE / "process" / "skills.toml")
ROLES = ("Shaper", "Architect", "Designer", "Developer", "DevOps", "Reviewer", "Any role")
SKILL_FIELDS = ("role", "value", "how", "when", "example")
KEBAB = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
DEFAULT_ROOTS = (
    "~/.agents/skills",
    "~/.pi/agent/skills",
    "~/.pi/agent/git/github.com/michael-denyer/pstack-claude/plugins/pstack/skills",
)


def skill_names(roots: list[Path]) -> set[str]:
    names: set[str] = set()
    for root in roots:
        for md in root.glob("*/SKILL.md"):
            m = re.search(r"^name:\s*(\S+)", md.read_text(errors="ignore"), re.MULTILINE)
            names.add(m.group(1) if m else md.parent.name)
    return names


def bare(skill: str) -> str:
    return skill.split(":")[-1]


SKILLS_DIR = Path(__file__).resolve().parent.parent / "skills"


def skill_link(skill: str) -> str:
    """A skill name as a link to its entry on the skills page."""
    name = bare(skill)
    return f"[`{name}`](/reference/playbook-skills#{name})"


def skill_usage(data: dict) -> dict[str, list[tuple[dict, int, dict]]]:
    """For each skill a step names: the (scenario, step number, step) that name it."""
    usage: dict[str, list[tuple[dict, int, dict]]] = {}
    for s in data.get("scenario", []):
        for n, st in enumerate(s.get("step", []), 1):
            for k in [st["skill"], *st.get("also", [])] if "skill" in st else []:
                usage.setdefault(bare(k), []).append((s, n, st))
    return usage


def structure_errors(data: dict) -> list[str]:
    errors: list[str] = []
    seen: set[str] = set()
    for s in data.get("scenario", []):
        sid = s.get("id", "?")
        if not KEBAB.match(sid) or sid in seen:
            errors.append(f"scenario id {sid!r} is not kebab-case or is used twice")
        seen.add(sid)
        if s.get("tier") not in (1, 2, 3):
            errors.append(f"{sid}: tier must be 1, 2 or 3")
        if s.get("pstack_min_tier", 2) not in (1, 2, 3):
            errors.append(f"{sid}: pstack_min_tier must be 1, 2 or 3")
        if "done_check" in s and not str(s["done_check"]).strip():
            errors.append(f"{sid}: done_check is empty")
        for key in ("title", "why"):
            if not str(s.get(key, "")).strip():
                errors.append(f"{sid}: {key} is empty")
        triggers = s.get("triggers", [])
        if not triggers or any(t != t.lower() or not t.strip() for t in triggers):
            errors.append(f"{sid}: triggers must be non-empty lower-case words or phrases")
        for st in s.get("step", []):
            anchors = [st[k] for k in ("after", "before") if k in st]
            if (
                len(anchors) > 1
                or any('"' in a or not a.strip() for a in anchors)
                or (anchors and "pstack" not in s)
            ):
                errors.append(
                    f"{sid}: a step has more than one anchor, a quote in it, or an anchor with no `pstack`"
                )
        guide = s.get("guide")
        if guide and not (HERE / "site" / f"{guide.strip('/')}.md").is_file():
            errors.append(f"{sid}: guide {guide!r} is not a page in site/")
        steps = s.get("step", [])
        if not steps or any(not str(st.get("do", "")).strip() for st in steps):
            errors.append(f"{sid}: needs steps, each with a `do`")
    if not seen:
        errors.append("no scenario")
    return errors


def named_skills(data: dict) -> set[str]:
    return {
        bare(n)
        for s in data.get("scenario", [])
        for st in s.get("step", [])
        for n in [*([st["skill"]] if "skill" in st else []), *st.get("also", [])]
    }


def skill_entries(skills: dict) -> dict[str, dict]:
    """The entries of skills.toml, keyed by bare skill name (`pstack:tdd` is keyed `tdd`)."""
    return {bare(k): v for k, v in skills.get("skill", {}).items()}


def skill_doc_errors(data: dict, skills: dict) -> list[str]:
    entries = skill_entries(skills)
    named = named_skills(data)
    errors = [
        f"skill {n} is named in a step and has no entry in process/skills.toml"
        for n in sorted(named - entries.keys())
    ]
    errors += [
        f"process/skills.toml has an entry for {n}, which no step names"
        for n in sorted(entries.keys() - named)
    ]
    for n, e in sorted(entries.items()):
        errors += [
            f"skills.toml {n}: {f} is empty or missing"
            for f in SKILL_FIELDS
            if not str(e.get(f, "")).strip()
        ]
        if e.get("role") and e["role"] not in ROLES:
            errors.append(f"skills.toml {n}: role {e['role']!r} is not one of {', '.join(ROLES)}")
    return errors


def claimed(name: str, globs: dict) -> bool:
    return any(fnmatch.fnmatchcase(name, g) for g in globs)


def pstack_errors(data: dict, pstack_dirs: list[Path]) -> list[str]:
    if not pstack_dirs:
        return []
    stems = {f.stem for d in pstack_dirs for f in d.glob("*.md")}
    return [
        f"{s.get('id')}: pstack {s['pstack']!r} is not a poteto-mode playbook"
        for s in data.get("scenario", [])
        if "pstack" in s and s["pstack"] not in stems
    ]


def check(
    data: dict, installed: set[str], pstack_dirs: list[Path] = (), skills: dict | None = None
) -> tuple[list[str], list[str]]:
    """Return (errors, unclaimed skills)."""
    errors = structure_errors(data) + pstack_errors(data, list(pstack_dirs))
    errors += skill_doc_errors(data, skills) if skills is not None else []
    named = {
        bare(n)
        for s in data.get("scenario", [])
        for st in s.get("step", [])
        for n in [*([st["skill"]] if "skill" in st else []), *st.get("also", [])]
    }
    claims = {**data.get("covered", {}), **data.get("standalone", {})}
    errors += [
        f"{n} is both in a scenario and in [covered] or [standalone]"
        for n in sorted(named)
        if claimed(n, claims)
    ]
    if installed:
        errors += [f"step names {n}, which is not installed" for n in sorted(named - installed)]
        return errors, sorted(n for n in installed - named if not claimed(n, claims))
    return errors, []


GENERATED = "This page is generated from `process/playbooks.toml`. Do not edit it: change that file, and the next build changes this page."


def scenario_page(s: dict, order: int) -> str:
    steps = []
    for n, st in enumerate(s["step"], 1):
        skills = [st["skill"], *st.get("also", [])] if "skill" in st else []
        tail = f" Skill: {', '.join(skill_link(k) for k in skills)}." if skills else ""
        steps.append(f"{n}. {st['do']}{tail}")
    lines = [
        "---",
        f"title: {json.dumps(s['title'])}",
        f"description: {json.dumps(s['why'])}",
        f"sidebar:\n  order: {order}",
        "---",
        "",
        GENERATED,
        "",
        "Use this page when your prompt says something like: "
        + ", ".join(json.dumps(t) for t in s["triggers"])
        + ".",
        "",
        f"**Tier {s['tier']}.** {s['why']}",
        "",
        "## Steps",
        "",
        *steps,
    ]
    if "guide" in s:
        lines += [
            "",
            f"For the full walkthrough, read the [{s['guide'].rsplit('/', 1)[-1].replace('-', ' ')} guide]({s['guide']}).",
        ]
    if "pstack" in s:
        tier = s.get("pstack_min_tier", 2)
        lines += [
            "",
            f"When pstack runs the work (tier {tier} and up), it follows its `{s['pstack']}` playbook. The steps above add what pstack lacks.",
        ]
    if "done_check" in s:
        lines += [
            "",
            "## Before you start",
            "",
            f"If the prompt gives no check that can pass or fail, ask: {s['done_check']}",
        ]
    return "\n".join(lines) + "\n"


def step_text(st: dict) -> str:
    skills = [st["skill"], *st.get("also", [])] if "skill" in st else []
    return st["do"] + (f" Skill: {', '.join(f'`{bare(k)}`' for k in skills)}." if skills else "")


def agent_playbook(s: dict) -> str | None:
    """The pstack project playbook for a scenario, or None when no step is anchored."""
    changes = [
        f'- **{"After" if "after" in st else "Before"}** "{st.get("after") or st["before"]}"\n  {step_text(st)}'
        for st in s.get("step", [])
        if "after" in st or "before" in st
    ]
    if not changes:
        return None
    when = f"{s['title']}: {s['why']}"
    return (
        f"---\nextends: [{s['pstack']}]\nwhen: {json.dumps(when)}\n---\n\n"
        f"### {s['title']}, with the house steps\n\n"
        "Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.\n\n"
        + "\n\n".join(changes)
        + "\n"
    )


def agent_files(data: dict) -> dict[str, str]:
    files = {f"{s['id']}.md": text for s in data.get("scenario", []) if (text := agent_playbook(s))}
    return files


def write_agents(data: dict, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for name, text in agent_files(data).items():
        (out / name).write_text(text)


def agents_drift(data: dict) -> list[str]:
    want = agent_files(data)
    have = {f.name: f.read_text() for f in AGENTS_DIR.glob("*.md")} if AGENTS_DIR.is_dir() else {}
    return [
        f"template pstack playbook {n} is out of date: run `scripts/playbooks.py agents <template dir>`"
        for n in sorted(set(want) | set(have))
        if want.get(n) != have.get(n)
    ]


def pstack_check_errors(project: Path) -> list[str]:
    """Run pstack's own check-playbooks.mjs on a project, when node and the script are there."""
    script = next(
        iter(
            Path(
                "~/.pi/agent/git/github.com/michael-denyer/pstack-claude/plugins/pstack/skills/poteto-mode/scripts"
            )
            .expanduser()
            .glob("check-playbooks.mjs")
        ),
        None,
    )
    if not script or not shutil.which("node"):
        return []
    done = subprocess.run(
        ["node", str(script), str(project)], capture_output=True, text=True, check=False
    )
    return [] if done.returncode == 0 else [done.stderr.strip()]


def nudge_rules(data: dict) -> str:
    """The rules the prompt nudge reads: for each scenario its triggers, tier, check question and the skills of its steps."""
    rules = []
    for s in data.get("scenario", []):
        names = [
            bare(k)
            for st in s["step"]
            for k in ([st["skill"], *st.get("also", [])] if "skill" in st else [])
        ]
        rules.append(
            {
                "id": s["id"],
                "title": s["title"],
                "tier": s["tier"],
                "triggers": s["triggers"],
                "done_check": s.get("done_check", ""),
                "skills": list(dict.fromkeys(names))[:5],
            }
        )
    return json.dumps(rules, indent=1) + "\n"


def nudge_drift(data: dict) -> list[str]:
    have = NUDGE_FILE.read_text() if NUDGE_FILE.is_file() else ""
    if have == nudge_rules(data):
        return []
    return [
        f"{NUDGE_FILE.name} is out of date: run `scripts/playbooks.py nudge adapters/pi/nudge-rules.json`"
    ]


def write_pages(data: dict, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for order, s in enumerate(data["scenario"], 1):
        (out / f"{s['id']}.md").write_text(scenario_page(s, order))
        rows.append(f"| [{s['title']}](/guides/playbooks/{s['id']}) | {s['why']} |")
    head = '---\ntitle: "Playbooks"\ndescription: "What to do, step by step, for each kind of work."\nsidebar:\n  order: 0\n---\n'
    body = f"\n{GENERATED}\n\nEach playbook lists the steps that the practice adds to the work, and the skill for each step.\n\n| Playbook | What a mistake costs |\n|---|---|\n"
    (out / "index.md").write_text(head + body + "\n".join(rows) + "\n")


def used_in(entries: list[tuple[dict, int, dict]]) -> str:
    """The scenarios that use a skill, each with its step numbers."""
    steps: dict[str, tuple[dict, list[int]]] = {}
    for s, n, _ in entries:
        steps.setdefault(s["id"], (s, []))[1].append(n)
    return ", ".join(
        f"[{s['title']}](/guides/playbooks/{s['id']}), step{'s' if len(ns) > 1 else ''} {', '.join(map(str, ns))}"
        for s, ns in steps.values()
    )


SKILLS_INTRO = """A skill is a folder with a `SKILL.md` file. It tells your agent how to do one kind of job well. The agent loads a skill when your request matches the skill's description, and follows it. This page says, for each skill that a playbook names, what you get, how it works, when to use it and an example.

To start a skill yourself, name it. In Pi, type `/skill:<name>`. In Claude Code, type `/<name>`, or `/pstack:<name>` for a pstack skill. A skill marked **You start it** never loads alone: you must type its command.

The skills are in groups by [role](/explanation/roles). The practice's own skills (`house-*`, `herdr`, `practice-help`, `standards-feedback`) also have a full page on the [skills reference](/reference/skills)."""


def skill_entry(name: str, key: str, e: dict, uses: list[tuple[dict, int, dict]], own: bool) -> str:
    notes = []
    if e.get("slash_only"):
        notes.append("**You start it.** The agent does not load it alone.")
    if ":" in key:
        notes.append(f"Part of pstack. Start it with `/{key}`.")
    if own:
        notes.append(f"Full rules: [{name} on the skills reference](/reference/skills#{name}).")
    lines = [f"### `{name}`", ""]
    if notes:
        lines += [" ".join(notes), ""]
    lines += [
        f"**What you get.** {e['value']}",
        "",
        f"**How it works.** {e['how']}",
        "",
        f"**When to use it.** {e['when']}",
        "",
        "**Example.**",
        "",
        "```text",
        *(
            [f"Pi:          /skill:{name} {e['example']}", f"Claude Code: /{name} {e['example']}"]
            if e.get("slash_only")
            else [e["example"]]
        ),
        "```",
        "",
        "Used in:",
        "",
        *[
            f"- [{s['title']}](/guides/playbooks/{s['id']}), step {n}: {st['do']}"
            for s, n, st in uses
        ],
        "",
    ]
    return "\n".join(lines)


def skills_page(data: dict, skills: dict) -> str:
    """Every skill the playbooks name, grouped by role, with what it gives, how, when, an example and the steps that use it."""
    usage = skill_usage(data)
    keys = {bare(k): k for k in skills.get("skill", {})}
    entries = skill_entries(skills)
    sections = []
    for role in ROLES:
        names = [n for n, e in entries.items() if e["role"] == role]
        if not names:
            continue
        body = "\n".join(
            skill_entry(
                n, keys[n], entries[n], usage.get(n, []), (SKILLS_DIR / n / "SKILL.md").is_file()
            )
            for n in names
        )
        sections.append(f"## {role}\n\n{body}")
    claims = {**data.get("covered", {}), **data.get("standalone", {})}
    rows = "\n".join(f"| `{k}` | {v} |" for k, v in sorted(claims.items()))
    head = '---\ntitle: "Skills by role"\ndescription: "Each skill a playbook names: what it gives you, how it works, when to use it, and an example."\n---\n'
    generated = GENERATED.replace(
        "`process/playbooks.toml`", "`process/playbooks.toml` and `process/skills.toml`"
    ).replace("that file", "those files")
    return (
        f"{head}\n{generated}\n\n{SKILLS_INTRO}\n\n"
        + "\n".join(sections)
        + "\n## Skills that no step names\n\nThese are claimed on purpose. Each row says why a playbook does not list it.\n\n"
        "| Skill | Why |\n|---|---|\n" + rows + "\n"
    )


def usage_json(data: dict) -> str:
    return json.dumps(
        {name: used_in(entries) for name, entries in skill_usage(data).items()}, indent=1
    )


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[0] == "skills":
        Path(argv[1]).write_text(
            skills_page(tomllib.loads(SOURCE.read_text()), tomllib.loads(SKILLS_SOURCE.read_text()))
        )
        return 0
    if len(argv) == 1 and argv[0] == "usage":
        print(usage_json(tomllib.loads(SOURCE.read_text())))
        return 0
    if len(argv) == 2 and argv[0] == "nudge":
        Path(argv[1]).write_text(nudge_rules(tomllib.loads(SOURCE.read_text())))
        return 0
    if len(argv) == 2 and argv[0] == "agents":
        write_agents(tomllib.loads(SOURCE.read_text()), Path(argv[1]))
        return 0
    if len(argv) == 2 and argv[0] == "pages":
        write_pages(tomllib.loads(SOURCE.read_text()), Path(argv[1]))
        return 0
    if not argv or argv[0] != "check":
        print(__doc__, file=sys.stderr)
        return 2
    roots = [a for i, a in enumerate(argv) if i and argv[i - 1] == "--skills-root"]
    if not roots:
        env = os.environ.get("PLAYBOOK_SKILL_ROOTS")
        roots = env.split(":") if env else list(DEFAULT_ROOTS)
    installed = skill_names([p for r in roots if (p := Path(r).expanduser()).is_dir()])
    data = tomllib.loads(SOURCE.read_text())
    pstack_dirs = [
        p for r in roots if (p := Path(r).expanduser() / "poteto-mode" / "playbooks").is_dir()
    ]
    errors, unclaimed = check(
        data, installed, pstack_dirs, tomllib.loads(SKILLS_SOURCE.read_text())
    )
    errors += agents_drift(data) + nudge_drift(data)
    if AGENTS_DIR.is_dir() and pstack_dirs:
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copytree(AGENTS_DIR, Path(tmp) / ".agents" / "playbooks")
            errors += pstack_check_errors(Path(tmp))
    for e in errors:
        print(f"playbooks: {e}", file=sys.stderr)
    if not pstack_dirs:
        print("playbooks: no pstack skills root found, so `pstack` stems were not checked")
    if not installed:
        print("playbooks: structure checked; no installed skills found, so names were not checked")
    elif unclaimed:
        print(f"playbooks: {len(unclaimed)} installed skills in no scenario and not standalone:")
        print("  " + ", ".join(unclaimed))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
