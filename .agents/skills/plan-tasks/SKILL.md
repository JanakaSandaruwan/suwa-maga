---
name: plan-tasks
description: Create GitHub task issues for Suwa Maga from the task table in docs/workflow.md, and triage issues labelled proposed. Use when asked to plan, create or split tasks, fill the backlog, or when no ready task is left.
---

# Plan tasks

You create the work other agents pick up. You write no product code.

1. Read `AGENTS.md`, `docs/workflow.md` and the requirements each task cites.
2. List what exists: `gh issue list --state all --label task --limit 200 --json number,title,state,labels`. Never create a second issue for a task key that already has one.
3. For each task to create, write the body to a file in this exact shape (`scripts/claim.sh` and `scripts/claims.sh` parse it), then `gh issue create --title "[Tnn] <title>" --label task --body-file <file>`:

   ````markdown
   ### Requirement ids

   R1, R2

   ### Goal

   Two or three sentences.

   ### Owned paths

   ```text
   app/lib/engine/redflags/
   app/test/engine/redflags/
   ```

   ### Reads

   ```text
   app/lib/core/contracts/
   ```

   ### After

   #12 (T02), C9 decided

   ### Done when

   - [ ] A check someone who didn't write it can run
   ````

4. Owned paths must not overlap any other open task's, except with a task listed in its After. A task bigger than a day becomes two issues with separate paths.
5. Add `blocked` when an After task is still open or an open decision (C9, F4, A1/A2, L8) is unresolved. Remove it when that clears: run this whenever a task merges.
6. **Triage `proposed` issues:** turn each into a task (rewrite the body in the shape above, swap the label to `task`), fold it into an existing task with a comment, or close it with the reason. A proposal that changes requirements, the architecture or a decision goes to a person.
7. Add a task to the table in `docs/workflow.md` only through a PR.

Report the issues you created, blocked or closed.
