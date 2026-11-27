---
extends: [autonomous-run]
when: "Run unattended or overnight: A run with no checkable end and no log moves for hours and finishes nothing you can trust."
---

### Run unattended or overnight, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "State the exit condition as a checkable predicate"
  For large or cross-cutting work, design one auditable run first. Skill: `figure-it-out`.

- **After** "Pick the wake mechanism"
  Run it in a Herdr pane and put the session on the watch, so it is nudged when idle and handed over when its context grows. Skill: `herdr`.

- **After** "Mid-run discoveries that support the goal are yours."
  Take the default on a reversible question and report it as `Default taken:`; stop only for an irreversible step or a call only you can make.
