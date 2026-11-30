---
title: Forge vocabulary
description: The triage, priority, state and type words, and how each is spelled on OneDev and on GitHub.
---

The template's filing scripts, `scripts/forge-setup.sh`, and `scripts/audit-builds.py` share one vocabulary for issues across OneDev and GitHub. Both spellings live in a single table: `scripts/forge/vocab.tsv` in each project (sourced from `template/scripts/forge/vocab.tsv`).

| Word | OneDev | GitHub | Set by |
|---|---|---|---|
| `needs-triage` | field `Triage` = `needs-triage` | label `needs-triage` | Every machine-filed issue: Deslop, size refactor, secret scan, security |
| `ready-for-agent`, `needs-info`, `ready-for-human` | field `Triage` values | labels of the same name | A person during triage |
| Priority top | `Priority` = `Critical` | label `priority: top` | A person |
| Priority high | `Priority` = `Major` | label `priority: high` | Size-refactor issues and verified secret-scan issues |
| State `open`, `closed` | `State` = `Open`, `Closed` | GitHub open / closed state | The forge |
| State `in-progress`, `in-review` | `State` = `In Progress`, `In Review` | labels `in-progress`, `in-review` | Native forge boards and agent/PR workflow updates |
| `tracking` | field `Type` = `tracking` | label `tracking` | Standing backlog / nightly tracking issues |
| `security` | `Confidential` flag + `Triage` | label `security` + `needs-triage` | Security-review findings |

Issue body lines (`Estimate:`, `Parent:`, `Grew:`) are body conventions rather than forge fields or labels; see [Issues](/reference/conventions/issues).

## Set it up

`scripts/forge-setup.sh --forge github|onedev [--apply]` checks every required word against your forge. It is a dry run unless you pass `--apply`:

- **GitHub:** creates every missing label when run with `--apply`.
- **OneDev:** fields and states are server-wide settings, so the script checks them and prints any missing values without modifying the server. An administrator adds missing values under **Administration → Issue Settings**. With a non-admin token, `odev` reads observed values currently in use, so an unused value may appear as missing.

The script exits `0` when nothing is missing and `1` when any value is absent.

`scripts/audit-builds.py` runs the same check across projects and reports `MISSING vocabulary ...` on any repo or server with gaps.

## Filing scripts and required OneDev fields

A OneDev project may mark custom fields as required. Filing scripts submit `Triage` (plus `Priority` for high-priority findings), falling back to a minimal field set if rejected. Run `scripts/forge-setup.sh --forge onedev` first so every expected value exists on the server.
