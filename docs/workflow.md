# Working in parallel

How several people, each driving Claude Code or Antigravity, build M1 at once without conflicts. The rules agents follow are in [AGENTS.md](../AGENTS.md).

## Who does what

Agents run the whole loop through the skills in `.agents/skills/`. People make the calls agents can't.

| Step | Who | How |
| --- | --- | --- |
| Create tasks | Agent | `plan-tasks`: issues from the table below, `proposed` issues triaged |
| Claim a task | Agent, or a person for their own agent | `scripts/claim.sh <n>` refuses taken, blocked or overlapping tasks |
| Build it | Agent | `do-task`, in its own worktree |
| Review it | A different agent, ideally the other tool | `review-pr`, once per PR |
| Merge it | Agent | `merge-pr`, only when the gate holds |
| Run several at once | Agent | `orchestrate`: at most three coders |
| Decide | Person | Open decisions (L8), PRs marked "Needs a person", declined findings; clinician sign-off is M2 (T7) |

A person starts work in one of two ways: `/do-task` in their own Claude Code or Antigravity session for one task, or `/orchestrate` in one session to run several.

## Labels

`task` (ready) · `claimed` (someone is on it) · `blocked` (waits on a task or decision) · `proposed` (new work, waiting for `plan-tasks`) · `contract-change` (changes shared interfaces, or the router and its tests) · `needs-human-review` (a person must decide before merge)

## Review and merge

1. The coder opens the PR.
2. One agent that didn't write it reviews it with `review-pr` and posts an "Agent review" comment: findings, and whether it needs a person.
3. The coder fixes every Blocker and Should fix, pushes, and replies. No second review, and no rebase after it: `main` comes in by merge.
4. `merge-pr` checks the gate (scope, one review, findings fixed, checks pass at the final head, no "Needs a person") and squash-merges.

Nothing on GitHub enforces this while the repo is private on a free account; the skills hold the line. Once the repo is public, protect `main` to require a PR and passing checks. Don't require approvals: agents merge with the account of the person they run for, and GitHub doesn't count your own approval.

## Tasks

Task keys go in issue and PR titles. Owned paths never overlap between tasks that can run at once: a task that shares paths with another runs after it (After).

### Wave 0: foundation, merge first

