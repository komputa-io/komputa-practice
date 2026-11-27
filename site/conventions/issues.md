---
title: Issues
description: The Estimate line, the Parent line, how a pull request links to its issue, and the Grew line.
---

Four lines and one link tie an issue to the work that closes it. Sitrep Live reads them to forecast and to show what a piece of work cost.

## Estimate

An agent that files an issue puts one line in its body, so Sitrep Live can forecast from sizes and not from a count of issues:

```text
Estimate: M (S–L). Basis: #298, #301 (both M, this adds a migration).
```

- **Size.** One of `S`, `M`, `L` or `XL` (1, 2, 3 and 5 or 8 points, relative to the project's own work). The range holds it: low ≤ size ≤ high. The dash may be `–` or `-`.
- **Range.** The range carries the confidence. `M (M–M)` is a known path. `M (S–L)` has some unknowns. `M (S–XL)` is novel.
- **Basis.** Base the size on 3–5 closed issues in the project that look alike, and name them. On a new project, say that the basis is experience. In `app/`, `npx tsx scripts/reference.ts --project <forge key> --q "words of the title" --json` lists similar closed issues and what each took.

**What holds it.** `gates/block-issue-estimate.sh` refuses `gh issue create` and `odev issue create` without a well-formed line, and names the format. An issue that also has the `needs-triage` label passes, so an issue that a person files in the web UI is triaged in. A repo opts out with `git config komputa.estimate-rule off`. The template's GitHub issue template and its machine-filed issues carry the line. OneDev has no issue template.

## Parent

A `Parent:` line in an issue body names the issue it belongs to. The Sitrep Live spec (`docs/sitrep-live/spec.md`) defines it. **What holds it:** prose.

## Link a pull request to its issue

Sitrep Live ties a pull request to issue N when its branch is `<kind>/<N>-…` or its body says `Closes #N`, `Fixes #N` or `Resolves #N`. It never guesses from a title. Name the issue in the branch: see [Branch names](/conventions/branch-names). **What holds it:** the branch hook holds the number on `feat` and `fix`. The body words are prose.

## Grew

When the work ended larger than its estimate, the pull request that closes the issue says why with one line:

```text
Grew: <reason>
```

The reason is one of `hidden dependency`, `wrong assumption`, `scope added`, `infrastructure or flakes`, `unclear spec`. The template's pull request template has a `Grew` section for it. **What holds it:** prose.
