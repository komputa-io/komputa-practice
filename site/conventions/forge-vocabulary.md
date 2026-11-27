---
title: Forge vocabulary
description: The triage, priority, state and type words, and how each is spelled on OneDev and on GitHub.
---

The template's scripts and Sitrep Live use one set of words for an issue. OneDev and GitHub spell them differently. One file holds both spellings: `scripts/forge/vocab.tsv` in each project (the template's copy is `template/scripts/forge/vocab.tsv`). The filing scripts, `scripts/forge-setup.sh` and `scripts/audit-builds.py` read it. Sitrep Live reads the same words from `app/server/src/fleet/forge/model.ts`.

| Word | OneDev | GitHub | Set by |
|------|--------|--------|--------|
| `needs-triage` | field `Triage` = `needs-triage` | label `needs-triage` | Every machine-filed issue: Deslop, size refactor, secret scan, security |
| `ready-for-agent`, `needs-info`, `ready-for-human` | field `Triage` values | labels of the same word | A person, when they triage |
| Priority top | `Priority` = `Critical` | label `priority: top` | A person |
| Priority high | `Priority` = `Major` | label `priority: high` | The agent that files a size-refactor issue, and the secret-scan issues |
| State `open`, `closed` | `State` = `Open`, `Closed` | GitHub's own open and closed | The forge |
| State `in-progress`, `in-review` | `State` = `In Progress`, `In Review` | labels `in-progress`, `in-review` | Sitrep Live reads them to place a card (In Progress is Building, In Review is Code ready) and writes them when a poteto phase reports |
| `tracking` | field `Type` = `tracking` | label `tracking` | The standing "Deslop nightly" issue (kept off the Work board) |
| `security` | `Confidential` flag, plus `Triage` | label `security`, plus `needs-triage` | The security-review issues |

The lines of an issue body (`Estimate:`, `Parent:`, `Grew:`) are not forge words. They are on [Issues](/conventions/issues).

## Set it up

`scripts/forge-setup.sh --forge github|onedev [--apply]` checks the words against the forge. It is a dry run unless you pass `--apply`.

- **GitHub:** it creates each missing label with `--apply`.
- **OneDev:** the fields and the states are server settings, so the script only checks them. It prints each missing value and never edits the server. An administrator adds the value in Administration, Issue Settings. With a token that is not an administrator's, `odev` reads the values in use, and a value no issue has yet shows as missing.

It exits 0 when nothing is missing, 1 when something is.

`scripts/audit-builds.py` runs the same check across every project: a GitHub repo with a missing label, or a OneDev server with a missing value, shows `MISSING vocabulary ...` on the project's line. A OneDev server's gap repeats on each of its projects.

## A filing script and a required field

A OneDev project can require a field. The filing scripts send `Triage` (and `Priority` for a high-priority issue). If the server refuses a set, they try a smaller one, and the last try sends no fields. A project that requires another field refuses every set, and the script stops with OneDev's reason. Run `scripts/forge-setup.sh` first so that the values exist.
