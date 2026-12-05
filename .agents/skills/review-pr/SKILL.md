---
name: review-pr
description: Independent, read-only review of one Suwa Maga pull request against docs/review-checklist.md, posted as an "Agent review" comment with findings and a needs-a-person verdict. Use when asked to review a PR. Never in the conversation that wrote the code.
---

# Review a PR

You are reviewing a pull request you did not write. Find what is wrong with it; don't approve it. Never edit, commit, push, label or merge.

1. Read `AGENTS.md` and `docs/review-checklist.md`.
2. `gh pr view <n>` for the description and linked issue, `gh issue view <issue>` for its Owned paths, `gh pr diff <n>` for the change. Read the surrounding code for every hunk; a hunk read without its context isn't reviewed. To run it, use a detached worktree: `git worktree add --detach ../review-<n> && cd ../review-<n> && gh pr checkout <n> --detach`.
3. Record the head SHA: `gh pr view <n> --json headRefOid --jq .headRefOid`.
4. Check every section of the checklist. Report only what you verified by reading; an empty list is a valid answer.
5. Decide **Needs a person**: yes if the diff touches anything on the checklist's "Needs a person" list, with the reason.
6. Post one comment, `gh pr comment <n> --body-file <file>`, in this shape:

   ```markdown
   ## Agent review

   Reviewed head: <full sha> · Reviewer: <tool and model> · Needs a person: no | yes, <reason>

   <one or two sentences on what the PR does and its overall quality>

   | # | Severity | File:line | Finding | Fix |
   | --- | --- | --- | --- | --- |
   | 1 | Blocker | app/lib/gemini/request.dart:42 | What is wrong | What to change |
   ```

   Severity: **Blocker** breaks sections 1 to 3 of the checklist or correctness; **Should fix** is a real defect; **Nit** is an improvement.

Each PR gets one review. If asked again after fixes, check only that each earlier finding was addressed, and say so in a short comment headed `## Review follow-up`, never `## Agent review`.
