---
extends: [session-pickup]
when: "Resume earlier work or get a briefing: Starting without reading active sessions, live git state, open PRs, and alerts repeats work or misses blockers."
---

### Resume earlier work or get a briefing, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "Read the project checkpoint first"
  Run the `briefing` skill (`scripts/sitrep-brief.py`, active sessions/conversations, Herdr panes, open PRs, and alerts) before starting. Skill: `briefing`.
