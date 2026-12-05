# AI tool log

The submission must list every AI tool used, with a sentence on how it helped (V4).

- Work done in a PR: list the tools in the PR description's "AI tools used" section. `merge-pr` copies it into the squash commit.
- Work done outside a PR (design, translation drafts, the demo video, research): add a row to `docs/ai-tools/<github-username>.md` in a docs PR.

T21 compiles both: `gh pr list --state merged --limit 200 --json number,body` and the files here.

```markdown
| Date | Tool and model | What it did |
| --- | --- | --- |
| 2026-12-06 | Antigravity (Gemini 3 Pro) | Drafted the Tamil strings for review |
```
