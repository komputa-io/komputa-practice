---
title: Change a playbook
description: Edit a process playbook, regenerate the prompt nudge and the project playbooks, and make the change reach your running sessions.
sidebar:
  order: 9
---

Use this guide when a [playbook](/guides/playbooks) gives the wrong steps, names the wrong skill, or triggers on the wrong prompt. Every playbook is generated from one source file, `process/playbooks.toml` (paired with skill descriptions in `process/skills.toml`). Never edit the generated files by hand.

## Before you start

- A clone of the practice with Node 24 and Python 3.
- Every skill named in a core step must exist in `skills/` so new engineers work out of the box without installing external skill packs.

## Steps

1. **Edit `process/playbooks.toml`.** Each `[[scenario]]` defines an `id`, `title`, `tier`, `triggers`, `done_check`, `why`, and ordered `[[scenario.step]]` entries. Each step has a `do` line and optional `skill`, `also`, and `before`/`after` anchors (used when optional `pstack` project playbooks are generated).

2. **Describe every skill a step names in `process/skills.toml`.** Add an entry with `role` (`Shaper`, `Architect`, `Designer`, `Developer`, `DevOps`, `Reviewer`, or `Any role`), `value`, `how`, `when`, and `example`. Set `slash_only = true` when a skill has `disable-model-invocation: true`. `scripts/playbooks.py check` enforces exact 1:1 parity between steps in `process/playbooks.toml` and entries in `process/skills.toml`. The [Skills by role](/reference/playbook-skills) page is generated from `process/skills.toml`.

3. **Account for bundled skills not named in steps.** Any skill in `skills/` that no playbook step names must be listed under `[covered]` or `[standalone]` in `process/playbooks.toml` with a one-line explanation.

4. **Regenerate derived files.** From the practice repo root:

   ```sh
   python3 scripts/playbooks.py nudge adapters/pi/nudge-rules.json
   python3 scripts/playbooks.py agents 'template/{% if pstack_plugin and kind in ["app", "cli"] %}.agents{% endif %}/playbooks'
   ```

   `adapters/pi/nudge-rules.json` is the shared nudge table read by Antigravity (`adapters/antigravity/nudge.mjs`), Pi (`adapters/pi/nudge.ts`), and Claude Code (`gates/nudge-prompt.sh`). The docs site generates playbook pages automatically during `npm run docs:build`.

5. **Run the checks.** `scripts/check.sh` runs `python3 scripts/playbooks.py check` and fails if any generated file drifts from `process/playbooks.toml` or `process/skills.toml`:

   ```sh
   scripts/check.sh
   ```

6. **Sync running sessions after merge.**
   - **Antigravity:** `adapters/antigravity/nudge.mjs` reads `adapters/pi/nudge-rules.json` directly through the plugin symlink, so `git pull` updates it automatically on the next session.
   - **Pi:** When loaded via `scripts/install.sh --agent pi --apply` (which points `settings.json` directly at `adapters/pi/`), restart your Pi session after `git pull`. If you installed a manual copy under `~/.pi/agent/komputa-adapter/`, copy `adapters/pi/nudge-rules.json` over and restart Pi.
   - **Claude Code:** `gates/nudge-prompt.sh` reads from your checkout on each prompt, so `git pull` takes effect immediately.

## Check it worked

Test the prompt nudge against the shared rules file:

```sh
echo '{"prompt":"start a new app","session_id":"t1"}' | node adapters/pi/nudge-hook.ts
```

Verify the Antigravity adapter tests and live install parity:

```sh
./adapters/antigravity/antigravity.test.sh
gates/check-live.sh
```

## Next steps

- [Playbooks](/guides/playbooks): every scenario currently generated from `process/playbooks.toml`.
- [Skills by role](/reference/playbook-skills): the generated role index built from `process/skills.toml`.
- [Contribute to the practice](/guides/contribute): full checklist for changing rules, guards, template, or docs.
