---
extends: [bug-fix]
when: "Fix a bug: Fixing a symptom hides the root cause and lets the defect return."
---

### Fix a bug, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Stage the commits so the failing repro lands before the fix"
  When a user hit it or it carries High risk, add one focused regression test that fails before the fix and passes after.

- **After** "Plan the fix."
  Fix the root cause, not just the single input.
