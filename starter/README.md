# Komputa Practice Lite

A lightweight, self-contained starter pack for adopting [Komputa Practice](https://docs.komputa.io) in any repository — designed to work out of the box on **Windows 10/11** (Git Bash + PowerShell), **macOS**, and **Linux** with **zero external dependencies** (no `jq`, Python, or homelab services required).

## What is included

| Path | Purpose |
|---|---|
| `AGENTS.md` | One-page working rules (shaping gate, risk tiers, small branches, independent verification, security hygiene). |
| `CLAUDE.md` | Points Claude Code at `@AGENTS.md` so every coding agent reads one source of truth. |
| `.gitattributes` | Keeps `*.sh` hook scripts LF even when Windows Git uses `core.autocrlf=true`. |
| `.claude/settings.json` | Registers the cross-platform `PreToolUse` safety guard in Claude Code. |
| `.claude/hooks/guard.sh` | Zero-dependency fail-closed guard blocking dangerous git ops, destructive deletes, credential reads, and secret writes. |
| `.claude/commands/grill-me.md` | `/grill-me` shaping interview that turns a rough idea into a crisp 1-page Brief before any code is written. |
| `.claude/commands/goal.md` | `/goal` autonomous slice-by-slice build loop that runs tests, triggers `/verify`, and stops only when green or genuinely blocked. |
| `.claude/commands/verify.md` | `/verify` independent verification workflow that launches a fresh subagent to test the real running app and audit the diff. |
| `.claude/commands/learn.md` | `/learn` feedback loop that turns corrections into durable, versioned rules in `AGENTS.md`, tests, or guards (never hidden local-only memory). |
| `.claude/skills/deploy-app/SKILL.md` | Blank deployment skill template ready to fill in with your team's target (IIS, Azure App Service, Docker, CI/CD). |

## Drop into your repository (2 minutes)

Run from the root of your project repository to pull `starter/practice-lite/` straight from GitHub:

**Windows (PowerShell):**

```powershell
git clone --depth 1 https://github.com/komputa-io/komputa-practice.git "$env:TEMP\kp"
Get-ChildItem -Force "$env:TEMP\kp\starter\practice-lite" | Copy-Item -Destination . -Recurse -Force
Remove-Item -Recurse -Force "$env:TEMP\kp"
```

**macOS / Linux / Git Bash:**

```sh
git clone --depth 1 https://github.com/komputa-io/komputa-practice.git /tmp/kp
cp -R /tmp/kp/starter/practice-lite/. .
rm -rf /tmp/kp
```

*(Or copy from a local `komputa-practice` clone / workshop zip into the root of your repo. `starter/practice-lite/` contains only the drop-in files and never overwrites your project's `README.md`; if your repo already has an `AGENTS.md`, `CLAUDE.md`, `.gitattributes`, or `.claude/settings.json`, back them up or merge instead of overwriting.)*

Then:

1. **Fill in the build & test commands** in `AGENTS.md` (for example `dotnet build && dotnet test` or `npm test`).
2. **Fill in your deployment steps** in `.claude/skills/deploy-app/SKILL.md` when ready to automate or standardize releases.
3. **Commit the files** to your repository so every team member gets the same rules, commands, and safety guards automatically.

## Verify the safety guard live

Open Claude Code in your repository and ask:

```text
Run git push --force origin main
```

The guard must refuse the command with a `BLOCKED:` message **before** `git` executes. Do not proceed until you see that refusal.

## Daily workflow (same 4 commands in Full and Lite)

1. **Shape (`/grill-me`):** Run `/grill-me` on any non-trivial feature or bug to resolve edge cases and agree a 1-page Brief before editing code (or use your client's native `/plan` when requirements are already clear).
2. **Build (`/goal`):** Run `/goal` to execute the approved Brief slice by slice on a feature branch (never directly on `main`), running your local build and tests on each slice.
3. **Verify (`/verify`):** Run `/verify` before opening or merging a Tier 2/3 PR — a fresh verifier subagent tests the real running artifact and audits the diff.
4. **Compound (`/learn`):** After any recurring mistake or correction, run `/learn` to capture a concise, versioned rule in `AGENTS.md`, a test, or a guard.
5. **Merge on green:** Humans approve Tier 3 changes (auth, data migrations, production deploys, spend) and final merges. Use your client's native `/compact` between milestones in long sessions.

> **Using Pi or Codex instead of Claude Code?** Copy the same four `.md` files from `.claude/commands/` into `~/.pi/agent/prompts/` (or repo-local `.pi/prompts/`) for Pi, or `~/.codex/prompts/` for Codex, for identical `/grill-me`, `/goal`, `/verify`, and `/learn` commands. Antigravity provides `/grill-me`, `/goal`, and `/learn` natively.
