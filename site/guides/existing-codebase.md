---
title: Bring the practice to an existing codebase
description: Add the project template to a repo that already exists, review what it adds, and get its gate green.
sidebar:
  order: 3
---

Use this guide to adopt the practice in a repository you already own. The project template adds the quality gate (`scripts/gate.sh`), `.githooks`, lint and CI configuration, and a seeded `AGENTS.md` (with `CLAUDE.md` importing `@AGENTS.md`). It preserves every file you already own.

The core migration is six steps: run the template, review what it added, run the gate (and optional duplication baseline), fold old checks into `scripts/gate.local.sh`, record large files, and open a pull request. Optional scheduled jobs follow after the gate is green.

## Before you start

- The practice is installed for your agent. See [Set up your agent](/start/set-up) or the [Quickstart](/start/quickstart).
- You have `uv` and a clean working tree on a new branch (for example `chore/adopt-komputa-practice`).
- You have an [environment file](/reference/terms#e): copy `instances/example.yml` outside any repo and fill in `vault_command` and `forge` (`github` or `onedev`). The secret command is only named in messages; with no password manager, any short word works.

## Try it first, with no risk

- Work on a throwaway clone or a new branch. The template adds untracked files and does not overwrite your existing seeded files until you commit and merge.
- `scripts/gate.sh --full` only reports. It modifies nothing, and your existing CI keeps running until you merge the pull request that replaces it.
- PreToolUse guards are global to your user config across every repo. They refuse a short list of irreversible actions such as unpinned force pushes or writing secrets to files. See [Guards](/reference/guards) and [Remove the practice](/guides/configure#remove-the-practice).
- `scripts/gate.sh` is intentionally the single gate: two separate check scripts drift apart. Step 4 moves your existing checks into `scripts/gate.local.sh` so nothing is lost.

## Steps

1. **Run the template in the repo.**

   ```sh
   uvx --exclude-newer "7 days" copier copy --trust --data-file ~/komputa-env.yml \
     https://github.com/komputa-io/komputa-practice.git .
   ```

   `--trust` lets Copier run the setup commands in `copier.yml` ([what they do](#what---trust-runs)). Copier asks about the project's kind, languages, and tenant/user counts now and later. The tenant and user questions have no default because the architecture rules depend on those decisions.

2. **Review what it added.** The template writes new files to your working tree. Seeded files you already own — such as `README.md`, `AGENTS.md`, `CLAUDE.md`, `pyproject.toml`, `package.json`, or `.prettierignore` — are left untouched. Inspect the tree before committing:

   ```sh
   git status --short
   ```

3. **Run the full gate and assess existing code health.**

   ```sh
   scripts/gate.sh --full
   ```

   On an existing repo, the first run typically highlights gaps and prints the exact remedy for each. For example:

   ```text
   gate: python: pytest collected no tests
   gate: check.sh is a second gate script; fold its checks into scripts/gate.local.sh and remove it
   ```

   If you are evaluating an AI-generated codebase to decide whether to refactor or rebuild it, now that the template has created `scripts/deslop-pr.sh`, run `scripts/deslop-pr.sh --full` alongside the gate and compare the findings against [Common AI code generation weaknesses](/explanation/ai-code-generation-weaknesses).

4. **Fold your old checks into the gate.** Move each check from any existing script into `scripts/gate.local.sh`, which `scripts/gate.sh` calls with `fast` or `full`. Remove the old gate script and redundant CI steps. `scripts/gate.md` in your repo documents the contract and gives an example.

5. **Record existing large files.** `scripts/gate.sh --fast` warns on staged source files over about 5,000 tokens (docs, HTML, and CSS are excluded) and asks for a high-priority refactor issue. Baseline files that are already over the cap so the gate alerts only if they grow further, then open a refactor issue for each baselined file:

   ```sh
   scripts/gate.sh --size-baseline
   ```

6. **Open a pull request** with the template files, folded checks, and CI configuration. Merge when the gate passes on the head commit. The template seeds a working CI file for GitHub or OneDev automatically; see [Optional jobs](#optional-jobs) for scheduled scans and tokens.

## Check it worked

- `scripts/gate.sh --full` ends with `gate: every check passed`.
- `.copier-answers.yml` is committed and records the template version and answers.

## Undo the template

Before merging, the template's additions live only on your branch:

1. List added files: `git status --short`.
2. Remove the untracked files listed, then switch back and delete the branch: `git switch main && git branch -D <branch>`.
3. Reset the hooks path if it was changed: `git config --unset core.hooksPath`.

After merging, revert the merge commit like any other change: see [Safe merges and clean rollbacks](/explanation/evidence-and-safety#safe-merges-and-clean-rollbacks).

## Stop automatic merges and deploys

To require explicit approval before any agent merges or deploys in this repo, add one line to the repo's `AGENTS.md` (which `CLAUDE.md` imports via `@AGENTS.md`):

```text
Do not merge or deploy without my say.
```

## Keep it current

When a new template release ships, update from inside the project repo:

```sh
uvx --exclude-newer "7 days" copier update --data-file ~/komputa-env.yml
```

`copier update` merges template updates into managed files (including the gate and CI config) while leaving your seeded files alone.

## What `--trust` runs

`--trust` allows Copier to run the `_tasks` in `copier.yml`. On first copy they:

- Run `git init` if the directory is not already a git repository.
- Set `core.hooksPath` to `.githooks` (leaving an existing custom hooks path untouched).
- Append a pointer to `scripts/gate.md` to `AGENTS.md` (or legacy `CLAUDE.md` if `AGENTS.md` does not exist) when no pointer is present.
- Create `.secrets.baseline` for `detect-secrets` if absent.
- Run `uv lock` (Python) or `npm install` (TypeScript) only when the manifest file was newly seeded by the template.

## What to watch for

- **Multi-language repos.** The template supports `python_dir`, `rust_dir`, `dotnet_dir`, and `node_dir`, splitting CI across toolchain images when needed. Test the combined gate locally before enabling branch protection.
- **Large legacy codebases.** Baseline oversized files in step 5 and pay down lint violations module by module rather than disabling strict rules globally.
- **Other assistants.** The gate (`scripts/gate.sh`), `.githooks`, and `AGENTS.md` are plain scripts and Markdown, so they apply regardless of which editor or coding assistant writes a commit.

## Optional jobs

Everything below is optional. Steps 1–6 give you a working gate and PR CI without any extra secrets. Configure these when you want duplicate-code PR comments, nightly scans, weekly dependency refreshes, or periodic security reviews.

### The CI file

The template seeds `.onedev-buildspec.yml` on OneDev or `.github/workflows/gate.yml` (plus companion workflows) on GitHub. Every branch trigger uses your `default_branch` answer (`main` by default).

On OneDev, set job secrets from your shell without writing them to files:

```sh
<secret command> <item> | odev secret set NAME --branches <default branch>
```

| Job secret | Job that reads it | When it is needed |
|---|---|---|
| `ONEDEV_COMMENT_TOKEN` | Duplicate code | Always. Set with `--branches '**'` so PR builds can read it. Use a comment-only account |
| `ONEDEV_ISSUES_TOKEN` | Deslop nightly, Secret scan nightly | Always. Account allowed to open issues |
| `ONEDEV_USER`, `ONEDEV_TOKEN` | Update dependencies, Merge dependency update | Always. Account that can push branches, open PRs, and trigger CI |
| `ONEDEV_TOKEN` | CI on main | Only when `trust_green_ci` is enabled; read-only build access on the default branch |
| `PKG_USER`, `PKG_TOKEN` | CI, CI on main, Update dependencies | Only with a private Python package index (read-only account) |
| `NUGET_USER`, `NUGET_TOKEN` | CI, CI on main, Update dependencies | Only with a private NuGet feed (read-only account) |
| `SECURITY_LLM_KEY`, `SECURITY_LLM_BASE` | Security review | Only when `security_review` is enabled. Default branch only: Anthropic API key and `https://api.anthropic.com` (Strix requires a priced Anthropic endpoint so its `--budget` cap holds) |

On GitHub, the weekly dependency refresh (`update-deps.yml`) opens its pull request from the `update-deps` environment using `DEPS_PR_TOKEN`: a fine-grained personal access token with **Contents** and **Pull requests** read and write on that repo (never Workflows write). Using a fine-grained token triggers the PR's own gate checks. Set it with `scripts/set-deps-pr-token.sh --apply owner/repo`, and turn on the repository setting **Allow auto-merge**.

The CI pipeline includes three security scans (detailed in the `house-delivery` [skill](/reference/skills)):

| Scan | When it runs | What it finds |
|---|---|---|
| Trivy (in `scripts/gate.sh`) | Every pull request | Known vulnerabilities in Python, TypeScript, and .NET lock files (Rust uses `cargo deny`) |
| TruffleHog (`Secret scan nightly`) | Nightly on the default branch | Verified live secrets anywhere in git history; files high-priority issues without printing the secret |
| `Security review` (Strix + security-audit skill) | Manually and monthly on the default branch | Deep code-level flaws filed via `scripts/security-issues.sh` |

The `Security review` job requires an isolated scan host because Strix uses the Docker socket and holds an LLM key: a self-hosted GitHub runner labelled `self-hosted, security` (private repos only) or a OneDev executor named `security`. Scope `SECURITY_LLM_KEY` and `SECURITY_LLM_BASE` (`https://api.anthropic.com`) strictly to the default branch — in a GitHub `security-review` environment restricted to `main` (not repository secrets), or on OneDev with `--branches main`.

## Next steps

- [Build a change](/guides/build-a-change): your first pull request with the practice.
- [How it fits](/explanation/how-it-fits): what belongs in the practice, in a project repo, and in your environment.
- [Enforcement matrix](/reference/enforcement): every automated check behind the working rules.
