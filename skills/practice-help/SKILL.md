---
name: practice-help
description: "Advise on how to run a piece of work under the Komputa practice: which tier it is, which playbook fits, which skills to use at each step, and which docs page to read. Use when the operator says 'which skill should I use', 'what is the process for this', 'what tier is this', 'how do I run this under the practice', 'where do I start on this project', or asks for advice on how to approach work in a repo. Gives advice and a short next step; it does not do the work. Not for pstack setup (pstack:poteto-help) or for turning review findings into rules (standards-feedback)."
metadata:
  author: "Komputa"
  version: "1.0"
---

# Practice help

Advise on how to run the work. Do not start it. The published docs are the source: they are built from `process/playbooks.toml` and `process/skills.toml`, which a check keeps true.

## 1. Learn the task

Take the task from the operator's words. When it is unclear, ask one question: what should a user be able to do when this is done? Read the repo's `CLAUDE.md` or `AGENTS.md` when there is one, because a repo's own rules win over this advice.

## 2. Find the guidance

Search the `komputa-docs` MCP server when it is connected. Otherwise read `https://docs.komputa.io/llms.txt` and the pages below.

| Need | Page |
|---|---|
| The playbook for this kind of work | `/guides/playbooks` (new app, new feature, bug fix, UI change, new function, refactor, investigation, unattended, delivery, correction, resume) |
| Which skill to use, for what | `/reference/playbook-skills` |
| A repo that already exists | `/guides/existing-codebase` |
| Judge or rescue a codebase that agents wrote; find the defence for a known AI code weakness | `/explanation/ai-code-generation-weaknesses` |
| Large or overnight work | `/guides/large-work`, `/guides/overnight` |
| The roles | `/explanation/roles` |
| The rules | `rules/working-rules.md` in the practice repo |

## 3. Give the advice

Reply in this order. Keep it short.

1. **Tier and why.** Tier 1: a fix, a rename, docs, a refactor, or no new behaviour a user sees. Tier 2: new or changed behaviour a user sees. Tier 3: security, money, data that cannot be restored, private content, or a service other people rely on. Use the lowest tier that fits.
2. **The playbook** by name, with its page.
3. **The skills**, in the order of the playbook's steps, one line each on why. Name only skills that are installed; check the list in your session.
4. **The process size.** Tier 1: the session alone, with the tests and one real run. Tier 2: a short plan, one owner, one verifier. Tier 3: add one adversarial review by another model.
5. **What the operator decides**, and the first command or prompt to type.

Say `Default taken:` for any guess about the work.

## 4. Check what is already there

Before you advise a new rule or skill, look for a check that already holds it (`rules/working-rules.md`, "What holds it"). A mistake that keeps coming back goes to `pstack:correct`, and a gap in the rules goes to `standards-feedback`.
