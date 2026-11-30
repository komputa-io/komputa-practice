---
extends: [visual-parity]
when: "Change a screen: Unchecked screens drift from the design and break on mobile or alternate viewports."
---

### Change a screen, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "Establish the baseline first"
  Locate the target design, Google Stitch `DESIGN.md`, or baseline screenshot; any intentional deviation needs operator sign-off.

- **After** "Migrate one component at a time."
  Build the screen using the TypeScript/React house rules. Skill: `house-typescript`.

- **After** "Verify each component against its baseline via image diff"
  Render the live app headless (for example via `agent-browser`), inspect desktop (1440 px) and mobile (390 px) screenshots, and list any remaining differences.
