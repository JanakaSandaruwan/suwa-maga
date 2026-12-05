---
name: merge-pr
description: Check the merge gate for a Suwa Maga pull request and squash-merge it if every condition holds; otherwise say exactly what blocks it. Use when asked to merge or ship a PR, or at the end of do-task.
---

# Merge a PR

## Gate

Merge only when all of these hold. If one fails, don't merge: say which.

1. The PR closes one open `task` issue and changes only its Owned paths plus the shared-file exceptions in `AGENTS.md`, or is labelled `contract-change`.
2. It has exactly one `## Agent review` comment, and its Reviewer field names a session other than the author's. GitHub can't prove that; trust the field, and treat a missing field as no review. Note its "Reviewed head" SHA.
3. Every Blocker and Should fix is answered `fixed in <sha>` in the author's reply. Anything declined needs a person's decision, quoted on the PR.
4. The head is the reviewed SHA plus only fix commits and merges of `main`: `git log --oneline <reviewed>..origin/<branch>`. If the reviewed SHA isn't an ancestor of the head (a rebase or force-push after review), the gate fails; ask a person.
5. Checks pass at the final head: `tools/bundle`, `flutter analyze`, `flutter test`, run in a detached worktree of that head, plus Cloud Build if it reports a status.
6. "Needs a person" is no, or a person told you in this conversation to merge this PR. Then post a comment quoting them with the date before merging. Otherwise add the `needs-human-review` label, leave it open, and tell the person why.
7. `gh pr view <n> --json mergeable,mergeStateStatus` says it's mergeable. Never force-push, never `--admin`.

## Merge

1. `gh pr merge <n> --squash --delete-branch --match-head-commit <final head> --subject "<PR title> (#<n>)" --body-file <file>`. The body is two or three lines on the change, the AI tools used (from the PR description), and any deferred nits. Always pass `--subject` and `--body-file`: GitHub's default squash message can add `Co-authored-by` trailers.
2. Remove `claimed` from the issue if it is still open; `Closes #<n>` closes it.
3. Remove `blocked` from tasks that only waited on this one, as `plan-tasks` step 5 says.
4. `gh pr list --state open` and tell the authors of PRs that now conflict to `git merge origin/main` into their branch. Never ask for a rebase of a reviewed PR.
5. Report: PR link, merged SHA, deferred nits, and anything left for a person.
