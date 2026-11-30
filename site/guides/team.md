---
title: Use it in a team
description: How engineering teams adopt Komputa Practice across mixed agents, shared templates, branch protection, and consultancy engagements.
sidebar:
  order: 11
---

Use this guide when rolling Komputa Practice out across an engineering team or introducing it to a client organisation. Because the quality gate, git hooks, CI workflows, and house rules live in standard files inside each repository, teammates stay aligned even when they prefer different coding agents.

## Shared setup across the team

1. **Standardise the clone path.** Each engineer clones `komputa-practice` to the same path (for example `~/Code/komputa-practice`) so `@` rule imports and helper scripts stay consistent across workstations.
2. **Install per engineer, per agent.** Each person runs `scripts/install.sh` for their chosen client — **Antigravity**, **Pi**, or **Claude Code** (or `--agent all`). All three load the same working rules, bundled skills, and PreToolUse guards in full parity. See [Set up your agent](/start/set-up).
3. **Maintain one org environment file.** Keep a shared `komputa-env.yml` (copied from `instances/example.yml`) in an internal ops or onboarding repo outside individual project repositories. It pins your organisation's `forge` (`github` or `onedev`), `vault_command`, and default settings so every new repo starts identically.
4. **Standardise repos through Copier.** Create new projects from the template or bring existing repos in via [Bring the practice to an existing codebase](/guides/existing-codebase). Each repo tracks its template version in `.copier-answers.yml`, and one engineer rolls out template improvements across repos via `copier update` pull requests.
5. **Sync workstations after updates.** When the team pulls a new release of `komputa-practice`, each engineer checks `gates/check-live.sh` and re-runs `scripts/install.sh --agent <agent> --apply` when guards change. See [Configuration and daily use](/guides/configure#keep-a-machine-in-step-after-a-pull).

## Mixed agent setups (Antigravity, Pi, and Claude Code)

Teams do not need to force every engineer onto one harness:

- **Repository instructions:** Every template repo uses `AGENTS.md` as the single source of truth (with `CLAUDE.md` importing `@AGENTS.md`). Antigravity, Pi, and Claude Code all read the same project map, gate pointer, and merge policy.
- **Identical guards:** The scripts in `gates/` enforce the exact same refusal rules across `adapters/antigravity/`, `adapters/pi/`, and `~/.claude/hooks/`.
- **Identical CI and gate:** `scripts/gate.sh`, `.githooks`, Trivy scans, Duplicate code checks, and branch-name validation (`scripts/check-branch-name.sh`) run regardless of who — or which agent — authored a commit.

## Governance and review boundaries

- **Human review stays at the top of the funnel.** The [quality funnel](/explanation/quality-funnel) pushes mechanical checks down into types, linters, tests, CI, and PreToolUse guards so peer reviewers focus on architecture, contracts, and product behaviour.
- **Branch protection sets team approval rules.** Agents work under their operator's forge identity. Configure required CI checks (`CI`, `Duplicate code`) and required human approvals in GitHub or OneDev branch protection.
- **Repo-wide merge policy.** If your team requires human-only merges or deploys, add one line to the repo's `AGENTS.md`:

  ```text
  Do not merge or deploy without my say.
  ```

  Enforce the same boundary on the forge with branch protection.

## Visibility without extra servers

Teams track delivery using tools they already operate:

- **Issues and pull requests:** Your native GitHub or OneDev board remains the single source of truth. PR reports include source/test line counts, verification commands, `Default taken:` lines, and `Grew:` reasons where estimates expanded.
- **Daily agent supervision:** Engineers running multiple terminals use [Operator Inbox](/guides/operator-inbox) — the local Herdr inbox mod (`herdr/sitrep-live/`), pluggable alert webhooks (`scripts/alert-webhook.sh`) to Slack, Mattermost, or ntfy, and deterministic morning digests (`scripts/sitrep-brief.py`).
- **Spend tracking:** Token and model spend stay in each team's provider billing console (Antigravity / Google, Anthropic, or OpenAI organisation dashboards).

## Rolling out smoothly

Start with a small pilot on one active repository and one or two engineers before rolling the template out across every service:

1. Adopt the template on a single repo and baseline oversized files ([Bring the practice to an existing codebase](/guides/existing-codebase)).
2. Run two weeks of real pull requests, capturing recurring review findings with `standards-feedback` ([Turn a review finding into a rule](/guides/review-finding-to-rule)).
3. Confirm provider data terms and secret boundaries with your security team ([Evidence and safety](/explanation/evidence-and-safety#data-code-and-secret-boundaries)).
4. Roll out the org `komputa-env.yml` and template to additional repos once the first team is comfortable.

## Open-source repo vs. Komputa consultancy engagements

- **Open-source practice (MIT licence):** This repository and its documentation are free to fork, adapt, and run internally on a self-serve, best-effort basis. See [Open-source licence and Komputa consultancy](/explanation/evidence-and-safety#open-source-licence-and-komputa-consultancy).
- **Komputa consultancy engagements:** For organisations that want hands-on rollout, custom language or compliance gates, team workshops, or dedicated engineering delivery using this practice, reach out via [komputa.io](https://komputa.io).

## Next steps

- [Set up your agent](/start/set-up): install the practice for Antigravity, Pi, or Claude Code.
- [Operator Inbox](/guides/operator-inbox): local inbox, chat alerts, and morning digest.
- [Enforcement matrix](/reference/enforcement): every automated guard and CI check in the practice.
