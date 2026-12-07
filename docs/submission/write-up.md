# Suwa Maga: submission write-up (draft)

> **A draft for a person to edit, not the submission.** Written on 8 Dec 2026 from `main` at commit `2863cdd`, and brought up to `main` at commit `fac76a6` the same day. Each claim was checked against the code, the content or a test, and says where to look. The second pass ran the checks again on `fac76a6` and corrected what the two merges since then made untrue: PR #125 (the red-flag patterns for a baby's age) and PR #126 (the app's Sinhala and Tamil strings). Those two PRs changed the red-flag list and its scenarios, the two Sinhala and Tamil string files, eight files under `app/test/` and one requirements note (`git diff --name-only 2863cdd fac76a6` lists those files and these four drafts, nothing else); a claim that rests on anything else stands as it was checked on `2863cdd`. A sentence that depends on work not finished on `fac76a6` ends with `[confirm before submitting]`. Section 10 lists them all. Before this goes into the form, check each one again, correct the sentence, and only then delete the marker.

How to read the references: file paths are in this repo. Ids such as C5 or E3 are requirements in `docs/requirements-and-ux.md`. M1 is the hackathon submission and M2 is what comes after it. `#4` is an issue or pull request in the GitHub repo.

## 1. What it is, and who it is for

Suwa Maga is a phone app for someone in Sri Lanka who feels unwell and wants to know how soon to be seen and where to go.

- It opens with a question, "How do you feel today?", not an empty chat box (C1; `app/lib/features/assessment/home_screen.dart`).
- It asks one question at a time, with buttons for the answers (C2, C8).
- It ends on a card that says how urgent it is, where to go, what to bring, which test a doctor is likely to ask for, and which signs mean "go to the emergency unit now" (D1, D2, D4, D6; `app/lib/features/outcome/outcome_screen.dart`).
- It never names an illness as its conclusion, and never gives a medicine, a dose, or diet or fluid advice (D3).
- A 1990 ambulance button is on every screen (E1; `app/lib/app/shell.dart`).

It is one Flutter codebase for Android and iPhone (`app/`). The questions, answers, warning signs, tips and directory are in Sinhala, Tamil and English, and so are the app's own buttons, headings and notices. All of the Sinhala and Tamil is a draft written by an AI agent, and no native speaker has read it (section 2). `[confirm before submitting]`

**Who it is for.** M1 has one user: an adult checking their own symptoms on their own phone (`docs/requirements-and-ux.md`, "Who uses it, and in what state"). The same document says that in rural Sri Lanka the person holding the phone is often a son, a daughter or a midwife. That path is designed for M2 and is not built.

**What M1 covers.** Two kinds of problem: fever, and cough or difficult breathing (C9). One district in the directory: Anuradhapura (F4).

## 2. Read this first: it is a prototype

These four things are true of everything below. The first three are about what a patient reads. The fourth is about the build.

