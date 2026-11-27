---
title: Change a playbook
description: Edit a process playbook, regenerate the prompt nudge and the project playbooks, and make the change reach your running sessions.
sidebar:
  order: 9
---

Use this guide when a [playbook](/guides/playbooks) gives the wrong steps, names the wrong skill, or fires on the wrong prompt. The playbooks come from one file, `process/playbooks.toml`. The nudge rules, the project playbooks in the template and the docs pages are generated from it, so you edit that file and nothing else by hand.

## Before you start

- A clone of the practice, with Node 24 and Python 3.
- The skills you name are installed. `check` fails on a step that names a skill it cannot find.

## Steps

1. **Edit `process/playbooks.toml`.** A scenario has a title, trigger words, a `done_check` question and an ordered list of steps. Each step has a `do` line, and may name a `skill`, `also` skills, and a `before` or `after` anchor that ties it to a step of pstack's own playbook. Keep each anchor text as pstack writes it.

2. **Describe every skill a step names.** Add an entry to `process/skills.toml`: the `role` (Shaper, Architect, Designer, Developer, DevOps, Reviewer or Any role), the `value` (what the reader gets), `how` (what it does, and why that works), `when` (the moment to use it) and an `example` (a prompt the reader can type). Set `slash_only = true` when the skill has `disable-model-invocation: true`, so that the reader knows to type its command. The check fails when a named skill has no entry, an entry has an empty field, or an entry is for a skill that no step names. The [Skills by role](/reference/playbook-skills) page builds from this file.

   A skill that no step names does not need an entry. It must appear under `[covered]` or `[standalone]` in `process/playbooks.toml`.

3. **Claim every new skill.** A skill that no step names must appear under `[covered]` or `[standalone]`, with one line saying why the playbooks do not advertise it.

4. **Regenerate.** From the clone:

   ```sh
   python3 scripts/playbooks.py nudge adapters/pi/nudge-rules.json
   python3 scripts/playbooks.py agents 'template/{% if pstack_plugin and kind in ["app", "cli"] %}.agents{% endif %}/playbooks'
   ```

   The second command matters only when a step with an anchor changed. The docs pages build from the file by themselves.

5. **Check.** `scripts/check.sh` runs `playbooks.py check`. It fails when a generated file differs from its source, so a forgotten step 3 cannot merge.

5. **Make running sessions see it.** After the change merges, copy the nudge rules to the Pi adapter:

   ```sh
   cp adapters/pi/nudge-rules.json ~/.pi/agent/komputa-adapter/nudge-rules.json
   ```

   A running Pi session keeps the rules it loaded when it started, so **restart it** to see the new text. The Claude Code nudge reads the rules from your checkout on each prompt, so it follows a `git pull` with no restart.

## Check it worked

```sh
echo '{"prompt":"start a new app","session_id":"t1"}' | node adapters/pi/nudge-hook.ts
```

The output holds the nudge line with the new skills. Then run `gates/check-live.sh`. It exits 0 when the live copies match the repo.
