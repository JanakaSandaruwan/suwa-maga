# AGENTS.md

Shared instructions for every coding agent on this repo: Claude Code, Google Antigravity, Gemini CLI and anything else. Claude Code reads this file through `CLAUDE.md`; Antigravity reads it directly. Keep tool-specific notes out of it, so every agent works from the same rules.

## What this is

Suwa Maga, a patient companion app for Sri Lanka (Sinhala, Tamil, English), built for the DevFest Sri Lanka "AI Kasthiram" hackathon (https://hack.devfest.lk). Submissions close **Thu 10 Dec 2026, 23:59 Sri Lanka time**; finalists are announced 21 Dec and showcase on 3 Jan.

The app is being built task by task: the Flutter app in `app/`, clinical content as data in `content/`, and the content bundler and Gemini eval in `tools/`. The task list, and which task owns which files, is in `docs/workflow.md`.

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

This is the app as it builds by default, with the `AI_TREE` build switch off. What the switch changes is in the next section.

- **Flutter app**, one codebase for Android and iPhone. Android is the primary target (Q1, acceptance list); iPhone gets the same checks.
- **With the switch off, Gemini has exactly one job in the app:** map a typed or spoken answer onto known question ids and answer values, possibly several from one sentence, via structured output whose schema makes each question an enum of its answer values (C5). It never selects a question, a branch or a cause, judges a red flag, or writes text the patient reads.
- **All safety logic is plain Dart:** red-flag matcher, differential engine, outcome-card builder. Each presentation is a differential table (causes, a question bank, evidence rows that support or rule out causes), drafted for M1 from cited public sources, with clinician sign-off in M2 (T7); the engine picks the next question from it and the card takes the most urgent remaining cause (T1, T3). Red flags are checked on typed text *before* any model call (E3) and again on extracted answers. Speech is the one exception: the clip goes to Gemini, and the matcher runs on the transcript it returns before any answer is used. The 1990 button never waits on that call, and if it fails or times out the patient taps or types instead. With the switch off, the same answers always give the same questions and card (T4).
- **With the switch off, every patient-facing word comes from reviewed content**, never from the model. This is what makes "no output names a condition as a conclusion" true by design; protect it. The one exception is the possible-causes line (D9): names from the content only (a cause's label, one name for each disease, and the pathway's `other_common_causes`), two or three different names, never one, behind a tap with a disclaimer, never on the emergency card, an emergency-band card or the not-covered card, and switched per presentation (`show_possible_causes`). It is on in both M1 presentations (8 Dec 2026, #158): the names are an agent's drafts from cited public sources that no clinician has checked, and a clinician signs the line off before any real patient use (T7, M2). The card calls them possible causes, and its disclaimer says "This is not a diagnosis". For the M1 prototype, "reviewed" means one agent review against the cited public source: the content is not clinically reviewed (T2), and a clinician signs it off before any real patient use (T7, M2). Every screen that gives health advice says, in three languages, that this is a prototype and a doctor has not checked the advice; neither the emergency card nor an outcome card in the emergency band does, so nothing casts doubt on "go now" (D10).
- **Gemini is called from the app through Firebase AI Logic with the Vertex AI backend** (not the free Gemini Developer API, for health-data privacy). Firebase App Check is the design's protection for that route; today the app has the debug provider only and enforcement is off, so it keeps nobody else off the route yet (#4; `docs/architecture.md`, Deployment). There is no backend of our own and no database in M1.
- **Sign-in:** Firebase Auth, by phone number (a number and a one-time code) or by Google account (A1). No NIC, address or email is collected, and the app never reads, stores, shows or sends the Google account's email (A2). That covers the app's own code and stores: Firebase Auth's user record and the sign-in SDKs on the phone still hold the email; see `docs/architecture.md`, Sign-in.
- **On the phone only:** profile, sessions, language (P4, X3). Year of birth becomes an age band before any request.
- **What may reach the model**, in the one request the app makes with the switch off: the answer, language, age band, sex, the presentation's question ids and answer values, the bank's reviewed question text, answer labels and synonyms (C4; approved 5 Dec 2026, #40), and the current question as a hint. The app never puts a name, phone, email, Firebase uid or Firebase ID token, profile id or device id into a request, switch on or off (X1, X2). Two things in a request are the patient's own, and the app cannot vouch for what is in them: the words typed for an answer or for the problem, and, behind the switch, the crop of a report photo, which can carry a name the patient leaves in the frame. One request-builder class assembles every request, and in the app only `app/lib/gemini/` talks to Gemini; its header allowlist drops the ID token the SDK attaches while a user is signed in.
- **Offline:** emergency card, 1990 button, tips, directory and button-only assessments work with no network (E2, Q3). With the switch off, only typed or spoken answers need the network.

## Behind the `AI_TREE` switch

A second path (#161, #176), off by default: only a build made with `--dart-define=AI_TREE=true` has it, and only `app/lib/main.dart` reads the switch. Nobody has run it on a phone, no tree from the current prompt has been measured, and no clinician has read one. The rest, with what is not known and what tests cover: `docs/architecture.md`, "Behind the `AI_TREE` switch".

- **What Gemini also does.** For every check it writes a differential table in the patient's language: causes with a band and warning signs, questions with fixed answers, and evidence rows. For fever and cough that is after the hard-coded danger check; for any other problem the patient types, in place of the not-covered card (C10). The code that reads a photo of a test report is wired into nothing until #163. So "Gemini has one job", "every patient-facing word comes from reviewed content" and T4 do not hold. Gemini still never picks the next question or judges a red flag.
- **What stays plain Dart, and comes first.** The red-flag matcher: on the patient's words before any call (E3), on every hard-coded answer. For fever and cough the hard-coded danger check: an emergency there keeps the check hard-coded, and Gemini is not asked. For any other problem the ten hard-coded screening questions, each asked or already answered from the patient's opening words. Then the safety check, which rejects a failing reply whole, and the evaluator (`app/lib/generated/`), which applies fixed rules to the bands and rows Gemini wrote and bounds the result: an emergency needs two answers for one emergency cause (one, if the table asks one question about it), and no card is below "see a doctor today". A wrong row or band is used as written. Every failure goes back to hard-coded content. Nothing Gemini wrote is on the emergency card.
- **What else may reach the model.** The tree request: the problem in the patient's words, or the tapped presentation's label; language, age band and sex; for fever and cough the hard-coded questions already answered, with their answers; and test values (test, number, standard unit, and the dengue NS1 result), unfilled until #163. The report request: the crop alone. **A name the patient leaves inside the frame is in the crop.** Answers to Gemini's questions are taps and are never sent.
- **Every screen with a word Gemini wrote says so**, in three languages. The possible-causes line keeps D9's count and places.
- **Whose decisions.** Janaka asked for the tree and for reports. The switch and every rule above are agent sessions' decisions; he can overrule each (Open decisions).
- **"Reviewed" here means hard-coded**, not read by a clinician (T2).

## Content model

Clinical content is data in the repo, not code: `content/redflags.yaml` (rules, plus the shared screening questions; question ids are global), `not-covered.yaml` (the C10 card), `vocabulary/` (answer labels and synonyms; one file per pathway plus `common.yaml`, so pathway authors don't edit the same file), `pathways/<name>.yaml` (the differential table: causes, question bank, evidence, `question_cap`, `reviewed_by`; and for the possible-causes line, `show_possible_causes` and `other_common_causes`, names of common causes the table does not test for), `tips/`, `directory/<district>.csv` (with `synthetic` and `last_updated` columns), `model/model.yaml` (prompt and response schema), `scenarios/` (test cases), `banned-terms.yaml` (the D3 scan list; since #179 its five lists are also written into `content.json`, where the `AI_TREE` path scans a Gemini-written table with them). `tools/bundle` validates it and writes `app/assets/content.json`; the build fails on an empty `reviewed_by` (T2), a missing translation (L1), a cause without band, service, test or warning signs (D4, D6), an unknown id, banned card text (condition as conclusion, medicine, dose, diet or fluid advice), or a name the possible-causes line could not show safely (D9): two cause labels the same in one language and not in all three, an other common cause under a name a cause already has, or the line switched on where no card could show two names.

**Writing content:** the input format of every file (keys, which are required, how ids are defined and referred to, with examples) is the library doc at the top of `tools/bundle/lib/bundle.dart`. Unknown keys are errors, and every error names the file and the place in it. For M1, `reviewed_by` in each pathway, `redflags.yaml` and `not-covered.yaml` reads `Not clinically reviewed: M1 prototype, drafted from <source>` (T2); the bundler rejects it in any other file. A comment citing the source (document, year, section) sits beside each red-flag rule, each cause (its band, service, test and warning signs), each evidence row, the not-covered card and each scenario's `expect`. Tips cite theirs in their `source` field. Question text, answer labels, synonyms, match patterns and translations need no source. Nor does an `extraction:` scenario's `expect` (a scenario in the `extraction:` list of any file under `content/scenarios/`, the input of the extraction eval in `tools/eval`), the only `expect` that needs none (#135: an agent session's choice on 8 Dec 2026, which a person can reverse): it says which question ids and answer values the words give, from the question text, labels and synonyms, and gives no band, service, test, warning sign or advice. Such an `expect` holds only `answers`, `uncertain` and `nothing_matched`; `answers`, and the other two where given, must be what the sentence alone gives, no more and no less, given the question bank and the question on screen if the scenario names one; and a typed sentence that fires a red-flag rule for the scenario's age band is not a valid extraction scenario, since it never reaches the model (E3). The si and ta text is an agent draft, marked at the top of each file for a native speaker (#50); L5 stays open until a person checks it.

Question choices are rendered from the question's declared answer values in the table, not from the model. Safety-critical strings are human-translated and served, never machine-translated live (L5); in the M1 prototype the Sinhala and Tamil, in the content and in the app strings, are agent drafts marked for a native speaker (#50), served as written and never translated live, so L5 stays open.

## Commands

- **Content bundle**, before every app build: `cd tools/bundle && flutter pub get && dart run bin/bundle.dart`. It checks `content/` and writes `app/assets/content.json` (never committed); it exits 1 on any error. `--allow-incomplete` makes content that isn't there yet a notice and writes nothing, while every file that is there is still checked in full. It is a local option for working on partial content. `cloudbuild.yaml` runs the full bundle, so a missing file fails it; before an app build, run the full bundle too, never `--allow-incomplete`. `--help` lists the other options.
- **App checks:** `flutter pub get`, then `flutter analyze` and `flutter test`, from `app/`. The tools have their own: the same three commands from `tools/bundle/` and `tools/eval/`.
- **Extraction eval:** `cd tools/eval && flutter pub get && dart run bin/eval.dart --project=<Google Cloud project id>`, after the bundle is written. It sends each extraction scenario in `content/scenarios/` to Gemini on Vertex AI with the app's request builder, prompt and schema, and reports question and answer agreement. Every scenario is one paid Gemini call; the access token comes from `VERTEX_ACCESS_TOKEN` or `gcloud auth print-access-token`.
- **Builds:** from `app/`, after the content bundle: `flutter build apk` for Android; iPhone builds go through Xcode on a Mac, and `flutter build ios --simulator --debug` builds for the iPhone simulator, which needs no signing identity. Which of these builds there is a record of: `README.md`, "What has been run, and what has not".
- **Firebase:** the config is not in the repo and is never committed. Each machine that builds the app supplies its own `google-services.json` and `GoogleService-Info.plist`, both git-ignored and put in place by hand, and passes the App Check debug token by name when building (`--dart-define=APP_CHECK_DEBUG_TOKEN_ANDROID=<token>` or `--dart-define=APP_CHECK_DEBUG_TOKEN_IOS=<token>`). `flutterfire configure` is not part of the setup: `docs/architecture.md`, One-time setup, step 4, says why it is not run in the repo. Without the two files the checks pass and Firebase is not started. Where the files go, and the rest of the steps: `docs/architecture.md`, One-time setup.
- **CI:** `cloudbuild.yaml` holds the checks for every push: the bundler's analyze, tests and `bundle.dart`, then the app's `flutter analyze` and `flutter test`, on the Flutter version it pins. The Cloud Build trigger is not connected yet, so no push runs them today; connecting it is left on #4, for a person.

## Working in parallel

Several people and agents, in Claude Code and Antigravity, build this at once. Each step of a task's life is a skill in `.agents/skills/`, which Antigravity loads directly and Claude Code reaches through `.claude/skills/`. Run one with `/<name>`. Process and task list: [docs/workflow.md](docs/workflow.md).

| Skill | Does |
| --- | --- |
| `plan-tasks` | Creates `task` issues from the task table and triages `proposed` ones |
| `do-task` | Claims a task, builds it in its own worktree, opens the PR, gets one review, fixes, merges |
| `review-pr` | Independent, read-only review against [docs/review-checklist.md](docs/review-checklist.md) |
| `merge-pr` | Checks the merge gate and squash-merges |
| `orchestrate` | Runs several tasks at once: plans, starts coders, gets reviews, merges |

Rules whichever skill runs:

- No code without a claimed `task` issue: `scripts/claim.sh <n>`. Change only its Owned paths; `scripts/claims.sh` lists everyone else's. New work you find goes in an issue labelled `proposed`.
- One agent per worktree, one task per branch, `task/<n>-<slug>`.
- **Shared-file exceptions**, the only edits allowed outside Owned paths: your own dependency lines in `app/pubspec.yaml` (on a conflict keep both, take `main`'s `pubspec.lock` and re-run `flutter pub get`), and your own feature-prefixed keys (`outcome_…`) in `app/lib/l10n/app_{en,si,ta}.arb`, in alphabetical position and all three languages; the Sinhala and Tamil are agent drafts that differ from the English (a test fails otherwise), and a new safety string's key is added to the list on #50, in a comment there (section 4 of `docs/review-checklist.md` says which keys are safety strings). Never commit `app/assets/content.json`. Change `app/lib/core/contracts/`, the router, or the router and shell tests in `app/test/app/` only in a PR labelled `contract-change` (one exception for replacing a placeholder screen: see App layout in [docs/workflow.md](docs/workflow.md)).
- Log AI tool use (V4) in the PR description. Work done outside a PR goes in `docs/ai-tools/<github-username>.md` through its own docs PR.
- After a PR's review, bring in `main` with `git merge origin/main`; never rebase or force-push a reviewed branch.
- Each PR gets one review, by an agent that didn't write it. Every Blocker and Should fix is fixed; fix commits aren't reviewed again.
- Merge only through `merge-pr`. A PR on the checklist's "Needs a person" list waits for a person.
- Open decisions (L8, and whether the `AI_TREE` switch is on in the submitted build) are a person's call: stop and ask.

## Hackathon rules that affect the code

- At least one Google AI product at the core (here: Gemini on Vertex AI). "Use of Google AI and technical depth" is 25% of the score.
- The code must be in a **public** repo by submission; the repo is currently private.
- Demo video of 3 minutes or less; hosting not required.
- Every AI tool used to build it must be listed in the submission: log each one as it is used (V4): in the PR description, or in `docs/ai-tools/` for work outside a PR.
- Bonus points, +5 each, added only after judges have checked the proof attached to the submission (https://hack.devfest.lk/challenge/, read 8 Dec 2026): building in Google Antigravity (proof: a screenshot of the project in Antigravity), and claiming the Gemini credits (12-hour credits, claimable once a day from 1 to 7 Dec, so that window is over; proof of a claim made then).

## Conventions

- Commit messages carry no `Co-Authored-By` trailer or other attribution for an AI tool. AI use is recorded in PR descriptions and `docs/ai-tools/` instead.
- Changes reach `main` only through pull requests, squash-merged through `merge-pr`. PR title: `[T08] Red-flag matcher`, with the task key.

## Open decisions

- Whether Gemini handles spoken Sinhala well enough (L8); test early, because the fallback changes the demo.
- Whether the `AI_TREE` switch is on in the submitted build. It is off by default, and stays off unless Janaka has tried a build with it on, on a phone, and says so (`docs/submission/checklist.md`).

Decided on 5 Dec 2026: the two M1 presentations (C9) are fever (`fever`) and cough or breathing difficulty (`cough_breathing`), the directory covers Anuradhapura district (F4), and sign-in is Firebase Auth by phone number or Google account, with no NIC, address or email collected (A1/A2).

Decided on 6 Dec 2026 (#76): the clinical content is an M1 prototype, drafted from cited public sources and not clinically reviewed. `reviewed_by` says so (T2), a clinician signs all clinical content off before any real patient use (T7, M2), every screen that gives health advice says a doctor has not checked it (D10), and the possible-causes line stayed off (D9) until the decision below. L5 stays M1 and open until a native speaker checks the si and ta (#50).

Decided on 8 Dec 2026 (#158): the possible-causes line is on in both M1 presentations with no clinician's sign-off (D9), from Janaka's decisions, quoted with where each was typed in `docs/requirements-and-ux.md`. D3 does not change. How the names are chosen (one name for each disease, and other common causes after the table's names) is the orchestrating agent session's design, which a person can reverse: `show_possible_causes: false` in a pathway's file switches its line off, and deleting `other_common_causes` there removes the second part alone. The fever table lists one other common cause, the cough table none. Whether a name from outside the table may stand beside one serious name on a cough card is open, and Janaka's to answer (`docs/architecture.md`, Open questions).

Decided on 8 Dec 2026 (#161, #163): Janaka asked for a Gemini-written tree and for the app to ask for test reports; his words are quoted, each with where it was typed, in `docs/requirements-and-ux.md`, the notes on the `AI_TREE` switch. What was built is behind the switch above. D3 does not change. That the tree takes any health problem, and that fever and cough run from one too, is the orchestrating agent session's reading of his words (#161). Everything else on that path is that session's decision, not a person's: the switch and its default (off), keeping the hard-coded danger check and the hard-coded fallback, the two-answer emergency rule, the "see a doctor today" floor, the ten screening questions first, the model and thinking level of the tree request, and which causes a card names when no answer supports one (#188). He has said yes to none of these and can overrule each. What the record says he was told, in its own words: of the switch's default, "He said nothing, after being told the default applies unless he says otherwise" (#161); of the floor, "He was told and did not object" (#161); of the tree request's model, and of fever and cough running from a Gemini-written tree, "He has not answered on those" (#163). No record shows the rest was put to him.
