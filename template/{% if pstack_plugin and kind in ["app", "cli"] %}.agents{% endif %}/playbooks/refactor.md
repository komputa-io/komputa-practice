---
extends: [refactoring]
when: "Refactor: A refactor that silently changes behaviour is an unverified feature change."
---

### Refactor, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Name the target shape."
  Verify the target structure against the house architecture rules. Skill: `house-architecture`.

- **After** "Pin the behavior contract first."
  Check callers and run the full affected suite after moving code.
