# Komputa Practice

This repo holds the engineering practice that [Komputa](https://komputa.io) uses
to build production software with governed AI coding agents. It is built for
**Antigravity** as the primary agent (with full parity for **Pi** and **Claude
Code**), and serves both engineering teams and individual operators.

One session plans, builds, and opens pull requests one slice at a time; an
independent verifier agent checks every pull request that changes behaviour;
and deterministic guards refuse what must never run. The repo provides the
working rules, the PreToolUse guards, the Copier project template, the house
engineering skills, and the evidence behind each rule.

![A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.](docs/quality-funnel.png)

## Documentation

The docs site is at [docs.komputa.io](https://docs.komputa.io). It is built
from this repo, so each page is also a file here:

| Start with | Page | File |
|---|---|---|
| What it is and why | [Introduction](https://docs.komputa.io/start) | `site/start/index.md` |
| Install for Antigravity, Pi, or Claude Code | [Set up your agent](https://docs.komputa.io/start/set-up) | `site/start/set-up.md` |
| Install and make a first verified change | [Quickstart](https://docs.komputa.io/start/quickstart) | `site/start/quickstart.md` |
| Drop-in Windows-safe starter kit (no Copier / no `jq`) | [Practice Lite](https://docs.komputa.io/guides/practice-lite) | `starter/practice-lite/` |
| Step-by-step workflows | [Guides](https://docs.komputa.io/guides) | `site/guides/` |
| Architecture, safety, and evidence | [Explanation](https://docs.komputa.io/explanation) | `site/explanation/`, `docs/` |
| Release the template | [Release procedure](docs/release.md) | `docs/release.md` |
| Guards, rules, conventions, and skills | [Reference](https://docs.komputa.io/reference) | `site/reference/`, `rules/`, generated pages |

## Check

```sh
scripts/check.sh
```

It runs every check in this repo: the scrub check, shellcheck, shfmt, ruff,
Trivy, skill validation, and the guard/adapter/watcher test suites. CI runs
the same command alongside the Copier template tests (`cd standards && uv run --locked pytest`).
To contribute, see [Contribute to the practice](https://docs.komputa.io/guides/contribute)
(`site/guides/contribute.md`).

## Credits

- [pstack](https://github.com/cursor/plugins/tree/main/pstack) is Lauren
  Tan's skill stack, under the MIT license (optional add-on for `poteto-mode`
  and specialist workflows).
- The [Claude Code port of pstack](https://github.com/michael-denyer/pstack-claude)
  is by Michael Denyer.
- `gates/block-dangerous-git.sh` starts from Matt Pocock's git-guardrails
  skill in [mattpocock/skills](https://github.com/mattpocock/skills), under
  the MIT license. We removed its block on a plain `git push` and added the
  pinned-lease rule for forced pushes.
- The quality funnel is our own drawing of a funnel by Lauren Tan (poteto).
- [herdr](https://releases.herdr.dev) provides `herdr-app` and `hc`. Our
  skill adds rules on top of herdr's own `hc --skill` and
  `herdr-app --skill` guides.

The rest of this repo is Komputa's own work, under the MIT license in
`LICENSE`.
