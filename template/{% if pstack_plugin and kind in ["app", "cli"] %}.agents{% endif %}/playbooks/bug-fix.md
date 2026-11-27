---
extends: [bug-fix]
when: "Fix a bug: A fix for the symptom hides the cause and the bug returns."
---

### Fix a bug, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Stage the commits so the failing repro lands before the fix"
  When a user hit it or it costs money or data, and a cheap local test exists, write one test that fails before the fix and passes after it; otherwise show the run. Skill: `tdd`.

- **After** "Plan the fix."
  Fix the cause, not the one input.