| Key | Task | Requirements | Owned paths | After |
| --- | --- | --- | --- | --- |
| T01 | Workflow setup (this document) | V4 | `AGENTS.md`, `CLAUDE.md`, `README.md`, `.gitignore`, `docs/workflow.md`, `docs/review-checklist.md`, `docs/ai-tools/`, `docs/architecture.md`, `.github/`, `.agents/`, `.claude/`, `scripts/claim.sh`, `scripts/claims.sh` | — |
| T02 | App skeleton and contracts: Flutter project, the layout below, dependencies from the architecture, Noto Sans Sinhala and Tamil, theme, router with every screen as a placeholder, app shell with a slot for the 1990 button, interfaces and models in `core/contracts/` (including the `content.json` shape), fakes, ARB files with keys for the six designed screens, `cloudbuild.yaml` | Q5, Q7 | `app/` except folders later tasks own, `cloudbuild.yaml` | T01 |
| T22 | Differential engine and possible-causes line: requirements and design ([#24](https://github.com/JanakaSandaruwan/suwa-maga/issues/24)) | T1, T3, T4, T5, T6, C5, C6, C11, D3, D9, V1 | `docs/requirements-and-ux.md`, `docs/architecture.md`, `docs/workflow.md`, `AGENTS.md` | T01 |
| T23 | E3 for spoken answers: record the decision ([#30](https://github.com/JanakaSandaruwan/suwa-maga/issues/30)) | E3, R2, C3, L8 | `AGENTS.md`, `docs/review-checklist.md`, `docs/architecture.md`, `docs/workflow.md`, `app/lib/core/contracts/answer_extractor.dart` | T02 |
| T24 | C9 and F4: record the decisions ([#32](https://github.com/JanakaSandaruwan/suwa-maga/issues/32)) | C9, F4 | `AGENTS.md`, `docs/architecture.md`, `docs/workflow.md`, `docs/review-checklist.md`, `.agents/skills/do-task/SKILL.md`, `.agents/skills/orchestrate/SKILL.md`, `.agents/skills/plan-tasks/SKILL.md` | T02 |
| T25 | Docs catch-up for the differential engine: review checklist, the engine's `unsure` input, what reaches the model (#40), the content example the bundler accepts, commands, `app/test/app/` ownership ([#35](https://github.com/JanakaSandaruwan/suwa-maga/issues/35)) | T3, T4, C5, C6, C11, D9 | `AGENTS.md`, `docs/review-checklist.md`, `docs/architecture.md`, `.github/ISSUE_TEMPLATE/task.yml`, `docs/workflow.md` | T22, T23, T24 |

### Wave 1: parallel

| Key | Task | Requirements | Owned paths | After |
| --- | --- | --- | --- | --- |
| T03 | Firebase and platform setup: project, Blaze, budget alert, Auth providers, test numbers, the two apps registered, the Firebase config files supplied on each machine and git-ignored, never committed (no API key in any commit, [#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4); `docs/architecture.md`, One-time setup), `bootstrap.dart` starting Firebase and App Check, key restrictions, Cloud Build trigger; mic permission text, Google sign-in URL schemes, `tel:` queries | A1, E1 | `app/android/`, `app/ios/`, `app/lib/firebase_options.dart`, `app/lib/app/bootstrap.dart`, `app/test/app/bootstrap_test.dart` (the test for `bootstrap.dart`, not a router or shell test) | T02 |
| T04 | Content bundler and checks for differential tables: reviewed_by, three languages, every cause with band, service, test and warning signs, every id and answer value known, screening questions under the cap, banned terms | T1, T2, L1, D3, D4, D6, V1 | `tools/bundle/`, `content/banned-terms.yaml`, `cloudbuild.yaml` | T02 |
| T05 | Red flags, shared screening questions, the not-covered card and shared vocabulary, drafted from cited sources | R1, R3, R5, C10, D6, V1 | `content/redflags.yaml`, `content/not-covered.yaml`, `content/vocabulary/common.yaml`, `content/scenarios/redflags/` | T02 |
| T06 | Pathway A content, fever: differential table, question bank and evidence, drafted from cited sources; `show_possible_causes` was false until T69 switched the line on (8 Dec, #158), with no clinician sign-off in M1 | C9, D2, D4, D6, D9, T1, T2 | `content/pathways/fever.yaml`, `content/vocabulary/fever.yaml`, `content/scenarios/fever/` | T02 |
| T07 | Pathway B content, cough or breathing difficulty: differential table, question bank and evidence, drafted from cited sources; `show_possible_causes` was false until T69 switched the line on (8 Dec, #158), with no clinician sign-off in M1 | C9, D2, D4, D6, D9, T1, T2 | `content/pathways/cough_breathing.yaml`, `content/vocabulary/cough_breathing.yaml`, `content/scenarios/cough_breathing/` | T02 |
| T08 | Red-flag matcher | R1–R5, E3 | `app/lib/engine/redflags/`, `app/test/engine/redflags/` | T02 |
| T09 | Differential engine and card builder: question choice, stop rules, outcome from the remaining causes, possible-causes ids | T3, T4, C6, C10, C11, D1–D7, D9 | `app/lib/engine/differential/`, `app/lib/engine/card/`, matching tests | T02 |
| T10 | Gemini extraction: request builder, client, prompt and schema with one enum per question so one sentence can fill several answers, eval tool | C4, C5, C6, X1, X2, V3 | `app/lib/gemini/`, `app/test/gemini/`, `content/model/`, `tools/eval/` | T02 |
| T11 | Spoken Sinhala test, start now | L8 | `docs/spikes/l8-spoken-sinhala.md`, `tools/spikes/l8/` | — |
| T12 | Sign-in, profile, on-device storage | A1–A3, P1–P4, X3 | `app/lib/auth/`, `app/lib/profile/`, `app/lib/storage/`, `app/lib/features/onboarding/`, matching tests | T02; T03 for real sign-in |
| T13 | Language picker and app strings in three languages | L1–L3, L5 | `app/lib/features/language/`, `app/test/features/language/`; translations go in the ARB files under the shared-file rule | T02 |
| T14 | Assessment screens: home, question, check | C1–C3, C7, C8 | `app/lib/features/assessment/`, matching tests | T02 |
| T15 | Outcome card with the possible-causes line and disclaimer behind its switch, emergency card, 1990 button | D2, D3, D7, D9, E1, E2, Q8 | `app/lib/features/outcome/`, `app/lib/features/emergency/`, matching tests | T02 |
| T16 | Tips and directory (Anuradhapura district), screens and content | H1–H4, F1–F4, Q3 | `app/lib/features/tips/`, `app/lib/features/directory/`, `content/tips/`, `content/directory/`, matching tests | T02 |
| T26 | Engine stop rule: keep asking while an open question could still change the band or service, or rule out every cause ([#39](https://github.com/JanakaSandaruwan/suwa-maga/issues/39)); a `contract-change` | T3, C10, C11, D1 | `app/lib/core/contracts/differential_engine.dart`, `app/lib/engine/differential/`, `app/test/engine/differential/`, `docs/architecture.md` | T09, T25 |
| T27 | A1/A2: record the sign-in decision, phone number or Google account with no email collected ([#51](https://github.com/JanakaSandaruwan/suwa-maga/issues/51)); a `contract-change` for one doc comment | A1, A2 | `docs/requirements-and-ux.md`, `AGENTS.md`, `docs/architecture.md`, `docs/review-checklist.md`, `docs/workflow.md`, `.agents/skills/do-task/SKILL.md`, `.agents/skills/orchestrate/SKILL.md`, `.agents/skills/plan-tasks/SKILL.md`, `app/lib/core/contracts/auth_service.dart` (doc comment only) | T26 |
| T33 | Tips and directory content (Anuradhapura district), drafted from cited public sources; split from T16 ([#72](https://github.com/JanakaSandaruwan/suwa-maga/issues/72)) | H2–H4, F1–F4, L1, L5 | `content/tips/`, `content/directory/` | T16 |
| T36 | Prototype: record that the clinical content is not clinically reviewed. `reviewed_by` in the prototype form, new T7 (M2) and D10 (M1) ([#76](https://github.com/JanakaSandaruwan/suwa-maga/issues/76)) | T2, T7, D9, D10, L5, V1 | `docs/requirements-and-ux.md`, `AGENTS.md`, `docs/architecture.md`, `docs/review-checklist.md`, `docs/workflow.md`, `tools/bundle/lib/bundle.dart` (the `reviewed_by` line of the library doc only) | T04, T27 |

### Wave 2: integration and acceptance

| Key | Task | Requirements | Owned paths | After |
| --- | --- | --- | --- | --- |
| T17 | Assessment flow: wire screens to matcher, engine, Gemini client and card builder | E3, C6, C7, R2 | `app/lib/flow/`, `app/test/flow/` | T08, T09, T10, T14, T15 |
| T18 | Scenario and acceptance tests: red flags 100%, routing ≥90%, same answers give the same questions and card, no must-not-miss cause dropped without rule-out evidence, possible-causes rules, no identifiers reach the model | Acceptance list | `app/test/scenarios/`, `app/integration_test/` | T17 |
| T19 | Device pass: offline, real Android and iPhone, Sinhala and Tamil rendering; bugs filed as `proposed` | E2, Q3, L1 | none | T17 |
| T20 | Translation review and grade-5 reading check | L6, H4 | none; fixes go in `proposed` issues | T13, T16 |
| T21 | Submission: demo video, write-up (saying plainly that the clinical content is an unreviewed prototype drafted from cited public sources, and that its si and ta text are agent drafts until a native speaker checks them, L5; T36), AI tool list from merged PR descriptions and `docs/ai-tools/`, repo made public | V4 | `docs/submission/` | T18, T19 |

### After the waves: the Gemini-written tree and report reading (8 and 9 Dec)

Each row is taken from its issue, and the State column is as of 9 Dec 2026, `main` at `0a1f849`. All of it is behind the `AI_TREE` build switch, off by default (`docs/architecture.md`, "Behind the `AI_TREE` switch"), apart from T69 (the possible-causes line), T72 (hard-coded fever content, paused) and T81 (these docs). Tasks T28 to T68 that are not in the tables above were never added here; their issues and pull requests are the record.

| Key | Task | Requirements | Owned paths | After | State |
| --- | --- | --- | --- | --- | --- |
| T69 | Possible-causes line: disease names, and on in the M1 prototype ([#158](https://github.com/JanakaSandaruwan/suwa-maga/issues/158)) | D9, D3, D10, L1, T4 | `content/pathways/`, `tools/bundle/`, `app/lib/engine/differential/`, `app/lib/engine/card/`, `app/lib/core/contracts/`, `app/lib/features/outcome/`, `app/test/engine/`, `app/test/features/outcome/`, `app/test/scenarios/`, `app/test/core/`, `app/test/features/language/real_font_fit_test.dart`, `docs/requirements-and-ux.md`, `docs/review-checklist.md`, `docs/workflow.md`, `docs/submission/write-up.md`, `AGENTS.md`, `docs/architecture.md` | T68, T67 | Merged, PR #172 |
| T70 | Gemini-written differential table: request, safety check and conversion, not wired in ([#160](https://github.com/JanakaSandaruwan/suwa-maga/issues/160)) | C5, C10, T3, T4, D3, L5, E3, X1, X2 | `app/lib/gemini/`, `app/test/gemini/` | — | Merged, PR #166 |
| T71 | A Gemini-written tree for any problem with no table, behind a switch ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)) | C10, T3, C5, T4, D3, D9, D10, E1, E2, E3, X1, X2 | `app/lib/flow/`, `app/lib/features/assessment/`, `app/lib/features/outcome/`, `app/lib/engine/card/`, `app/lib/core/contracts/`, `app/lib/main.dart`, `tools/bundle/`, and the matching test folders | T69, T76, T77 | Merged, PR #179 |
| T72 | Fever: ask for a blood test report and use its results, tapped, no photo ([#162](https://github.com/JanakaSandaruwan/suwa-maga/issues/162)) | C7, C11, T1, T2, T4, D3, D4, D6, L1, E2, X1, X2 | `content/pathways/fever.yaml`, `content/vocabulary/fever.yaml`, `content/scenarios/fever/`, `content/scenarios/extraction/`, `app/test/scenarios/` | T69 | Open, `blocked`: paused on 8 Dec, not started. Report values go to Gemini with the tree request instead (T73, T74) |
| T73 | Read a photo of a test report with Gemini: cropped on the phone, values confirmed by the patient ([#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163)) | X1, X2, X3, C5, C7, E1, E2, E3, Q3 | `app/lib/flow/`, `app/lib/features/assessment/`, `app/lib/features/report/`, `app/lib/main.dart`, `app/test/flow/`, `app/test/features/assessment/`, `app/test/features/report/` | T78; built on T75, T74, T71 | Merged, PR #193. With the switch on a check asks for a test report, photographed or typed, and the confirmed values go with the tree request. It added no test (#175) |
| T74 | Report photo, the Gemini half: a cropped image, a numbers-only reply, numbers to standard values, not wired in ([#164](https://github.com/JanakaSandaruwan/suwa-maga/issues/164)) | X1, X2, X3, C5, C7, E3 | `app/lib/gemini/`, `app/test/gemini/` | T70, T75 | Merged, PR #181 |
| T75 | Report photo, the phone half: take a photo, frame the results, make the crop, not wired in ([#165](https://github.com/JanakaSandaruwan/suwa-maga/issues/165)) | X1, X2, X3, E1, Q8, L1 | `app/lib/report/`, `app/lib/features/report/`, `app/test/report/`, `app/test/features/report/`, `app/ios/Runner/Info.plist`, the three `InfoPlist.strings`, `app/android/app/src/main/AndroidManifest.xml` | — | Merged, PR #170 |
| T76 | An evaluator for Gemini-written tables: ask its questions, raise only on support, never below the floor ([#169](https://github.com/JanakaSandaruwan/suwa-maga/issues/169)) | T3, T4, C10, C11, D3, D9, E3 | `app/lib/generated/`, `app/test/generated/` | T70 | Merged, PR #177 |
| T77 | Table request: its own model and thinking level, a prompt for fuller trees, one second try ([#174](https://github.com/JanakaSandaruwan/suwa-maga/issues/174)) | C5, T3, L5, E1, E3, X1, X2 | `app/lib/gemini/`, `app/test/gemini/` | T70 | Merged, PR #178 |
| T78 | Fever and cough from a Gemini-written tree: danger check from the hard-coded table, fall-back to it ([#176](https://github.com/JanakaSandaruwan/suwa-maga/issues/176)) | T3, C5, C9, T4, D3, D9, E1, E2, E3, Q3, X1, X2 | `app/lib/flow/`, `app/lib/features/assessment/`, `app/lib/features/outcome/`, `app/lib/engine/card/`, `app/lib/core/contracts/`, `app/lib/main.dart`, and the matching test folders | T71, T74 | Merged, PR #186 |
| T79 | Evaluator: the emergency card needs two answers that point to one cause ([#180](https://github.com/JanakaSandaruwan/suwa-maga/issues/180)) | T3, T4, C10, D9, E3 | `app/lib/generated/`, `app/test/generated/` | T76 | Merged, PR #182 |
| T80 | Tree prompt: two danger-sign questions per emergency cause, and absence supports nothing ([#184](https://github.com/JanakaSandaruwan/suwa-maga/issues/184)) | T3, D3, C5 | `app/lib/gemini/`, `app/test/gemini/` | T74, T79 | Merged, PR #185 |
| T81 | Docs catch-up for the AI tree and report reading ([#187](https://github.com/JanakaSandaruwan/suwa-maga/issues/187)) | C5, C9, C10, T1, T2, T3, T4, D3, D9, E1, X1, X2, X3, V4 | `AGENTS.md`, `README.md`, `app/README.md`, `docs/requirements-and-ux.md`, `docs/architecture.md`, `docs/review-checklist.md`, `docs/workflow.md`, `docs/submission/` | T78 | This pull request |
| T82 | Evaluator: name possible causes when no answer points at one ([#188](https://github.com/JanakaSandaruwan/suwa-maga/issues/188)) | D9, D3, T3, T4 | `app/lib/generated/`, `app/test/generated/` | T79 | Merged, PR #190 |

## App layout

T02 creates this; each folder then belongs to the task named.

```
app/lib/
  main.dart, app/                  router, theme, shell        T02
  app/bootstrap.dart               Firebase start-up           T03
  core/contracts/                  shared interfaces, models   contract-change PRs only
  core/content/                    content bundle loader       T02
  engine/redflags/                                             T08
  engine/differential/, engine/card/                           T09
  gemini/                                                      T10
  auth/, profile/, storage/, features/onboarding/              T12
  features/language/                                           T13
  features/assessment/                                         T14
  features/outcome/, features/emergency/                       T15
  features/tips/, features/directory/                          T16
  flow/                                                        T17
  generated/                       runs a Gemini-written table T76
  report/, features/report/        report photo: crop, screen  T75 (report steps: T73)
  l10n/                            ARB files, shared           see AGENTS.md
app/test/                          mirrors lib/
  app/                             router and shell tests      contract-change PRs only
```

`app/test/app/` (the router and shell tests) has had no owner since T02 merged, so it changes only in a `contract-change` PR, like the router. One exception: a task that replaces a placeholder screen may make the edit in those tests that the replacement forces, as T15 ([#41](https://github.com/JanakaSandaruwan/suwa-maga/pull/41)) did by switching `PlaceholderScreen` to `AppShell` in the per-route test, and must say so in its PR.
