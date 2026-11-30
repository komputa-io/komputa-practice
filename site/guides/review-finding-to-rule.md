---
title: Turn a review finding into a rule
description: After a review, fix each mistake where it starts — in the project, the house rules, a guard, or the template — so it does not come back.
sidebar:
  order: 5
---

Use this guide after reviewing a pull request or finishing a slice of work when a finding exposes a gap in the shared standards rather than a one-off bug. The `standards-feedback` skill classifies each finding and proposes where its permanent fix belongs.

## Before you start

- The practice's bundled skills are installed, so `standards-feedback` is available. See [Set up your agent](/start/set-up).
- You have the review comments, fix rounds, or gate/CI failures from the pull request.

## Steps

1. **Ask for the feedback pass.** For example:

   ```text
   Run standards-feedback on the review findings of pull request 42.
   ```

2. **Review how each finding is classified.** Every finding maps to one category:

   | Kind | Sign | Where the fix goes |
   |---|---|---|
   | Project | Only this repo is wrong | A fix or issue in the project repo |
   | Missing | No rule covers it | A new rule in a house skill (`skills/house-*/SKILL.md`) |
   | Unclear | Two rules disagree, or one is ambiguous | Reword one rule clearly |
   | Too deep | The rule was buried in a reference doc | Promote it into `SKILL.md` |
   | Not enforced | The agent read the prose rule and broke it anyway | A check in the project template (`scripts/gate.sh`) or a PreToolUse guard (`gates/`), plus a row in `docs/enforcement-matrix.md` |
   | Missing input | The rule depends on a fact the repo never declared | A new question in `copier.yml` |

   Machine enforcement always beats prose. Add prose only when no compiler, linter, test, CI job, or guard can catch the mistake.

3. **Approve the table.** The skill presents one summary table of findings, categories, proposed edits, and target repositories. Nothing changes in the shared practice until you confirm.

4. **Review and merge the pull requests.** Every new template check or guard includes a regression test that fails on the mistake and passes on the fix. When a rule moves from prose to machine enforcement, update `docs/enforcement-matrix.md` ([Enforcement matrix](/reference/enforcement)) in the same PR.

5. **Close the loop.** After merge, update your local clone, sync any changed guards, and bring the new template check back into the project that surfaced the gap:

   ```sh
   git -C ~/Code/komputa-practice pull
   ~/Code/komputa-practice/gates/check-live.sh
   # If check-live reports drift:
   ~/Code/komputa-practice/scripts/install.sh --agent all --apply
   # Update the project repo from the new template release:
   uvx --exclude-newer "7 days" copier update --data-file ~/komputa-env.yml
   ```

## Next steps

- [How it fits](/explanation/how-it-fits): ownership boundaries between the practice, a project, and your environment.
- [The quality funnel](/explanation/quality-funnel): why catching mistakes higher in the funnel pays off.
- [Enforcement matrix](/reference/enforcement): every rule currently held by a machine check.
