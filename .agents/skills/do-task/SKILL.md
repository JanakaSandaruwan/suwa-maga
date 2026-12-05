---
name: do-task
description: Build one Suwa Maga task end to end - claim the GitHub issue, work in its own worktree, open the PR, get one independent review, fix the findings, and merge through merge-pr. Use when asked to do, build, implement or pick up a task or issue.
---

# Do a task

## 1. Claim

1. No issue number given: pick the lowest-numbered open issue labelled `task` without `claimed` or `blocked` whose After tasks are closed. Only one of a person's sessions picks this way at a time; parallel sessions get an issue number each.
2. `scripts/claim.sh <n>`. It succeeds again for a task already claimed by you (an orchestrator may have claimed it). If it refuses, pick another; never work around it.
3. Read the issue (`gh issue view <n>`), `AGENTS.md`, and every requirement it cites in `docs/requirements-and-ux.md`.
4. Stop and ask a person if the task depends on an open decision (C9, F4, A1/A2, L8) or contradicts a requirement.

## 2. Build

1. Own worktree, one agent per worktree:
   ```bash
   git fetch origin
   git worktree add ../suwa-maga-<n> -b task/<n>-<slug> origin/main
   ```
2. Change only the Owned paths, plus the shared-file exceptions in `AGENTS.md` (your own dependency lines, your own prefixed ARB keys). Need anything else? Don't edit it: comment on the issue (or file a `proposed` issue) and code against the current interface with a fake.
3. Tests must fail if the behaviour breaks; never weaken a test to pass.
4. Done when the issue's "Done when" list holds and `tools/bundle`, `flutter analyze` and `flutter test` pass (once they exist).
5. **A task with no Owned paths** (a device pass, a review) opens no PR. When its "Done when" list holds, comment the results on the issue, close it, and run `plan-tasks` step 5. Fixes it needs go in `proposed` issues.

## 3. Open the PR

1. `git fetch origin && git rebase origin/main`; re-run the checks. This is the last rebase: after the review, only merge `origin/main` in.
2. `git diff --name-only origin/main...HEAD` lists only Owned paths and shared-file exceptions.
3. Commit with no `Co-Authored-By` or other AI attribution. Push, then `gh pr create --title "[Tnn] <title>" --body-file <file>` using `.github/pull_request_template.md`, with `Closes #<n>` and the AI tools you used (V4).
4. **If an orchestrator briefed you, stop here** and report the PR number and head SHA.

## 4. Review once, fix, merge

1. Get one independent review. Claude Code: launch the `pr-reviewer` agent with the PR number. Antigravity: ask the person to run `/review-pr <n>` in a new conversation, ideally in Claude Code. Never review your own work.
2. Fix every **Blocker** and **Should fix**; fix or defer each **Nit**. To decline a Blocker or Should fix, stop and ask a person.
3. Re-run the checks, commit (`Address review`), push. If `main` moved, `git merge origin/main`; never rebase or force-push after the review. Comment on the PR listing each finding as `fixed in <sha>`, `deferred` or `declined: <reason>`. No second review.
4. Run `merge-pr` for the PR.
