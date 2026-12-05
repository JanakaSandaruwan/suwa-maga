# AGENTS.md

Shared instructions for every coding agent on this repo: Claude Code, Google Antigravity, Gemini CLI and anything else. Claude Code reads this file through `CLAUDE.md`; Antigravity reads it directly. Keep tool-specific notes out of it, so every agent works from the same rules.

## What this is

Suwa Maga, a patient companion app for Sri Lanka (Sinhala, Tamil, English), built for the DevFest Sri Lanka "AI Kasthiram" hackathon (https://hack.devfest.lk). Submissions close **Thu 10 Dec 2026, 23:59 Sri Lanka time**; finalists are announced 21 Dec and showcase on 3 Jan.

The repo is docs-only so far: no app code exists yet.

| File | Role |
| --- | --- |
| `docs/requirements-and-ux.md` | **The build contract.** Numbered requirements, each M1 (in the 10 Dec submission) or M2 (after). Wins over the design if they disagree. |
| `docs/architecture.md` | M1 architecture and deployment. |
| `docs/workflow.md` | How several people and agents work in parallel: the task list, who owns which files, review and merge. |
| `docs/m2-clinic-alerts.md` | M2 design for clinic alerts (not built for the hackathon). |
| `design/m1-app-ui.html` | M1 UI design: six screens (Home "how do you feel", Assessment question, Check what we understood, What to do next, Go to hospital now, Health tips). |
| `docs/review-checklist.md` | What every PR review checks, agent or person. |

`design/m1-app-ui.html` is a self-unpacking bundle that shows nothing without JavaScript. To read it as text, decode the JSON in `<script type="__bundler/manifest">`: each entry's `data` is base64, gzipped when `compressed` is true; `<script type="__bundler/page_order">` gives the screen order.

## Requirement ids

Cite requirements by id (A1, C5, R4 …). Ids are stable: a dropped requirement is struck through, never renumbered. Nothing marked M1 in the safety or language sections may move to M2 to finish the build; if the schedule slips, cut a pathway, not a guardrail.

## Architecture in one page (M1)

- **Flutter app**, one codebase for Android and iPhone. Android is the primary target (Q1, acceptance list); iPhone gets the same checks.
- **Gemini has exactly one job:** map a typed or spoken answer onto ids from a fixed symptom vocabulary, via structured output whose schema lists every vocabulary id as an enum (C5). It never selects a tree branch, judges a red flag, or writes text the patient reads.
- **All safety logic is plain Dart:** red-flag matcher, decision-tree walker, outcome-card builder. Red flags are checked on the raw answer *before* any model call (E3) and again on extracted ids. The same inputs always give the same card (T4).
- **Every patient-facing word comes from reviewed content**, never from the model. This is what makes "zero outputs name a condition" true by design; protect it.
- **Gemini is called from the app through Firebase AI Logic with the Vertex AI backend** (not the free Gemini Developer API, for health-data privacy), protected by Firebase App Check. There is no backend of our own and no database in M1.
- **Sign-in:** Firebase Auth, phone number or Google account. This changes A1/A2, which the team still has to agree.
- **On the phone only:** profile, sessions, language (P4, X3). Year of birth becomes an age band before any request.
- **What may reach the model:** the answer, language, age band, sex, the current question's allowed ids. Never name, phone, email, Firebase uid, profile id or device id (X1, X2). One request-builder class is the only code that talks to Gemini.
- **Offline:** emergency card, 1990 button, tips, directory and button-only assessments work with no network (E2, Q3). Only typed or spoken answers need the network.

## Content model (planned layout)

Clinical content is data in the repo, not code: `content/redflags.yaml`, `vocabulary/` (one file per pathway plus `common.yaml`, so pathway authors don't edit the same file), `pathways/<name>.yaml` (each with `reviewed_by`), `tips/`, `directory/<district>.csv` (with `synthetic` and `last_updated` columns), `model/` (prompt and response schema), `scenarios/` (test cases). `tools/bundle` validates it and writes `app/assets/content.json`; the build must fail on an unreviewed pathway (T2), a missing translation (L1), a leaf without warning signs (D6), an unknown id, or banned card text (condition as conclusion, medicine, dose, diet or fluid advice).

Question choices are rendered from the tree node's declared input values, not from the model. Safety-critical strings are human-translated and served, never machine-translated live (L5).

## Commands

None exist yet. Planned, per `docs/architecture.md`:

- `tools/bundle`: validate `content/` and write the app's content bundle; run before every app build.
- `flutter analyze` and `flutter test`, from `app/`.
- `flutter build apk` for Android; iPhone builds go through Xcode on a Mac.
- `flutterfire configure` registers the Android and iOS apps and writes the Firebase config files.
- `tools/eval`: send each scenario to Gemini on Vertex AI with the app's prompt and schema, and compare ids.
- `cloudbuild.yaml`: content checks and Dart tests on every push.

## Working in parallel

Several people and agents build this at once. Process and task list: [docs/workflow.md](docs/workflow.md).

### Do a task

1. Work only on an open issue labelled `task`, assigned to the person you work for. No issue, no code: ask for one. Don't create `task` issues yourself; file new work you find as an issue labelled `proposed`.
2. Read it with `gh issue view <n>`. Change only its **Owned paths**. Need something outside them? Don't edit it: comment on the issue and code against the current interface meanwhile.
3. Use your own worktree, one agent per worktree:
   ```bash
   git fetch origin
   git worktree add ../suwa-maga-<n> -b task/<n>-<slug> origin/main
   ```
4. Shared files: in `pubspec.yaml` add only your own dependency lines; in the ARB files add feature-prefixed keys (`outcome_…`) in alphabetical position, in all three languages; never commit `app/assets/content.json`; change `app/lib/core/contracts/` or the router only in a PR labelled `contract-change`.
5. Before the PR: rebase on `origin/main`; run `tools/bundle`, `flutter analyze` and `flutter test`; check `git diff --name-only origin/main...HEAD` lists only Owned paths; log AI tool use in `docs/ai-tools/<github-username>.md`.
6. Open the PR with the template, `Closes #<n>` in the body. Fix or answer every review comment.

### Review a PR

1. Review only PRs you didn't write. Check it out in its own worktree:
   ```bash
   git worktree add --detach ../review-<n> && cd ../review-<n> && gh pr checkout <n> --detach
   ```
2. Review against [docs/review-checklist.md](docs/review-checklist.md). Sections 1 to 3 (safety, privacy, scope) block the merge.
3. Post one review with `gh pr review <n> --comment --body-file <file>`: first line "No blockers" or "N blockers", then each finding as `path:line`, **Blocker**, **Should fix** or **Nit**, what goes wrong and the fix.
4. Never approve, push to the PR or merge. The person you work for decides.

## Hackathon rules that affect the code

- At least one Google AI product at the core (here: Gemini on Vertex AI). "Use of Google AI and technical depth" is 25% of the score.
- The code must be in a **public** repo by submission; the repo is currently private.
- Demo video of 3 minutes or less; hosting not required.
- Every AI tool used to build it must be listed in the submission: log each one under `docs/ai-tools/` as it is used (V4).
- Bonus: build in Google Antigravity (keep a screenshot as proof); claim the daily Gemini credits until 7 Dec.

## Conventions

- Commit messages carry no `Co-Authored-By` trailer or other attribution for an AI tool. AI use is recorded in `docs/ai-tools/` instead.
- Changes reach `main` only through pull requests, squash-merged by a person. PR title: `[T08] Red-flag matcher`, with the task key.

## Open decisions

- Team agreement on the A1/A2 sign-in change.
- Which two presentations M1 covers (C9) and which district the directory covers (F4).
- Whether Gemini handles spoken Sinhala well enough (L8); test early, because the fallback changes the demo.
