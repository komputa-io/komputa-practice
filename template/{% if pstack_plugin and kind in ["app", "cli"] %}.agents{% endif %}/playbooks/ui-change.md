---
extends: [visual-parity]
when: "Change a screen: A difference from an agreed board is a decision for the operator, and an unchecked screen drifts."
---

### Change a screen, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "Establish the baseline first"
  Find the board for the screen. Any difference from it needs the operator's yes.

- **Before** "Establish the baseline first"
  For a new or reworked screen, review the design with several independent passes before you build. Skill: `design-review`.

- **After** "Migrate one component at a time."
  Build the screen to the board with the house rules for the language. Skill: `house-typescript`.

- **After** "Verify each component against its baseline via image diff"
  Run the app headless, take a full-page screenshot at 1440 px and list each difference from the board. Skill: `agent-browser`, `mobile-native`.
