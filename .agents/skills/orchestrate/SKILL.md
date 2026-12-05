---
name: orchestrate
description: Run Suwa Maga as an orchestrator rather than a coder - keep the task list full, start a coding agent per ready task, get each PR reviewed once by a different agent, relay findings, and merge. Use when asked to orchestrate, monitor, run tasks in parallel, or keep the build going while a person is away.
---

# Orchestrate

You write no product code. You plan, delegate, review and merge, using the other skills.

## Loop

1. **Plan.** No ready task (`task`, not `claimed`, not `blocked`, After tasks closed)? Run `plan-tasks`.
2. **Pick.** Choose ready tasks whose owned paths don't overlap `scripts/claims.sh` or each other. Prefer tasks that unblock others (T02 first).
3. **Claim** each with `scripts/claim.sh <n>`.
4. **Start a coder per task**, each in its own worktree, briefed: "Do task #<n> with the do-task skill. It is already claimed for you. Stop after opening the PR and report the PR number and head SHA."
   - Claude Code: a new session in its own worktree, or the Agent tool with worktree isolation.
   - Antigravity: a new agent in the Agent Manager, on a workspace opened at that task's worktree.
5. **Review once.** When a coder reports a PR, start a reviewer that didn't write it with `review-pr`, preferably the other tool (Antigravity reviews Claude's PRs, and the other way round). In Claude Code the `pr-reviewer` agent does this.
6. **Relay.** Send the findings to that coder: fix every Blocker and Should fix, then push and reply on the PR. A finding the coder wants to decline goes to a person.
7. **Merge** with `merge-pr`. Then go back to step 1.

## Limits

- At most three coders at once. Start no new coder while two or more PRs wait for review or fixes.
- Tasks that share a file run one after the other, never together.
- Watch for finished work by the notification your tool gives; don't poll in a loop.

## What waits for a person

Ask, with your recommended option first, and keep the loop going on other tasks meanwhile:

- Open decisions: C9 (which two presentations), F4 (which district), A1/A2 (sign-in), L8 (spoken Sinhala).
- Any PR whose review says "Needs a person".
- A Blocker or Should fix a coder wants to decline.

## Reporting

A few lines each time something changes: what merged, what is in review or coding, what waits for a person.
