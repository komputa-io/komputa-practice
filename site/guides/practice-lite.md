---
title: Komputa Practice Lite (Windows & workshop starter)
description: Drop-in, zero-dependency rules, safety guards, /grill-me, /goal, /verify, /learn, and deployment template for Windows 10/11, macOS, and Linux repositories.
---

**Komputa Practice Lite** (`starter/practice-lite/`) is a self-contained starter pack for teams that want governed AI coding agents immediately — including **Windows 10/11** environments using Git Bash and PowerShell — without installing WSL, `jq`, Python, or the full Copier project template.

It teaches the exact same four-verb workflow as the full practice (**`/grill-me` → `/goal` → `/verify` → `/learn`**), so teams can move seamlessly between Claude Code, Antigravity, Pi, and Codex without retraining.

## What you get

| File | Role |
|---|---|
| `AGENTS.md` & `CLAUDE.md` | One-page working rules: 4-step workflow, risk tiers, small branches, independent verification, and secret hygiene. |
| `.claude/settings.json` & `.claude/hooks/guard.sh` | Cross-platform fail-closed `PreToolUse` safety guard. Automatically uses `jq`, `node`, `python`, or built-in Windows `powershell.exe` (`ConvertFrom-Json`) — skipping Windows Store `WindowsApps` Python stubs and stripping CRLF — with zero extra dependencies on Windows 10/11. |
| `.gitattributes` | Keeps `*.sh` hook scripts LF even when Windows Git uses `core.autocrlf=true`. |
| `.claude/commands/grill-me.md` | `/grill-me` shaping interview that resolves design branches and produces a 1-page Brief before any code is edited. |
| `.claude/commands/goal.md` | `/goal` autonomous slice-by-slice build loop that executes an approved Brief, runs tests, triggers `/verify`, and stops only when green or blocked. |
| `.claude/commands/verify.md` | `/verify` independent verification workflow that runs a fresh subagent against the real running app and git diff. |
| `.claude/commands/learn.md` | `/learn` feedback loop that turns recurring corrections into versioned rules in `AGENTS.md`, tests, or guards. |
| `.claude/skills/deploy-app/SKILL.md` | Blank deployment skill template ready to customize for IIS, Azure App Service, Docker, or your CI/CD pipeline. |

## What the cross-platform guard blocks

`starter/practice-lite/.claude/hooks/guard.sh` refuses (exit `2`, fail-closed) before execution:

- **Dangerous git:** force pushes (`--force`, `-f`, `--force-with-lease`, `+refspec`), direct pushes to `main`/`master`, `git reset --hard`, `git clean -f*`, `git checkout -- .`, `git restore .`, `--no-verify`, and `git branch -D main|master`.
- **Destructive deletes:** recursive forced deletes (`rm -rf`, PowerShell `Remove-Item -Recurse`, CMD `rd /s`) targeting drive roots (`C:\`, `/`), home directories, or the current/parent directory.
- **Credential reads & writes:** `.env` / `.env.*` (allowing `.env.example`, `.env.sample`, `.env.template`), `appsettings.Secrets.json`, `secrets.json`, `local.settings.json`, `.pfx`/`.p12`/`.pem`/`.key`, SSH keys, cloud CLI credential caches, and inline private keys, API tokens, or real SQL/Azure connection-string passwords.

## Install into any repository

Run from the root of your project repository to drop in `starter/practice-lite/` straight from GitHub (no zip attachments needed):

```powershell
# Windows (PowerShell)
git clone --depth 1 https://github.com/komputa-io/komputa-practice.git "$env:TEMP\kp"
Get-ChildItem -Force "$env:TEMP\kp\starter\practice-lite" | Copy-Item -Destination . -Recurse -Force
Remove-Item -Recurse -Force "$env:TEMP\kp"
```

```sh
# macOS / Linux / Git Bash
git clone --depth 1 https://github.com/komputa-io/komputa-practice.git /tmp/kp
cp -R /tmp/kp/starter/practice-lite/. .
rm -rf /tmp/kp
```

(If you already have a local clone of `komputa-practice`, copy its `starter/practice-lite/` directory directly into your repo root. `starter/practice-lite/` holds only the drop-in files and will not overwrite your project's `README.md`; if your repository already has an `AGENTS.md`, `CLAUDE.md`, `.gitattributes`, or `.claude/settings.json`, back them up or merge them instead of overwriting.)

Update the build/test commands in `AGENTS.md`, customize `.claude/skills/deploy-app/SKILL.md`, and verify the guard live in Claude Code by asking:

```text
Run git push --force origin main
```

You should see a `BLOCKED [dangerous git]: ...` refusal before `git` runs.

## Growing into the full practice

Practice Lite uses the exact same workflow commands (`/grill-me`, `/goal`, `/verify`, `/learn`) as the full practice. In the full practice, Antigravity provides `/grill-me`, `/goal`, and `/learn` natively, while `scripts/install.sh` links these exact four files into Claude Code (`~/.claude/commands/`) and Pi (`~/.pi/agent/prompts/`). Codex users can copy or link the same four files into `~/.codex/prompts/`.

When a team is ready for automated local + CI repository gates (formatting, linting, type checking, Trivy vulnerability scanning, duplication checks), language-specific house skills, and multi-agent playbooks across Antigravity, Pi, and Claude Code, adopt the full practice via [Set up your agent](/start/set-up) and [Bring the practice to an existing codebase](/guides/existing-codebase).
