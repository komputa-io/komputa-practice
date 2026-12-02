# Engineering Working Rules (Komputa Practice Lite)

These rules govern AI coding agent sessions in this repository. Engineers set direction, architecture, and risk appetite; agents execute inside deterministic guards and prove their work against the real application.

## 1. Repository commands

Update these commands to match this project before starting work:

- **Build:** `dotnet build` *(replace with your build command)*
- **Test:** `dotnet test` *(replace with your test command)*
- **Run locally:** `dotnet run` *(replace with your local run command)*

## 2. The four-step workflow (`/grill-me` → `/goal` → `/verify` → `/learn`)

Never code an unbaked idea. Follow the same four commands across every session:

1. **Shape (`/grill-me`):** Interview the engineer one question at a time until scope, edge cases, data model, auth, and deployment are clear, then write a **1-page Brief** (Goal, Non-goals, Risk tier, Vertical slices, Concrete acceptance checks) and wait for explicit approval. (Use your client's native `/plan` if requirements are already crisp.)
2. **Build (`/goal`):** Execute the approved Brief slice by slice on a feature branch, running build/test commands as you go without stopping early unless blocked or facing an irreversible action.
3. **Verify (`/verify`):** Launch a fresh independent verifier subagent for every Tier 2/3 change before opening or merging a PR.
4. **Compound (`/learn`):** Turn recurring corrections into durable, versioned rules in `AGENTS.md`, tests, or guards — never leave lasting workflow rules only in local auto-memory.

## 3. Risk tiers

State the risk tier before starting work:

| Tier | Scope | Required checks |
|---|---|---|
| **Tier 1** | Docs, formatting, small isolated fix, single-file helper | Local build + tests pass; self-review diff. |
| **Tier 2** | New feature, bug fix changing behaviour, UI/API/schema change | Brief approved first + local build/tests + independent `/verify` subagent run against the real app. |
| **Tier 3** | Auth/RBAC, destructive data migration, billing/money, production deploy, security controls | Everything in Tier 2 + explicit human sign-off before execution or merge. |

## 4. Branches, slices, and pull requests

- Always work on a dedicated branch (e.g. `feat/<short-slug>` or `fix/<short-slug>`). Never push directly to `main` or `master`.
- Keep changes small and vertical: one cohesive slice per pull request.
- Never rewrite shared history (`git push --force`, `git reset --hard`) or bypass hooks (`--no-verify`).
- Every pull request description states: **Why**, **What changed**, **How it was tested**, and **Verification verdict**.

## 5. Independent verification (`/verify`)

For every Tier 2 and Tier 3 change, never self-certify in the same context that wrote the code. Run `/verify` so a fresh subagent:

- Checks the diff against the Brief and acceptance criteria.
- Runs the real build, test suite, and running application (UI or API endpoints).
- Reports `PASS` or `FAIL` with exact `file:line` findings. Fix every blocking issue and re-verify until `PASS`.

## 6. Security and secrets

- Never read, print, or commit credentials, API keys, `.env` files, `appsettings.Secrets.json`, `.pfx`/`.key`/`.pem` certificates, or real connection strings.
- Use `dotnet user-secrets`, environment variables, or your team's secret store (Azure Key Vault, etc.) at runtime, and commit only `.env.example` / placeholder configs.
- Never disable or work around `.claude/hooks/guard.sh`. If a guard blocks a legitimate action, stop and ask the engineer to review or run it manually.
- Treat external input, URLs, and uploaded files as untrusted; validate at boundaries and parameterize all database queries.

## 7. Production and irreversible actions

Never deploy to production, drop databases/tables, delete cloud resources, or send external emails/messages without explicit engineer approval immediately before the action. Use `.claude/skills/deploy-app/SKILL.md` for documented deployment steps.