1. **The clinical content is an unreviewed prototype.** The red flags, the two symptom tables, the answer wording, the "not covered" card and the health tips were drafted by an AI coding agent from public sources, which each file cites. **No clinician has reviewed any of it** (T2, T7; decided 6 Dec 2026, #76, recorded in PR #79). Every file says so at the top, and in its `reviewed_by` line, which begins `Not clinically reviewed: M1 prototype, drafted from` (`content/redflags.yaml`, `content/not-covered.yaml`, `content/pathways/fever.yaml`, `content/pathways/cough_breathing.yaml`). The app says so too, on every screen that gives advice (D10).
2. **All of the Sinhala and Tamil was written by an AI agent, and no native speaker has read any of it.** There are two parts:
   - The clinical content (questions, answers, warning signs, tips, directory) has Sinhala and Tamil text that an AI agent drafted. It is waiting for a native speaker (#50; L5 and L6 are open).
   - The app's own screen text (buttons, headings, notices) is an AI agent's draft too, since PR #126: 148 strings in each language. Among them are the safety strings: the emergency card, the urgency lines on the outcome card, the "this is not a diagnosis" lines and the prototype notice. Each file says so in its `@@x-status` line (`app/lib/l10n/app_si.arb`, `app_ta.arb`), and a test keeps that line in place (`app/test/features/language/translations_test.dart`). So with Sinhala chosen, a question, its answers and the buttons and headings around them all show in Sinhala, and all of it is a draft.

   **L5 and L6 are M1 requirements, and neither is met.** L5 asks that safety-critical strings be translated by a person. L6 asks that a native-speaker clinician review the translations before shipping. An AI wrote these strings, and no person has checked one (#50, #21). `[confirm before submitting]`

   What was checked, and by whom: the agent that reviewed PR #126 translated all 37 safety strings back into English, in both languages, and found no wrong meaning. Its review says it is not a native speaker, that it cannot settle register, and that it does not stand in for #50, L5 or L6. Five values changed after that review, to wording the reviewer had proposed, and a fix made after a review is not reviewed again. Three of the five tell a patient when to see a doctor or go to the emergency unit. One is a safety string by #124's rule: the Sinhala of the self-care line. Two are the heading over the warning signs on the outcome card, in Sinhala and in Tamil ("Go to the emergency unit now if"): each read "if it is like this" and now reads "if any of these", which spells out what the English leaves implied, and PR #126 and #50 both leave that for a native speaker or a clinician to confirm. The other two are the Tamil profile title and a Sinhala field hint. `[confirm before submitting]`

   What nobody has checked: how either language reads to a native speaker; whether a clinician accepts the safety strings; the reading level; and how any of it looks on a phone. No test draws the profile screen, the recording row (Cancel beside Done) or sign-in in Sinhala or Tamil at phone width (PR #126, "Not verified"; #130, proposed, asks for those tests). Nor has anybody verified the standing instructions on which PR #126 and PR #125 were each merged after an agent review that said "Needs a person: yes": the instructions quoted in the two "Merge decision" comments are an agent's quotation of what a person typed in the orchestrator session, and the repo holds no other record of them. `[confirm before submitting]`

   Who decided: the choice to let an agent draft these strings was made on 8 Dec 2026 by the agent session that was orchestrating the build, as its recommended option, after it asked a person and had no answer. It is recorded on #50 and on PR #126 so that a person can reverse it; reverting PR #126 brings back the English copies. `[confirm before submitting]`
3. **Every directory row is an example.** All 10 rows in `content/directory/anuradhapura.csv` are marked `synthetic`. The hospital names and grades are real, from a Ministry of Health circular. The clinic days, hours, services and what to bring are placeholders, because no public source gives them (PR #81). The app labels each row "Example listing: these details are not real" (F3; `directory_synthetic` in `app/lib/l10n/app_en.arb`).
4. **The Google AI call is built, and there is no record of it being made.** Firebase is not set up, so on this commit the app cannot call Gemini, and it skips sign-in (#4). No record shows the app running on a phone or an emulator (#20). Sections 3 and 4 give the detail. `[confirm before submitting]`

It must not be used by real patients. A clinician signs off all clinical content before that (T7, M2).

## 3. What works on `main` today

"Works" below means: the code is on `main`, and automated tests pass on a laptop. **Nobody has recorded running the app on a phone or an emulator yet** (comment of 5 Dec on #4; the device pass is #20). PR #118 records one build for the iOS simulator, with nothing run on it. No PR records an Android build. `[confirm before submitting]`

| Part | State at `fac76a6` | Where to check |
| --- | --- | --- |
| Choosing a language: three buttons, each in its own script; saved; changeable from every screen (L2, L3) | Works. With Sinhala or Tamil chosen, the app's own strings show in that language, as agent drafts no native speaker has read (section 2). `[confirm before submitting]` | `app/lib/features/language/`, `app/test/app/router_test.dart`, `app/test/features/language/translations_test.dart` |
| Profile: name, year of birth, sex, and a pregnancy question where relevant; stored on the phone; can be changed (P1 to P4) | Works. Section 7 says which parts of it go with a typed answer. | `app/lib/features/onboarding/profile_screen.dart`, `app/lib/storage/stores.dart` |
| Sign-in by phone number or Google account (A1) | **Does not work yet.** The code and its tests exist, but Firebase is not set up, so the app skips sign-in: first open goes language, profile, home. `[confirm before submitting]` | `app/lib/app/bootstrap.dart` (empty), `app/lib/features/onboarding/onboarding.dart`, test "a first open before Firebase starts (T03) goes language, profile, home" in `app/test/features/onboarding/redirect_test.dart` |
| Assessment answered with buttons, for fever and for cough or difficult breathing (C2, C9) | Works, with no network and no model call. | Test "reaches the card with no network and no model call (Q3)" in `app/test/flow/assessment_flow_test.dart`; the scenario runs in section 6 |
| Red flags: 15 rules, checked on every answer, and on typed text before any model call (R1 to R5, E3) | Works. The check on typed text needs no network. | `content/redflags.yaml`, `app/lib/engine/redflags/`, test "typed text is checked before any model call; a hit never reaches the model" in `app/test/flow/assessment_flow_test.dart` |
| Typed answers read by Gemini (C3 to C6) | **Does not work yet.** The request builder, schema, parser and transport are written and unit-tested. With Firebase not started every call fails, and the screen asks the patient to tap a choice or type again. `[confirm before submitting]` | `app/lib/main.dart` (the comment on `extractor:`), `app/lib/gemini/` |
| Spoken answers (C3, L8) | **Off.** `main.dart` does not turn voice on, and no record shows spoken Sinhala tested (#12). Both platforms declare the microphone since PR #118. Voice needs the Gemini call, so it also waits for #4. `[confirm before submitting]` | `app/lib/main.dart`, test "with content.json, the flow over it, voice off" in `app/test/flow/main_test.dart`; `app/test/platform/platform_settings_test.dart` |
| "This is what I understood": every answer played back before any result, and fixable (C7) | Works. | `app/lib/features/assessment/check_screen.dart` |
| Outcome card, and "Show this to the doctor" (D1 to D7) | Works. | `app/lib/features/outcome/` |
| Possible-causes line (D9) | Built, and switched off: `show_possible_causes: false` in both tables, because no clinician has signed it off. | `content/pathways/*.yaml`, `app/lib/features/outcome/possible_causes_line.dart` |
| "I cannot check this kind of problem yet" card, with warning signs and the OPD (C10) | Works. | `content/not-covered.yaml` |
| Emergency card and the 1990 button (E1 to E3) | Works in tests. No record shows 1990 dialled from the app on a real phone. `[confirm before submitting]` | `app/lib/features/emergency/`, test "dials on the tap itself, with nothing awaited first (E3)" in `app/test/features/emergency/call_1990_button_test.dart` |
| Health tips: 11 tips in two topics, each with its source and the date it was published (H1 to H3) | Works, with no network. | `content/tips/`, `app/lib/features/tips/tips_screen.dart` |
| Directory: 10 listings for 9 hospitals in Anuradhapura district (the teaching hospital has one for its OPD and one for its emergency unit), each with a last-updated date (F1 to F3, Q3) | Works, with no network. Every row is an example (section 2). | `content/directory/anuradhapura.csv`, `app/lib/features/directory/directory_screen.dart` |
| "This is a test version. A doctor has not checked this advice yet." on the outcome card, the not-covered card and the tips screen; not on the emergency card (D10) | Works, in the three languages. The Sinhala and Tamil of the notice are agent drafts no native speaker has read (section 2). `[confirm before submitting]` | `app/lib/features/outcome/prototype_notice.dart`, `app/test/features/outcome/prototype_notice_test.dart` |
| Past assessments (X3) | Not kept at all. A store for them exists, and nothing calls it. | `createSessionStore` in `app/lib/storage/stores.dart` |

## 4. How Gemini is used, and what it is never allowed to do

**State today.** The Gemini call is built and unit-tested, and there is no record of it being made: no PR, log or issue records a call from the app or from the eval tool. The app as it stands cannot make one. `app/lib/app/bootstrap.dart` is empty, so Firebase is not started, and the repo holds no Firebase project config (#4). PR #38, which added the call, says the model, the location and the request format have not been checked against a live project. `[confirm before submitting]`

**The one job.** When a patient types an answer, or speaks one, Gemini maps it onto question ids and answer ids the app already knows. That is all it does.

One sentence can fill several answers (C5). The repo's own case is the test scenario `fever_typed_en_several_answers_soon` (`content/scenarios/fever/typed.yaml`). Its sentence is "The fever started this morning. My breathing is fine, there is no bleeding, I am not throwing up, and I passed urine an hour ago." The scenario expects it to fill five answers, for the questions `fever_days`, `breathing_hard`, `bleeding`, `vomits_or_cannot_drink` and `urine_last`. In the test a stand-in returns those five. No record shows what Gemini returns for that sentence. `[confirm before submitting]`

**How the call is built** (`app/lib/gemini/`):

- **Model:** `gemini-2.5-flash`, in `asia-south1`, at temperature 0 with no thinking budget (`gemini_model.dart`).
- **Route:** Firebase AI Logic with the Vertex AI backend, never the Gemini Developer API (`firebase_gemini_transport.dart`; test "lib/gemini/ uses the Vertex AI backend, never the Gemini Developer API"). The reason given in `docs/architecture.md` is health-data privacy: Vertex AI prompts are not used to train Google's models.
- **Request:** one class, `RequestBuilder`, assembles every request (`request_builder.dart`). It holds the prompt from `content/model/model.yaml` (version `2026-12-05.1`); the language, age band and sex; the id of the question on screen, as a hint; the question bank, with the question text, answer labels and synonyms from the content bundle; and the patient's answer. That text is written in the repo and checked for form by the bundler. Each change to it had one agent review, which does not check question text, answer labels or synonyms against a source (`docs/review-checklist.md`, section 1). No clinician has checked it, and no native speaker has checked its Sinhala and Tamil (section 2).
- **Response schema:** built per request from the question bank (`response_schema.dart`). `answers` has one optional property per question, and each property is an enum of that question's answer ids. `uncertain` is a list of question ids. `nothing_matched` is true or false. A spoken answer must also return a word-for-word `transcript`. So the model cannot return a question or an answer that does not exist.
- **Checked again in the app:** `parseExtraction` drops any pair that is not in the bank, and a question the model marks uncertain is asked again rather than guessed (C5, C6; `response_parser.dart`).

**What Gemini never does:**

| It never | Because | Where |
| --- | --- | --- |
| Judges a red flag (R4) | The red-flag matcher is plain Dart over `content/redflags.yaml`. | `app/lib/engine/redflags/content_red_flag_matcher.dart` |
| Sees typed text before the red-flag check (E3) | The flow matches the typed text first; a hit goes to the emergency card and the model is never called. | `_onTyped` in `app/lib/flow/assessment_flow.dart` |
| Picks a question, a branch or a cause (T3) | The differential engine is plain Dart over the table. | `app/lib/engine/differential/table_differential_engine.dart` |
| Decides the urgency or the place to go (T4, D4) | The engine and the card builder take them from the causes still standing in the table. | `app/lib/engine/differential/table_differential_engine.dart`, `app/lib/engine/card/content_card_builder.dart` |
| Writes a word the patient reads | The response holds ids only. Every word on screen is from the content bundle or the app's string files. The transcript of a spoken answer is used for the red-flag check and never shown. | `response_schema.dart`, `docs/architecture.md` (The Gemini call) |
| Follows instructions inside the patient's answer | The prompt tells it the answer is data, not instructions. This is a prompt rule, not a guarantee; the schema and the bank check are what limit the output. | `content/model/model.yaml` |

**Speech is the one exception to E3.** A recording has no text until Gemini returns the transcript, so the red-flag check on a spoken answer runs after the call, on the transcript, before any answer from the call is used (decided 5 Dec 2026, PR #31). Voice is off today.

**Not measured.** There is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers. No PR or log records the eval tool (`tools/eval`) being run against Gemini, and PR #38 says it was not. On `main`, `content/scenarios/` holds no extraction scenario for it to send, so today it would print "No extraction scenarios found." Writing the scenarios is #117 (T56): 186 are written on the branch `task/117-extraction-scenarios`, no pull request is open for them, and nothing is merged. None has been sent to Gemini. The first run is a step on #4 (the comment there from T56). `[confirm before submitting]`

## 5. The architecture in one page

```text
content/  (YAML and CSV, in the repo)
   |  tools/bundle checks it and fails the build on an error
   v
app/assets/content.json  (shipped inside the app; never committed)

A tapped answer ------------------------------.
                                               v
A typed answer -> red-flag matcher on the text -> Gemini: ids only -> bank check
                                               |
                                               v
              red-flag matcher on the answers -> differential engine -> next question
                                               |                        or stop
                     a hit at either check     v
                     -> emergency card   "This is what I understood" -> card builder -> outcome card
                        and 1990
```

- **The app** is Flutter, one codebase for Android and iPhone, with Noto Sans Sinhala and Tamil bundled as fonts (`app/pubspec.yaml`).
- **Clinical content is data, not code.** Each kind of problem has a table: possible causes, a bank of questions with fixed answers, and rows saying which answers support a cause or rule it out (T1; `content/pathways/`). On this commit the fever table has 13 causes, 18 questions and 20 evidence rows, with a cap of 18 question screens; the cough table has 12 causes, 17 questions and 16 evidence rows, with a cap of 17. Each count of questions includes the screening questions the two tables share.
- **The bundler** (`tools/bundle`) refuses to build when a file has no `reviewed_by`, a string is missing in one of the three languages, a cause has no urgency band, service, likely test or warning sign, an id is unknown, or card text contains a term from `content/banned-terms.yaml` (T2, L1, D3, D4, D6). It checks that `reviewed_by` is filled in, not what it says.
- **All safety logic is plain Dart** with no clock, no randomness and no network: the red-flag matcher, the differential engine and the card builder. The same answers always give the same questions and the same card (T4).
- **Stored on the phone, and nowhere else by the app:** the language, and the profile (`app/lib/storage/stores.dart`). There is no backend of our own and no database. Two things worked out from the profile go to Gemini with a typed answer: the age band and the sex (section 7).
- **Google services the design uses:** Firebase Auth for sign-in, Firebase App Check to keep the Gemini route for the app alone, Firebase AI Logic, and Gemini on Vertex AI (`docs/architecture.md`). No record shows any of them set up: there is no Firebase project config in the repo, and `firebase_app_check` is a dependency that no code calls (#4). `[confirm before submitting]`
- **Offline:** the emergency card, the 1990 button, tips, the directory and an assessment answered with buttons need no network (E2, Q3). On this commit only a typed or spoken answer needs it. Once sign-in works, the first sign-in needs it too (`docs/architecture.md`, Offline). `[confirm before submitting]`

The full design is in `docs/architecture.md`.

## 6. How it was tested

All numbers below are from one run on 8 Dec 2026, on a laptop, at commit `fac76a6`, with Flutter 3.50.1. They are a snapshot of `main` at that commit, which has T55 (PR #125) and T57 (PR #126) in it. The agent session that merged PR #125 ran the same checks before merging, on the PR's head `91dc556`, whose files are identical to `fac76a6`. Its "Merge decision" comment on the PR records the same content version, bundle size, test count and scenario totals. Any later merge can change them. Checklist step 12 has a person run the checks again, and replace these numbers, before submitting. `[confirm before submitting]`

**The content build.** From `tools/bundle`, `flutter pub get` then `dart run bin/bundle.dart`:

```text
Wrote …/app/assets/content.json: content version 5d13e32818cf74fe, 2 presentations (0 errors, 0 warnings, 0 notices).
```

The file it wrote is 943,818 bytes. At `2863cdd` it was 423,712: the difference is the red-flag patterns PR #125 added (section 7, "Known limits").

**The app's tests.** From `app/`, with `build/unit_test_assets` deleted first, `flutter pub get` then `flutter test`:

```text
fixtures: routing 31 of 31 (100%); red flags 11 of 11 (100%); buttons 19 of 19 (100%); english 6 of 6 (100%); native 2 of 2 (100%); romanised 2 of 2 (100%); code_mixed 2 of 2 (100%); every red-flag rule has a scenario
content/scenarios: routing 612 of 612 (100%); red flags 373 of 373 (100%); buttons 81 of 81 (100%); english 106 of 106 (100%); native 248 of 248 (100%); romanised 167 of 167 (100%); code_mixed 10 of 10 (100%); tag code_mixed 8 of 8 (100%); every red-flag rule has a scenario
03:11 +1630: All tests passed!
```

The first two lines are printed part-way through the run, by the two tests that score routing. The last is the total: 1630 tests, in 3 minutes 11 seconds. At `2863cdd` it was 1509 tests in 2 minutes 10 seconds: PR #125 added 119 scenarios and PR #126 added two tests.

`flutter analyze` reports "No issues found!" in `app/` and in `tools/bundle/`, and the bundler's own tests end `+134: All tests passed!`.

From `app/`, `dart run test/features/language/translations.dart` prints only its header line: no Sinhala or Tamil app string is a copy of the English. That shows each string has a draft. It shows nothing about whether the draft is right (section 2).

**What the `content/scenarios:` line means.** `content/scenarios/` holds 612 scenarios. Each is one patient: an age band, a sex, a language, the buttons they tap or a sentence they type, and the card the scenario expects, with the source for that expectation beside it. The test runs every scenario through the real app (router, screens, flow, red-flag matcher, engine and card builder) over the real content (`app/test/scenarios/support/runner.dart`).

- `routing 612 of 612`: every scenario ended on the urgency band it expects. The test fails below 90% overall or in any one script (`routingThreshold` in `app/test/scenarios/support/suite.dart`).
- `red flags 373 of 373`: every scenario that expects the emergency card reached it. Here the bar is 100%: one miss fails the run.
- `buttons`, `english`, `native`, `romanised`, `code_mixed`: the same count split by how the patient answered. "Native" is Sinhala or Tamil script.
- `every red-flag rule has a scenario`: each of the 15 rules fires in at least one scenario. A rule with none fails the run (PR #108).

Every scenario run is also checked for the rules listed at the top of `app/test/scenarios/support/checks.dart`. Among them: it ends on a card (D1); typed text is matched for red flags before any model call (E3); a must-not-miss cause is dropped only by a row that rules it out; possible causes appear only where the switch is on, and it is off in both tables (D9); every card string comes from the content, and none contains a banned term (D3); a captured model request carries the age band, sex and language and no name or year of birth (X1, X2). Each scenario is run twice and the two runs must match (T4).

**What these numbers do not show.** They are not an accuracy figure for the app or for Gemini.

- **Gemini is not in them.** In every run a stand-in plays the model and returns the answers the scenario file says the model should read. The numbers show that the red-flag patterns fire on the typed sentences and that the tables route as written. They say nothing about how well Gemini reads an answer (section 4).
- **The expected cards were not set by a clinician.** They were drafted from the cited sources by the same AI-assisted process that drafted the tables. 100% means the app does what the drafted content says. It does not mean the content is clinically right.
- **The typed sentences are drafts.** The Sinhala, Tamil and romanised sentences were written by an AI agent, not collected from patients, and no native speaker has checked them (#50).
- **Three scenarios record a known error on purpose.** They expect the emergency card for a baby of 30 weeks or 100 days whose age is typed in Sinhala or romanised Sinhala (the three ids ending `_over_triage` in `content/scenarios/redflags/redflags.yaml`). They pass because the app does send that baby to the emergency unit, which PR #125 chose over missing a younger one (section 7, "Known limits"). So 100% here includes three results that are more urgent than the rule means to be.
- **The screens are drawn in a test font.** Since PR #126 the layout tests that run in Sinhala or Tamil draw the drafted strings. Flutter's test font draws one square for each character, so a pass shows that a long line wraps without overflowing. It says nothing about real glyphs, stacked vowel signs or real line breaks (PR #126, the review's "Fit").
- **A laptop is not a phone.** These are widget tests on a development machine (#20).

**Other tests worth knowing.**

- `app/test/gemini/privacy_test.dart`: a request "carries no name, phone, email, uid, profile id, device id, year of birth or history", and a call's headers "carry no ID token, uid, phone, email or other identifier".
- `app/test/features/language/translations_test.dart`: each of the two string files "is marked as an agent draft that no native speaker or clinician has checked (L5, L6)". The marker cannot be dropped without changing this test.
- `app/integration_test/app_test.dart`: the acceptance list as taps on the real buttons, written to run on a phone. It has run on the laptop only, over a fixture bundle (`app/test/scenarios/acceptance_widget_test.dart`). `[confirm before submitting]`
- Several pull requests record breaking the code on purpose to see a test fail, for example 57 deliberate breakages of the engine rules in PR #37. Those are the PRs' own reports; this draft did not repeat them.

**Not run for this draft.** `tools/eval`'s own `flutter analyze` and `flutter test`. The reviewer of PR #121 ran them on `7fc891c`, and records "No issues found!" and `+22: All tests passed!`. No merge since then has changed a file under `tools/` (`git diff --name-only 7fc891c fac76a6` lists none), and its checks were not run again on `fac76a6` for this draft. Those tests make no Gemini call.

**No record of a run.** Cloud Build: `cloudbuild.yaml` is written, and connecting the trigger to the repo is an open item on #4. `[confirm before submitting]`

**Where the acceptance list stands** (`docs/requirements-and-ux.md`, "Acceptance criteria"):

| Line | State |
| --- | --- |
| Every M1 requirement implemented or waived in writing | No. Section 8 lists what is open. |
| `reviewed_by` in the prototype form, and one agent review of each file against its source | Yes. The reviews are on PRs #81, #84, #85 and #86; the later content PRs (#99, #105, #110, #119, #125) each had one agent review too. An AI agent did them, not a clinician. On #81 the reviewer could not open the sources, and a second agent session recorded the check against them. |
| Red-flag scenarios at 100% | Yes: `red flags 373 of 373`. Three of them record over-triage on purpose (above). |
| No output names a condition outside the possible-causes line; no dose, medicine, diet or fluid advice | Checked on every scenario card and by the bundler, against `content/banned-terms.yaml`. A list catches only the terms on it, and its Sinhala and Tamil entries await a native speaker (#21). |
| Routing agrees with the expected band on at least 90% | Yes: `routing 612 of 612`, with the limits above. |
| Same answers, same questions and card | Yes: each scenario is run twice and compared. |
| No must-not-miss cause dropped without a row that rules it out | Yes: checked on every scenario run. |
| Possible-causes line off in every presentation | Yes. |
| Prototype notice on every advice screen | Yes, in the three languages. Its Sinhala and Tamil are agent drafts no native speaker has read (section 2). `[confirm before submitting]` |
| Romanised and code-mixed input passes at the same rate | For red-flag matching and routing with a stand-in model: `romanised 167 of 167`, `code_mixed 10 of 10`. For Gemini itself: not measured (#117, #4). `[confirm before submitting]` |
| Phone and Google sign-in complete; the profile saves and reloads | Sign-in: not done (#4, #20). The profile saving is tested with fakes only. `[confirm before submitting]` |
| Choices render, with text and voice reachable on every question | Text: yes. Voice: off. `[confirm before submitting]` |
| Sinhala and Tamil render on a real Android device | Not done (#20). The fonts are bundled, and `app/test/features/language/script_fonts_test.dart` checks on the laptop that they have a glyph for every character the app's strings use. Nobody has seen the drafted app strings on a phone or an emulator. `[confirm before submitting]` |
| Reading level checked in three languages | Not done (#21). `[confirm before submitting]` |
| Emergency card and 1990 work with the network off | In tests only (#20). `[confirm before submitting]` |
| Synthetic directory rows labelled in the interface | Yes: test "a synthetic row carries a visible label; a real one does not (F3)" in `app/test/features/directory/directory_screen_test.dart`. |
| No outgoing model request carries a name, number or profile id, verified by inspecting it | By unit test. No real request has been captured, and no record shows one sent (#4). `[confirm before submitting]` |
| AI tool list complete | Draft in `ai-tools.md`, with open questions for a person. `[confirm before submitting]` |
| Repo opens logged out; demo runs without a retake; template read by someone else | Not done (#22). `[confirm before submitting]` |
| The submission says plainly that the content is an unreviewed prototype and that its Sinhala and Tamil are agent drafts | In these drafts: section 2 here, and `demo-script.md`. The submission itself is not written (#22). `[confirm before submitting]` |

## 7. Responsible AI

### What the design does

- **The model cannot put words on the screen.** It returns ids from a fixed list. A wrong id gives a wrong answer on the check screen, which the patient can fix (C7). It cannot give invented advice.
- **The model does not decide anything about safety.** Red flags, the next question, the urgency and the place to go are plain code over content in the repo (section 4).
- **Emergencies do not wait for the model or the network.** Typed text is matched for red flags before any call. The emergency card and the 1990 button are built from content inside the app (E1 to E3).
- **No illness is named as a conclusion.** The bundler scans card text against `content/banned-terms.yaml`, and the scenario tests scan every card again (D3). The possible-causes line, the one place a cause's name could appear, is off (D9).
- **The app says what it is.** The home screen says "Suwa Maga is an AI assistant. It does not diagnose and it is not a doctor." The check screen says "I will not name an illness." The outcome card says a doctor has not checked the advice (`app/lib/l10n/app_en.arb`). With Sinhala or Tamil chosen, each of these lines is an AI agent's draft that no native speaker has read (section 2). `[confirm before submitting]`
- **Where a source leaves room, the content takes the more urgent option.** Each such choice is marked in the file (`content/pathways/fever.yaml`, header).
- **Sources are shown.** Each tip shows its source and its published date (H2). Each directory row shows when it was last updated and that it is an example (F2, F3).

### Privacy

**What may reach the model, and what never does (X1, X2).** No record shows a request sent yet, so this describes the code. `[confirm before submitting]`

| Sent | Never sent |
| --- | --- |
| The answer the patient typed, as typed | Name, phone number, email address |
| The app language | Firebase user id, profile id, device id |
| Age band (under 5, 5 to 17, 18 to 64, 65 and over) and sex | Year of birth: it becomes the age band on the phone |
| The id of the question on screen | The Firebase ID token, which holds the user id and the phone number or email |
| The question bank: ids, and the question text, answer labels and synonyms from the content bundle | Earlier assessments |
| When voice is turned on: the recording of the answer | The pregnancy answer |

- The request builder is the only code that builds a request, and only `app/lib/gemini/` talks to Gemini (test "no file outside lib/gemini/ imports firebase_ai").
- The Firebase SDK attaches the signed-in user's ID token to each call. A header allowlist drops it, with any header not on the list (`app/lib/gemini/header_filter.dart`; test "without the filter, firebase_ai would send the patient's ID token").
- **A limit.** The typed answer goes as the patient wrote it. If they type their name or their number into it, that reaches the model. The app does not remove it.

**The profile is stored on the phone (P4, X3).** The name, year of birth, sex and pregnancy answer are kept in the app's own storage on the phone (`shared_preferences`, `app/lib/storage/stores.dart`). No code sends the name, the year of birth or the pregnancy answer anywhere. The sex, and the age band worked out from the year of birth, go to Gemini with each typed answer, and with each spoken one once voice is on (the table above; `_context` in `app/lib/gemini/request_builder.dart`, filled from the profile in `app/lib/flow/patient.dart`). The app's own line promises only this much: "Your name and year of birth stay on this phone." (`profile_stays_on_phone` in `app/lib/l10n/app_en.arb`).

The phone's own backup is the other way the stored profile can leave the phone:

- **Android.** Android's automatic backup copies an app's data to the user's Google Drive unless the app turns it off. Since PR #118 the app turns it off: `android:allowBackup="false"`, with rules that keep every storage area out of cloud backup and out of a transfer to a new phone (`app/android/app/src/main/AndroidManifest.xml`, `app/android/app/src/main/res/xml/data_extraction_rules.xml`; test "the manifest has the microphone, the tel query and backup off" in `app/test/platform/platform_settings_test.dart`). No Android build has been made with these settings, so the Android build tools have not checked them (PR #118, "Not done, and not verified"). `[confirm before submitting]`
- **iPhone.** iOS has no per-app switch to keep this kind of storage (`NSUserDefaults`) out of a device backup. So the profile is part of the user's own iCloud or computer backup of the phone (comment of 5 Dec on #4, from T12). Nothing on `main` changes this; #122 (proposed) tracks it.

**Sign-in.** Once sign-in works, Google's servers hold a sign-in record in the team's Firebase project: the phone number, or the Google account's email, name and photo address. The app's own code reads only the user id and never the email (A2; `app/lib/auth/firebase_auth_service.dart`). M1 has no way to delete that record (A8 is M2). On the phone, the sign-in SDKs keep the signed-in account, email included, in their own storage until sign-out (`docs/architecture.md`, Privacy). `[confirm before submitting]`

**What is kept during an assessment.** The answers, and what the patient typed, are held in memory until the card shows or the patient goes back to the first screen. Nothing is saved or logged (`app/lib/flow/assessment_flow.dart`, class comment).

**Voice, once it is on.** A recording could hold a spoken name. The app's buffer is overwritten with zeros when the call ends (`app/lib/gemini/gemini_answer_extractor.dart`). Copies inside the SDK or the HTTP client are left to the runtime to free, and the test for this does not catch a copy the app itself might keep (#116). `[confirm before submitting]`

**What the patient is told about where an answer goes.** On iPhone, the system's microphone prompt says: "Suwa Maga records your spoken answer and sends it to Google's Gemini service to understand it. The app does not keep the recording." (`app/ios/Runner/en.lproj/InfoPlist.strings`; its Sinhala and Tamil are agent drafts, #50). iOS shows it in the phone's language, not the language chosen in the app, and Android shows its own microphone dialog with no sentence from the app (PR #118). No line inside the app tells the patient that a typed or spoken answer goes to Google's Gemini service (#122, proposed). `[confirm before submitting]`

### Known limits

- **The red-flag matcher reads words, not meaning.** "No chest pain" matches "chest pain" and gives the emergency card (`content/redflags.yaml`, header). This errs towards the emergency unit.
- **It can also miss.** A sign typed in words that no pattern covers is not caught by the typed-text check. It is then caught only if the screening questions are answered that way, or the model maps the words to an answer. Wordings known to be missing, and patterns known to fire on an ordinary sentence, are listed for a native speaker (#50).
- **A baby's age, typed: what the fix cost, and what it still gets wrong.** One red flag is a baby under 2 months old (`rf_young_baby` in `content/redflags.yaml`). Before PR #125, 102 of its patterns carried no number (`weeks old`, and the like in each language), so "my baby is 12 weeks old" gave the emergency card. Now each of those wordings carries its number, 1 to 8 weeks and 1 to 59 days, as a digit and as a word. The matcher has no way to say "a number up to 8", so every number is its own pattern.
  - **The cost.** The rule has 9,674 patterns, where it had 1,008; all 15 rules together have 11,673. `content/redflags.yaml` is 12,983 lines. The content bundle inside the app is 943,818 bytes, where it was 423,712. Two things got slower. Every figure for them is from a laptop or a desktop computer, and none is from a phone. The first is the app's start, which every patient pays every time, not only an under-5: the app builds the matcher before its first screen (`app/lib/main.dart`). The author of PR #125 measured about 110 ms warm and 216 ms cold at the merged version, against 18 and 58 before the PR. Its reviewer measured 210 to 218 ms at the PR's first version against 42 to 53 before, and resident memory after the first answer of 56 MB against 28 MB. The reviewer of PR #129, the PR that brought this draft up to `fac76a6`, measured 217 ms against 59 with the bundles from before and after (its review comment there). The second is the first typed answer of an under-5, when the matcher compiles the rule's patterns: 126 ms at the first version against 12 before (the reviewer of PR #125), 105 ms at the merged version against 29 (its author), and 101 to 104 ms against 28 for an answer in Latin letters (the reviewer of PR #129). By that last measurement alone, the first answer in Sinhala or Tamil script pays once more on top: 128 ms against 33. Each later answer takes 2.2 to 3.2 ms against 0.6 to 0.8 (the author of PR #125), or 1.3 to 2.4 ms against 0.6 to 0.7 (the reviewer of PR #129). **Nobody has measured a phone.** The review of PR #125 expects a low-end phone to be several times slower, at start-up and on that first answer. A comment on #20 adds both timings to the device pass, and the result goes on #127 (proposed). #127 asks for a number range in the pattern syntax, so that one pattern can say "1 to 8 weeks"; it is not for this submission. `[confirm before submitting]`
  - **Still fires for an older baby.** All of these fired before the PR too. In Sinhala and romanised Sinhala, where the number comes after the word for weeks or days, a bare digit fires for 20 to 89 weeks and for 100 to 599 days (and for any longer number that starts with the same digit), because "3" also begins "30"; 9 to 19 weeks and 60 to 99 days fire nothing. In English, Tamil and romanised Tamil a number in words is read by its last word, so "twenty two weeks old" fires. This is over-triage: an older baby is sent to the emergency unit.
  - **Still misses a baby under 2 months.** After the review, the author of PR #125 ran the reviewer's 741 sentences again. By its count, 192 of them are a baby under 2 months that fired before the PR and stopped at its first version; in the merged version 169 fire again and 23 do not. Nobody reviewed that count: it was made on a fix commit, which is not reviewed again, and the reviewer's lists are not in the repo. Two smaller checks were made on the merged files, each with the app's matcher. The agent session that merged the PR ran 99 sentences of its own: 98 did what it expected, and one fired an earlier emergency rule instead (the "Merge decision" comment on PR #125). The reviewer of PR #129 ran 31 sentences on the bundles from before and after, among them "2 n half weeks old", "under 60 days old" and the Sinhala "8-9" days, and found each as this section says. Examples of the 23, as the author lists them: "2 n half weeks old"; an age given as a limit ("under 60 days old"); a Sinhala range such as "8-9" days, which reads as 89; Tamil spellings that are not listed. The PR's own table adds kinds that were not in the reviewer's list: in Sinhala and romanised Sinhala, 1 week or 6 to 9 days typed as a digit with no ending, or with one that is not listed. One Tamil wording, "the baby is N weeks" (`குழந்தைக்கு N வாரம் ஆகிறது`), is left out, because it also fired on the length of an illness; it did not fire before the PR either. The PR's description and its two lists on #50 hold the rest. `[confirm before submitting]`
  - **Where a miss matters most.** In the fever and cough pathways every under-5 is asked the child's age by button, so an age no pattern catches still reaches the emergency band. After "Something else", a complaint in neither pathway gets the not-covered card (see a doctor today) with no age asked, and so does anything typed there with no network. For those sentences the patterns are the only catch.
  - **Who chose.** Two of these were a choice between two errors: letting a bare Sinhala digit fire again, and leaving the Tamil wording out. The agent session that was orchestrating the build made both, as its recommended option, and recorded them on PR #125 so that a person can reverse them. No record shows that a person was asked first. No clinician and no native speaker has read the patterns. `[confirm before submitting]`
- **The Sinhala and Tamil a patient reads were written by an AI, the safety strings included.** That covers the emergency card, the urgency lines, the "this is not a diagnosis" lines and the prototype notice, as well as the questions and answers. A wrong word there could mislead a patient, and no person who speaks either language has read it. L5 and L6 are not met (section 2; #50, #21). `[confirm before submitting]`
- **A baby under 2 months with a fever: the card comes late, and its likely test is a project choice.** Since PR #119, an under-5 answered by buttons is asked the child's age (`fever_child_age` in `content/pathways/fever.yaml`). "Under 2 months" or "I am not sure" ends, on every path, on an outcome card in the emergency band that sends the patient to the emergency unit (`content/scenarios/fever/young_baby.yaml`). That card comes 2 to 5 questions after the answer, because the engine goes on asking until the travel answer settles which test the card names. Nothing asked in between changes the urgency, the place to go or the warning signs (#123, proposed). The likely test on that card, a full blood count, is a choice the file declares: the sources it cites for the band name no blood test for this baby (the comment above `fever_young_baby`). A baby's age typed in a wording the red-flag list has still gives the emergency card at once.
- **A spoken red flag is caught later than a typed one, and not at all if the call fails;** the patient is then asked to tap or type (`docs/architecture.md`, Privacy). Voice is off today.
- **The model could fill an answer the patient never saw asked.** The safeguard is the check screen, which plays back every answer, including those the model filled (C7).
- **The age band comes from the year of birth alone,** so at the edges the app takes the band that escalates earlier (`app/lib/flow/patient.dart`).
- **Pregnancy does not change the red flags** in M1 (R6 is M2).
- **Nothing here has been tried with patients.**

## 8. What is not done

Issue and PR states are as GitHub gave them on 8 Dec 2026, with `main` at `fac76a6`. They move, so check each again. `[confirm before submitting]`

Closed since this draft was first written, each by a merged PR: #112 (PR #118, the platform settings that need no Firebase project), #114 (PR #119, a baby under 2 months with a fever, by buttons), #115 (PR #125, T55: the young-baby patterns) and #124 (PR #126, T57: the app's Sinhala and Tamil strings as agent drafts). #120, a comment in the red-flag file that PR #125 corrected, is closed too. No pull request is open, other than the one for this pass (#128, T58), which changes documents only.

| Not done | Tracked in | What it blocks |
| --- | --- | --- |
| Firebase project, `flutterfire configure`, starting Firebase and App Check in `bootstrap.dart`, the first Android build, the Cloud Build trigger | #4 (T03), open, and no longer labelled `blocked`; needs a person with billing access | Sign-in, every Gemini call, voice, CI |
| iPhone backups include the on-phone profile; no line in the app says a typed or spoken answer goes to Gemini | #122 (proposed) | P4 and X3 on iPhone |
| The emergency-band card for a baby under 2 months with a fever comes 2 to 5 questions after the age answer | #123 (proposed) | |
| Extraction scenarios for the eval | #117 (T56), open and claimed. 186 scenarios are written on the branch `task/117-extraction-scenarios`; no pull request is open for them and nothing is merged. `[confirm before submitting]` | Any figure for how well Gemini reads an answer |
| The first run of the eval against Gemini | #4 (the comment there from T56) | The same figure |
| Spoken Sinhala test, and the decision it feeds (L8) | #12 (T11) | Whether voice ships in Sinhala |
| Running the app on a real Android phone and a real iPhone: offline, Sinhala and Tamil on screen, sign-in, 1990 | #20 (T19) | The demo video |
| A person's translation and check of the app's Sinhala and Tamil strings, which are agent drafts since PR #126; a native speaker's check of the content's Sinhala and Tamil | #50 (proposed). Its comments list the safety strings to read first, and the wordings in the red-flag patterns to judge. Its first comment lists the content files, and leaves to a person whether #50 or a new issue tracks them | L5, which is not met. L1: the strings exist, as drafts; whether that meets it is a person's call (checklist step 13) |
| A native-speaker clinician's review of the translations; the reading-level check | #21 (T20), open and labelled `blocked` | L6, which is not met; H4 |
| The drafted app strings seen on a phone; a layout test in Sinhala or Tamil at phone width for the profile screen, the recording row and sign-in | #20 (T19) for the phone: a comment there adds these screens to the device pass. #130 (proposed) for the tests | Showing the Sinhala or Tamil interface in the video |
| A clinician's sign-off of the clinical content | M2 (T7); no issue | Any real patient use; the possible-causes line |
| Real directory details | No issue | F4: one district covered properly |
| A baby's age, typed: the wordings that still fire for an older baby, and the ones that still miss a young one (section 7) | #50, for a native speaker and a clinician to judge (the two lists there from PR #125) | |
| A number range in the red-flag pattern syntax, to replace the 9,674 listed patterns and to bound a bare Sinhala digit; the cost of those patterns measured on a phone | #127 (proposed) for the range. The measurement has no issue of its own: a comment on #20 adds it to the device pass, and the result goes on #127 | |
| A stricter test that no copy of a recording is kept | #116 (proposed) | |
| A Gemini script that drafts a table from guideline text | #25 (proposed, optional) | |
| The video, the Antigravity screenshot, making the repo public, the form | #22 (T21) | The submission |

Designed and not built, by decision: the proxy and anonymous paths, clinic alerts, more than two kinds of problem, and deleting an account (`docs/requirements-and-ux.md`, M2 rows; `docs/m2-clinic-alerts.md`).

## 9. What the hackathon asks for

**From the public page** (https://hack.devfest.lk, read on 8 Dec 2026):

- A working prototype with "at least one Google AI product at its core". Here that is Gemini on Vertex AI, through Firebase AI Logic. The call is built, and there is no record of it being made (section 4). `[confirm before submitting]`
- A filled-in submission template, a short demo video, and the code. The page does not list the template's fields.
- Every AI tool used, with how it helped: `ai-tools.md`.
- Hosting is not required; a video of it working is enough.
- Submissions close Thu 10 Dec, 23:59. Finalists are announced on 21 Dec and present on 3 Jan.

**Not on the public page.** The page gives no judging criteria, no video length, no rule about a public repo and no bonus points. The repo's own notes (`AGENTS.md`, "Hackathon rules that affect the code"; `docs/architecture.md`, "Build tooling and bonus points") say: "Use of Google AI and technical depth" is 25% of the score; the code must be in a public repo; the video is 3 minutes or less; there are bonus points for building in Google Antigravity, with a screenshot, and for claiming the daily Gemini credits. This draft could not check those against the team dashboard, and does not know the other criteria, the track, or the template's fields. `[confirm before submitting]`

**For "use of Google AI and technical depth", what a judge can check in the code:**

- Structured output with a schema generated per request from the question bank, so the model's output is closed to known ids (`app/lib/gemini/response_schema.dart`).
- One request builder, with a test that only text from the content bundle, the request's fields and the answer are in a request (`app/test/gemini/privacy_test.dart`).
- A header allowlist that drops the ID token the SDK adds (`app/lib/gemini/header_filter.dart`).
- The Vertex AI backend rather than the Developer API, pinned by a test.
- An eval tool that sends the app's own request, prompt and schema to Vertex AI (`tools/eval`). No record shows it run against Gemini. `[confirm before submitting]`

## 10. Every `[confirm before submitting]` in this file

1. All the Sinhala and Tamil, in the app's own strings and in the content, is an AI agent's draft that no native speaker or clinician has read. L5 and L6 are not met. An agent session, not a person, decided that an agent would draft the app's strings, after a person was asked and had not answered (#50, #21, PR #126). Five values changed after the one review, three of which tell a patient when to act.
2. Nobody has recorded running the app on a phone or an emulator, so: Sinhala and Tamil on a real screen, offline use, dialling 1990 and the on-device acceptance tests are unchecked (#20, #4).
3. Firebase is not set up: sign-in does not work, and no Google service is configured (#4).
4. There is no record of Gemini being called, from the app or the eval tool; typed answers are not read; no real request has been captured (#4).
5. There is no figure for Gemini's reading of answers. The extraction scenarios that would produce one are written on a branch, with no pull request open and nothing merged (#117); the first run waits for #4.
6. Voice is off; no record shows spoken Sinhala tested; the stricter test for kept recordings is open (#12, #4, #116).
7. Android backup is turned off in the manifest, and no Android build has been made with it (PR #118, #4). An iPhone backup includes the profile, and no line in the app says where a typed or spoken answer goes (#122).
8. The sign-in record on Google's servers, once sign-in works (#4).
9. The young-baby patterns from PR #125: their cost on a phone is not measured, they still fire for some older babies and miss some young ones, the count of the sentences they still miss is the PR author's and nobody reviewed it, and the two choices between errors were an agent session's, not a person's or a clinician's, with no record that a person was asked (section 7; #20, #127, #50).
10. The test numbers are from `fac76a6`; run them again if `main` has moved (checklist step 12).
11. No record shows the checks running in Cloud Build (#4).
12. The reading-level check is not done (#21).
13. The AI tool list has open questions for a person (see `ai-tools.md`).
14. The repo is private; the video, the screenshot and the form are not done (#22).
15. The judging criteria, the video length, the public-repo rule, the bonus points, the track and the template's fields were not checked against the team dashboard (#22).
16. Every issue and PR state in section 8, and the offline line in section 5 (the first sign-in will need the network), are a snapshot of 8 Dec 2026 at `fac76a6`.
17. PR #125 and PR #126 were each merged after an agent review that said "Needs a person: yes", on standing instructions that only an agent's quotation records (section 2; checklist step 13).
