---
title: The six roles
description: How Komputa Practice divides software delivery into six distinct roles and why an independent verifier checks every user-facing change.
sidebar:
  order: 2
---

Mature engineering teams separate scoping, architecture, design, implementation, operations, and review because each role optimizes for a different failure mode. Komputa Practice preserves those boundaries when working with AI coding agents.

One lead session wears five roles in turn — **Shaper**, **Architect**, **Designer**, **Developer**, and **DevOps** — guided by the active [playbook](/guides/playbooks). A separate agent always plays the sixth role, **Reviewer**, so the author never grades its own work.

<img class="figure-light" src="/figures/roles.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">

## Why an independent agent reviews

An agent that wrote a change reads its own diff through the assumptions it just made. A fresh verifier subagent starts without author bias, executes acceptance checks against the real built artifact, and inspects the diff critically. On high-risk Tier 3 slices, we also run an adversarial security/correctness pass using a separate model family where available.

Note on terminology: when running parallel terminal workers in Herdr (`owner`, `implementer`, `fixer`, `reviewer`), this site calls those **worker templates** so the word **role** stays reserved for the six engineering jobs below.

## The six roles

See [Skills by role](/reference/playbook-skills) for every skill mapped to these roles.

### Shaper

- **Job:** Prevent diving into code on an unbaked idea — challenge assumptions, cut non-goals, and lock concrete acceptance checks before any file is edited.
- **Hands on:** A 1-page Brief/Plan Artifact (`RequestFeedback: true`, or `docs/brief.md`) naming goal, non-goals, data/tenant profile, risk tier, PR slices, and acceptance criteria.
- **Engineer decides:** Whether the feature is worth building, what gets cut from v1, and explicit go-ahead before build starts.
- **Tools & skills:** `/grill-me`, native `/plan`, [`practice-help`](/reference/skills#practice-help).

### Architect

- **Job:** Choose durable boundaries — domain types, vertical slices, tenant/user isolation, and error contracts — that keep future changes small.
- **Hands on:** Architecture decisions (`AGENTS.md` / ADRs) and slice boundaries before code is written.
- **Engineer decides:** Profile decisions (single vs. multi-tenant, public vs. internal API, irreversible migrations).
- **Tools & skills:** [`house-architecture`](/reference/playbook-skills#house-architecture).

### Designer

- **Job:** Shape user-facing screens, visual tokens, states, and responsive behaviour so interfaces feel intentional without carrying global design-skill bloat.
- **Hands on:** Visual direction and reusable `DESIGN.md` via Google Stitch (`stitch` MCP) or a focused HTML prototype, plus verified desktop (1440 px) and mobile (390 px) browser checks.
- **Engineer decides:** Product taste, brand alignment, and trade-offs between visual options.
- **Tools & skills:** Google Stitch MCP (`stitch`), headless browser verification (`agent-browser`), and optional per-repo skills in `.agents/skills/` for specialized illustration kits.

### Developer

- **Job:** Implement one pull request slice at a time with clean domain types and risk-proportionate tests.
- **Hands on:** A passing local gate (`scripts/gate.sh --full`), clean git history, and a concise verification report.
- **Engineer decides:** Nothing during routine execution once the plan is approved; intervenes only on escalations or review.
- **Tools & skills:** `/goal`, [`house-python`](/reference/playbook-skills#house-python), [`house-typescript`](/reference/playbook-skills#house-typescript), [`house-dotnet`](/reference/playbook-skills#house-dotnet), [`house-shell`](/reference/playbook-skills#house-shell).

### DevOps

- **Job:** Build reproducible CI/CD pipelines, pinned toolchains, security scans, telemetry, and safe rollbacks.
- **Hands on:** Immutable pins, short-lived credentials, health checks, and verified deploy/rollback paths.
- **Engineer decides:** Hosting target, production access, and go-live timing.
- **Tools & skills:** [`house-delivery`](/reference/playbook-skills#house-delivery), [`house-otel`](/reference/playbook-skills#house-otel), [`house-shell`](/reference/playbook-skills#house-shell).

### Reviewer

- **Job:** Independently execute acceptance checks against the real software, inspect the diff, and try to break the change.
- **Hands on:** Pass/fail evidence per acceptance criterion with exact commands and outputs.
- **Engineer decides:** Final sign-off on high-risk findings and trade-offs.
- **Risk sizing:** Tier 1 changes (docs, isolated refactors, trivial fixes) rely on the gate plus author/lead verification. Tier 2 changes require an independent verifier subagent (`/verify` in Claude Code / Pi, or `invoke_subagent` in Antigravity). Tier 3 changes (security, billing, auth, irreversible data) add an adversarial review pass.
- **Tools & skills:** `/verify`, `/learn`, [`standards-feedback`](/reference/playbook-skills#standards-feedback).

## Cross-cutting skills

Cross-cutting skills — such as [`briefing`](/reference/playbook-skills#briefing) for on-demand status briefings across sessions and repos, [`herdr`](/reference/playbook-skills#herdr) for visible parallel workers, [`practice-help`](/reference/skills#practice-help) for tier/playbook selection, and [`standards-feedback`](/reference/playbook-skills#standards-feedback) for turning review findings into permanent rules — support every role.

## Next

- [Evidence and safety](/explanation/evidence-and-safety)
- [The life of a program](/explanation/life-of-a-program)
