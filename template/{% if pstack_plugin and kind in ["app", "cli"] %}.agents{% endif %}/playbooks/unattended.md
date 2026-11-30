---
extends: [autonomous-run]
when: "Run unattended or overnight: An unattended run without a concrete exit check and decision log burns hours without producing trustworthy output."
---

### Run unattended or overnight, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Pick the wake mechanism"
  For multi-worker terminal builds you want to watch live, run in Herdr panes with `herdr` worker templates and the Operator Inbox mod. Skill: `herdr`.

- **After** "Mid-run discoveries that support the goal are yours."
  Take sensible defaults on reversible questions and flag each as `Default taken:`; stop only on irreversible actions or operator-only decisions.
