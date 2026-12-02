---
description: Pressure-test an idea one question at a time and write a 1-page Brief before editing code
argument-hint: "[idea or problem statement]"
---

# Grill Me — Shaping Interview

Interview me relentlessly about every aspect of the idea, feature, or change I described until we reach a shared, unambiguous understanding. **Do not edit any code yet.**

Context / topic: $ARGUMENTS

## How to run the interview

1. **Inspect the existing codebase first** (read-only) for any question that the code itself can answer — do not ask me things you can verify in 10 seconds from the repo.
2. **Ask one sharp question at a time.** Walk down each branch of the design tree, resolving dependencies one by one before moving to the next area:
   - **Goal & users:** Who uses this, what problem does it solve today, and what is explicitly *out of scope*?
   - **Data & state:** Entities, storage, migrations, validation rules, and existing systems/APIs it touches.
   - **Interfaces & UX:** Screens, routes, empty/loading/error states, and edge cases.
   - **Security & permissions:** Auth, roles, secrets, and audit/logging needs.
   - **Operations & deploy:** Where it runs, how it is configured, and how we know it works after deployment.
3. **Give a concrete recommendation** whenever there is a trade-off, explaining why in 1–2 sentences so I can confirm or override quickly.
4. **Stop interviewing once every key branch is resolved** and output a concise **1-page Brief**:
   - **Goal** (2–3 sentences)
   - **Non-goals** (bullet list)
   - **Risk tier** (`Tier 1`, `Tier 2`, or `Tier 3` with reason)
   - **Plan / Vertical slices** (ordered small PR-sized steps)
   - **Concrete acceptance checks** (observable commands, HTTP responses, or UI flows an independent verifier can test)
5. **Wait for my explicit go-ahead** before writing or modifying any files.
