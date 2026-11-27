# How each agent's model is chosen

One file holds every model choice: `~/.claude/pstack-models.md`, the sheet. The operator edits it. Nothing in this repo names a model.

## Two layers

| Agent | Who sets its model | How |
|---|---|---|
| A pstack subagent (`swarm`, `arena`, `how`, `why`, `interrogate`, …) | pstack, per call | The skill reads its own role line in the sheet, or its default when the sheet has none. |
| An `hc` worker (owner, implementer, fixer, reviewer, verifier) | The template | Its `command:` runs `agent` with the role's line, which runs `role-args` (`skills/herdr/assets/role-args.sh`, installed as `~/.config/herdr-core/role-args`). It reads the sheet and prints `--model <m> [--effort <e>]` for `claude`, or `--model <id> [--thinking <e>]` for `pi` (see "A worker on Pi"). The lead moves one worker up with `hc run <template> --label 'model=<m> [@<e>]'`. |

A `claude` with no `--model` runs on the `"model"` in `settings.json`, which is not a role choice.

## Roles and lines

| Role | Line in the sheet |
|---|---|
| `owner`, `implementer` | `feature` |
| `fixer` | `bug-fix` |
| `reviewer` | `judgment and prose` |
| `verifier` | `verifier`, else `judgment and prose` |

A lead (a session labelled `lead=1`; the watcher labels each top-level session so) is held to the `lead` line exactly. Sitrep Live warns ("lead off plan") when a lead runs another model family, stronger without a move-up reason or weaker at all, or, when the line names an effort and the session reports one, another effort. Nothing starts a lead on its line, so switch it with `/model` and `/effort`. A worker is flagged only when it runs a stronger model than its line.

A tier 2 verifier runs as `verifier`: the lead starts the reviewer template with `--label role=verifier`, and `role-args` tries that line first. `reviewer` stays for adversarial review.

A value is a model with an optional effort, as in `<model> @<effort>`. Without an effort, `default effort:` applies; `session` adds none. With no sheet, no such line or an unreadable value, `role-args` prints nothing and says so on stderr, so `claude` runs on the `"model"` in `settings.json`. `app/server/src/fleet/analysis/runner.ts` reads the same line format.

## A repo sheet and the local model

A repo can keep its own sheet, `.claude/models.md` at the top of the checkout, in the same line format. Commit it. `role-args` reads it before the global sheet, so its line for a role wins. A role with no line there uses the global sheet.

The value `local` runs a role on a local model, such as a coding model on the homelab GPU. A project opts in for one role with a line in its repo sheet, for example `bug-fix: local`. To opt out, delete the line. To run one task on it, or off it, start the worker with `--label model=local` or `--label model=<claude model>`.

`local` needs a Claude settings file at `~/.config/herdr-core/local-model.json` (or `$LOCAL_MODEL_SETTINGS`). The file is not in the repo, and it holds no secret:

```json
{
  "model": "codegen",
  "apiKeyHelper": "<secret-tool> litellm master-key",
  "env": {
    "ANTHROPIC_BASE_URL": "http://<litellm host>:4000",
    "LOCAL_MODEL_HEALTH_URL": "http://<model host>:8081/health",
    "ANTHROPIC_DEFAULT_OPUS_MODEL": "codegen",
    "ANTHROPIC_DEFAULT_SONNET_MODEL": "codegen",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": "codegen",
    "CLAUDE_CODE_MAX_CONTEXT_TOKENS": "65536",
    "CLAUDE_AUTOCOMPACT_PCT_OVERRIDE": "70"
  }
}
```

The three `ANTHROPIC_DEFAULT_*` lines keep the background calls and the model aliases on the local model, so no call goes to the cloud. `CLAUDE_CODE_MAX_CONTEXT_TOKENS` tells Claude Code the real window, so it compacts before the server refuses a prompt that is too long.

Before the start, `role-args` checks two things:

1. The health URL answers with `"loaded":true`. A GPU in another mode refuses the connection.
2. No other live `hc` terminal has the label `backend=local`. The model serves one request at a time.

When both pass, it labels a template worker `backend=local` and prints `--model <model> --settings <file>`. When one fails, it says why on stderr and uses the role's line in the global sheet. That line is a Claude model, so the worker runs on Claude. A lead or a check run by hand is never labelled, so it never holds the lock.

A local model has a small window: about 24k of its 65k is used before the task starts. Give a local worker only a small, well-bounded task: one bug fix or one refactor in a few files.

Local output gets the same checks as any other output. A local worker's PR always gets a verifier, at tier 1 too. When one round on the local model fails a check, the next round runs on the Claude line. The reason is `fix-rounds: 1 failed on <check> (local)`.

## A worker on Pi

A worker takes the harness of its lead: `agent` reads the `harness=` label, then the program of the parent terminal (`pi` gives Pi, `claude-code` gives Claude Code), then `$KOMPUTA_HARNESS`, then `claude`. A Pi lead's workers run on Pi with no label. Add `--label harness=pi` (or `claude`) to override. `KOMPUTA_HARNESS` counts only in the environment of the herdr-core holder, and then for every lead on the machine: `hc run` does not pass the lead's shell variables. The template's `agent` then runs `pi $(role-args --harness pi <role line>)`. The role choices stay in the one sheet. Two things differ:

- A model is a Pi model ID. `role-args` turns the line's alias into one through the first `pi models: <alias>=<id>, ...` line that maps it: in the repo's `.claude/models.md`, then in `~/.pi/agent/pstack-models.md` (the sheet the pstack Pi extension reads, `$PI_CODING_AGENT_DIR` moves it), then in the sheet. An alias with no mapping passes as it is, and Pi resolves it. A `model=` label may be a full Pi ID.
- An effort is `--thinking <level>`. Pi has the same five levels.

The value `local` runs on Claude only. On Pi, `role-args` says so on stderr and uses the sheet's line.

## The move-up rule

A worker or a subagent runs on its role's model. It moves up only in one of two cases:

- (a) The feature needs more than the role line: a subtle algorithm, a cross-cutting design or a hard review.
- (b) Two fix rounds on the role's model failed the same check. On the local model, one failed round is enough.

Say in your reply which one you moved up and why, as `feature: <reason>` or `fix-rounds: <n> failed on <check>`. The rule itself is in `rules/working-rules.md`.

## What enforces each part

| Part | What holds it |
|---|---|
| The herdr skill, templates and `role-args` name no model | `scripts/check.sh`, step `no model names` |
| A worker's model comes from the sheet | `role-args` and `scripts/tests/role-args.test.sh` |
| A worker runs in the harness the lead chose | `agent` (`skills/herdr/assets/agent.sh`) and `scripts/tests/role-args.test.sh` |
| A repo sheet line wins; a local worker starts only on a live, free model, else on the Claude line | `role-args` and `scripts/tests/role-args.test.sh` |
| A local worker's PR gets a verifier; one failed local round moves up | Prose only |
| A move-up has a reason | Prose only |

Until 10 November 2026 a launcher held the last two: it read the role's line, refused a move-up with no reason and wrote each launch to a log. The launcher is in `archive/herdr/scripts/`, and `archive/herdr/model-selection.html` draws that flow.
