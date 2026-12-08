# Suwa Maga: submission write-up (draft, in the submission template's shape)

> **A draft for a person to edit, not the submission.** Written on 8 Dec 2026 from `main` at commit `2863cdd`, and brought up to `fac76a6` the same day. A third pass that day put it in the shape of the submission template on the hackathon's challenge page, and brought it up to `main` at commit `d740773`. That pass read the challenge page on 8 Dec 2026, ran the checks again on `d740773`, and read the four pull requests merged since `fac76a6`: #129 and #132 (wording in documents, string descriptions and one test's name), #138 (two sentences in the review rules) and #133 (186 extraction scenarios for the Gemini eval). Those four changed `AGENTS.md`, `docs/architecture.md`, `docs/review-checklist.md`, the descriptions in `app/lib/l10n/app_en.arb`, one test's name, six new files under `content/scenarios/extraction/` and these four drafts (`git diff --name-only fac76a6 d740773` lists those files and nothing else). A claim that rests on anything else stands as it was checked on `2863cdd` or `fac76a6`. Each claim was checked against the code, the content, a test, a record on GitHub or the challenge page, and says where to look. A sentence that depends on work not finished on `d740773`, or that no check proves, ends with `[confirm before submitting]`. The last section lists them all. Before this goes into the form, check each one again, correct the sentence, and only then delete the marker.

**How to read the references.** File paths are in this repo. Ids such as C5 or E3 are requirements in `docs/requirements-and-ux.md`. M1 is the hackathon submission and M2 is what comes after it. `#4` is an issue or pull request in the GitHub repo. "The challenge page" is https://hack.devfest.lk/challenge/, as read on 8 Dec 2026.

**How this file is laid out.** The sections and fields below are the template's, with its names and in its order (the challenge page, "What you submit"). Under each section heading is the criterion the page says that section is scored on. Each field has two parts:

- **For the field:** text to paste into the form.
- **Behind it:** what that text rests on, and where to check it. Paste it too if the form has room.

The challenge page gives no length limit for any field; the form in the portal may have one. If a field is short, cut detail and keep the plain statements: what no clinician has reviewed, what no native speaker has read, and what has never been run. `[confirm before submitting]`

## What the challenge page asks for

Read on 8 Dec 2026: https://hack.devfest.lk/challenge/, and the landing page https://hack.devfest.lk for the time zone. This is a summary in this draft's words. Only the names of the tracks, criteria, sections and fields are the page's own. Read the page itself before submitting, because it can change. `[confirm before submitting]`

**What every project needs.**

- A working prototype with "at least one Google AI product at its core". The page's examples include the Gemini API, Google AI Studio, Vertex AI, Gemma and ADK. Here the product is Gemini on Vertex AI, through Firebase AI Logic. The call is built, and there is no record of it being made ("Google AI products used", below). `[confirm before submitting]`
- A demo video of 3 minutes or less that shows it working.
- The code in a public repository. This repo is private today ("Code repository", below).
- Hosting is not required. The page calls a live link a bonus; it is not one of the two bonus-point questions.
- A team of 2 to 4 people. Teams were locked when registration closed on 5 Dec. Only the team knows how it is registered. `[confirm before submitting]`
- Every AI tool used to build it, listed in the submission. AI coding assistants are allowed. The landing page's FAQ adds that a team should be ready to explain how each tool helped. The list is `ai-tools.md`.
- One submission per team, in the track that fits best. Judges may move it to another track.

**The submission.** One per team, in the hackathon's portal, by Thu 10 Dec, 23:59 (the landing page adds: Sri Lanka time). There is no pitch deck: the page says this template is what judges score, section by section. The top 10 teams are announced as finalists on 21 Dec and showcase at the main conference on 3 Jan.

**How it is judged.** Judges score each criterion from 1 to 5, against the section of the template it covers. The weights add up to 100.

| Criterion | Weight | Template section | What it asks, in short |
| --- | --- | --- | --- |
| Impact and fit to the theme | 25% | Problem and impact | A real problem at the heart of its track, for real people, and a difference that can be measured by that track's measure |
| Use of Google AI and technical depth | 25% | Solution and Google AI | How well the solution uses Google AI, and how solid the technical work is |
| Innovation and originality | 20% | What's new | Whether the idea or the approach is new, or a clear step past existing tools |
| Working prototype | 15% | Working prototype | Whether the prototype works end to end, as the demo video shows it |
| Presentation and clarity | 10% | Overview | Whether the whole submission is clear and complete, and the video tells the story well |
| Responsible AI and what's next | 5% | Responsible AI and what's next | Whether the team has thought about privacy, safety, bias and limits, and has a credible next step |

Two sections are not scored: "Bonus points" and "How you built it". The page says the second is required all the same.

**Bonus points.** There are two, worth +5 each. They are added on top of the judging score, and only once judges have checked the proof. Each is a yes-or-no question in the template with proof attached ("Bonus points", below).

**What the page does not give.** A length limit for any field. Where the video is hosted, or how it is handed in. What counts as proof that the Gemini credits were claimed. Whether the architecture diagram is an image. These are in the portal's form, behind the team's login, which this draft could not read (checklist step 1). `[confirm before submitting]`

The repo's own notes agreed with the page on the 25% weight, the public repo, the 3-minute video and the two bonuses. One line was out of date: it told agents to claim the daily Gemini credits "until 7 Dec". That window is over, and `AGENTS.md` now says so.

## Overview

*Scored on: Presentation and clarity, 10%. The page says this is the first thing judges read, and that presentation is scored on how clear the whole submission and the demo video are.*

### Project name

**For the field:** Suwa Maga

### One-line pitch

**For the field:** Suwa Maga is a prototype phone app for Sri Lanka, in Sinhala, Tamil and English, that asks someone who feels unwell a few questions and says how soon to be seen and where to go, never which illness; no clinician has reviewed its advice yet.

**Behind it.** Each part of the line is in "What you built". Two cautions. The line says "in Sinhala, Tamil and English": all of the Sinhala and Tamil is an AI agent's draft that no native speaker has read ("What you built", Read this first), so do not shorten the line into one that reads as a finished, checked product. And the line does not mention Gemini, because no record shows the Gemini call being made; if that changes, a person can add it. `[confirm before submitting]`

### Track

**For the field:** `[confirm before submitting]` The team chooses the track. This draft does not. The page asks for one submission, in the track that fits best, and says judges may move it.

**Behind it.** The page has four tracks: Government Digitalisation, Sustainability, Language and Local Knowledge, and Future of Work. Two fit this app. For each, the table gives what the page says the track is and what judges look for in it (summarised; the page has the exact words), how the app fits, and what weakens the fit.

| | Government Digitalisation | Language and Local Knowledge |
| --- | --- | --- |
| The track, on the page | Making public services easier to find, understand and use, for citizens and for the people who run them | Sinhala and Tamil AI, translation, and keeping Sri Lanka's local knowledge and history |
| What judges look for, on the page | That it saves citizens time, trips or confusion. That it works for everyone, Sinhala and Tamil speakers and people who are not at ease with technology included. That a public office could realistically adopt it. That it handles personal data carefully. | Sinhala or Tamil that is accurate and natural, code-mixed Singlish or Tanglish included where it fits. Respect for cultural context. How the team checked the quality of the language output. |
| How the app fits | It helps someone decide how soon to be seen and where to go. The places it lists are hospitals in one district, with names and grades taken from a Ministry of Health circular. It is in three languages, with a button for every answer, and its emergency parts need no network. The name and the year of birth stay on the phone, and a test checks that no name, number or id is in a request to the model. | Gemini's one job in the app is to read an answer typed in Sinhala, Tamil, English, romanised Sinhala or Tamil, or a mix, onto fixed answer choices. The content, the app's own strings and the test scenarios are in the three languages, and the scenarios include romanised and code-mixed sentences. |
| What weakens the fit | Every directory row is an example, not real clinic details. No record shows any contact with a public office, so nothing here shows one could adopt it. No trip or time saved has been measured, and the app has not been tried with patients. | This track is judged on the quality of the Sinhala and Tamil and on how it was checked. Here all of it is an AI agent's draft that no native speaker has read, and L5 and L6 are not met. The only checks were AI agents': one translated the safety strings back into English, and another did the same for the Sinhala, Tamil, romanised and code-mixed sentences written for the Gemini eval. There is no figure for how well Gemini reads any of it, because no call has been made. |

"Impact in your track", below, has text for each of the two. Use the one for the track the team picks and delete the other. `[confirm before submitting]`

## Problem and impact

*Scored on: Impact and fit to the theme, 25%. The page asks for a real problem within the track, and the difference the solution makes, measured the way the track cares about.*

### The problem and who it affects

**For the field:** Someone in Sri Lanka who feels unwell has to decide how soon to be seen and where to go. Suwa Maga is for that person, on their own phone, in Sinhala, Tamil or English. This first version has one user: an adult checking their own symptoms. It covers two kinds of problem, fever, and cough or difficult breathing, and it lists hospitals in one district, Anuradhapura. In rural Sri Lanka the person holding the phone is often a son, a daughter or a midwife, not the patient. That path is designed and not built. The repo holds no record of the problem being measured, or of the app being tried with patients. `[confirm before submitting]`

**Behind it.**

- **Who it is for.** M1 has one user: an adult checking their own symptoms on their own phone (`docs/requirements-and-ux.md`, "Who uses it, and in what state"). The same document says that in rural Sri Lanka the person holding the phone is often a son, a daughter or a midwife. That path is designed for M2 and is not built.
- **The state that user is in,** from the same table: unwell, often anxious, sometimes in a queue. That is why the app asks few questions, with large buttons and no jargon.
- **What M1 covers.** Two kinds of problem: fever, and cough or difficult breathing (C9). One district in the directory: Anuradhapura (F4).
- **Figures.** `docs/requirements-and-ux.md` gives three: computer literacy in North Central Province is 24.2%, 17.8% of people aged 60 to 69 use the internet, and about 40% of the country is offline. The document names no source for any of them, and none is in the repo. This draft did not look for one elsewhere. Do not put a figure in the form without its source. `[confirm before submitting]`

### Impact in your track

**For the field:** `[confirm before submitting]` Use the text for the track the team picks.

*If the track is Government Digitalisation:*

Nothing here has been measured, and the app has not been tried with patients. What the app is built to change is the trip. Before a person travels, it says how soon to be seen and at which kind of service, what to bring, and which signs mean the emergency unit now. It is built for the people this track names: it is in Sinhala and Tamil as well as English, every question has buttons so nobody has to type, and the emergency card, the 1990 button, the health tips and the hospital directory need no network. It keeps the name and the year of birth on the phone. Three things stand between this prototype and use by a public office. No clinician has reviewed the content. The Sinhala and Tamil are an AI agent's drafts that no native speaker has read. Every hospital listing is an example. No record shows any contact with a public office.

*If the track is Language and Local Knowledge:*

No person has measured the quality of the language. All of the Sinhala and Tamil, in the app's own strings and in its content, is an AI agent's draft that no native speaker has read. The project's own requirements for a human translation of the safety strings (L5) and a native-speaker clinician's review (L6) are M1 requirements, and neither is met. What the app is built to do in this track is let a person answer in the words they would use: in Sinhala or Tamil script, in romanised Sinhala or Tamil, or mixed with English. Gemini reads that onto fixed answer choices, and danger signs typed in any of those forms are matched by code. The quality was checked so far only by AI agents. One translated the 37 safety strings back into English and found no wrong meaning. Another read the 128 Sinhala, Tamil, romanised and code-mixed sentences written for the Gemini eval back into English. Neither is a native speaker's reading. 612 test scenarios pass with a stand-in for the model, 425 of them typed in Sinhala or Tamil script, romanised or code-mixed. That shows the app's patterns and tables behave as drafted, not that the language is right. There is no figure for how well Gemini reads these answers: 186 sentences are written to measure it, and none has been sent, because no call to Gemini has been made.

**Behind it.** The page asks for impact measured the way the track cares about. There is no measurement to give for either track, and the text says so. What each sentence rests on: the three statements about what is unreviewed are in "What you built", Read this first; the network claim, the 612 scenarios and what they do not show are in "What works today"; the 37 safety strings are in Read this first, point 2; the 186 sentences are in "How you use Google AI", Not measured. The 425 is the sum of the `native`, `romanised` and `code_mixed` counts in the `content/scenarios:` line (248, 167 and 10).

## Solution and Google AI

*Scored on: Use of Google AI and technical depth, 25%. The page asks what was built, and how Google AI does the real work in it.*

### What you built

**For the field:**

Suwa Maga is a phone app: one Flutter codebase for Android and iPhone.

- It opens with a question, "How do you feel today?", not an empty chat box.
- It asks one question at a time, with buttons for the answers. An answer can also be typed. Typed words are checked for danger signs by code. Turning them into an answer is Gemini's one job, and that call is not connected yet.
- Before any result it shows what it understood, and the patient can fix it.
- It ends on a card that says how urgent it is, where to go, what to bring, which test a doctor is likely to ask for, and which signs mean "go to the emergency unit now".
- It never names an illness as its conclusion, and never gives a medicine, a dose, or diet or fluid advice.
- A 1990 ambulance button is on every screen.
- It covers fever, and cough or difficult breathing, and lists hospitals in Anuradhapura district.

It is a prototype, and four things are true of all of it:

1. **The clinical content is not clinically reviewed.** An AI coding agent drafted it from public sources, which each file cites. No clinician has reviewed any of it.
2. **All of the Sinhala and Tamil was written by an AI agent, and no native speaker has read any of it.** That covers the questions and answers, and the app's own buttons, headings and notices, the emergency card among them. The project's own requirements for a human translation of the safety strings (L5) and a native-speaker clinician's review (L6) are M1 requirements, and neither is met. `[confirm before submitting]`
3. **Every hospital listing is an example.** The hospital names are real. The clinic days, hours and services are placeholders.
4. **The Gemini call is built and tested with a stand-in, and no record shows it being made.** No record shows a sign-in, an Android build, or the app running on a phone. `[confirm before submitting]`

It must not be used by real patients.

**Behind it.**

Where each line of the description is in the repo:

- "How do you feel today?", not an empty chat box: C1; `app/lib/features/assessment/home_screen.dart`.
- One question at a time, with buttons: C2, C8.
- The card: D1, D2, D4, D6; `app/lib/features/outcome/outcome_screen.dart`.
- Never an illness as the conclusion, never a medicine, a dose, or diet or fluid advice: D3.
- The 1990 button on every screen: E1; `app/lib/app/shell.dart`.
- One Flutter codebase for Android and iPhone: `app/`. The questions, answers, warning signs, tips and directory are in Sinhala, Tamil and English, and so are the app's own buttons, headings and notices. All of the Sinhala and Tamil is a draft written by an AI agent, and no native speaker has read it (point 2 below). `[confirm before submitting]`

**Read this first: it is a prototype.** These four things are true of everything in this write-up. The first three are about what a patient reads. The fourth is about the build.

1. **The clinical content is an unreviewed prototype.** The red flags, the two symptom tables, the answer wording, the "not covered" card and the health tips were drafted by an AI coding agent from public sources, which each file cites. **No clinician has reviewed any of it** (T2, T7; decided 6 Dec 2026, #76, recorded in PR #79). Every file says so at the top, and in its `reviewed_by` line, which begins `Not clinically reviewed: M1 prototype, drafted from` (`content/redflags.yaml`, `content/not-covered.yaml`, `content/pathways/fever.yaml`, `content/pathways/cough_breathing.yaml`). The app says so too, on every screen that gives advice (D10).
2. **All of the Sinhala and Tamil was written by an AI agent, and no native speaker has read any of it.** There are two parts:
   - The clinical content (questions, answers, warning signs, tips, directory) has Sinhala and Tamil text that an AI agent drafted. It is waiting for a native speaker (#50; L5 and L6 are open).
   - The app's own screen text (buttons, headings, notices) is an AI agent's draft too, since PR #126: 148 strings in each language. Among them are the safety strings: the emergency card, the urgency lines on the outcome card, the "this is not a diagnosis" lines and the prototype notice. Each file says so in its `@@x-status` line (`app/lib/l10n/app_si.arb`, `app_ta.arb`), and a test keeps that line in place (`app/test/features/language/translations_test.dart`). So with Sinhala chosen, a question, its answers and the buttons and headings around them all show in Sinhala, and all of it is a draft.

   **L5 and L6 are M1 requirements, and neither is met.** L5 asks that safety-critical strings be translated by a person. L6 asks that a native-speaker clinician review the translations before shipping. An AI wrote these strings, and no person has checked one (#50, #21). `[confirm before submitting]`

   What was checked, and by whom: the agent that reviewed PR #126 translated all 37 safety strings back into English, in both languages, and found no wrong meaning. Its review says it is not a native speaker, that it cannot settle register, and that it does not stand in for #50, L5 or L6. Five values changed after that review, to wording the reviewer had proposed, and a fix made after a review is not reviewed again. Three of the five tell a patient when to see a doctor or go to the emergency unit. One is a safety string by #124's rule: the Sinhala of the self-care line. Two are the heading over the warning signs on the outcome card, in Sinhala and in Tamil ("Go to the emergency unit now if"): each read "if it is like this" and now reads "if any of these", which spells out what the English leaves implied, and PR #126 and #50 both leave that for a native speaker or a clinician to confirm. The other two are the Tamil profile title and a Sinhala field hint. `[confirm before submitting]`

   What nobody has checked: how either language reads to a native speaker; whether a clinician accepts the safety strings; the reading level; and how any of it looks on a phone. No test draws the profile screen, the recording row (Cancel beside Done) or sign-in in Sinhala or Tamil at phone width (PR #126, "Not verified"; #130, proposed, asks for those tests). Nor has anybody verified the standing instruction on which four pull requests were merged after an agent review that said "Needs a person: yes": PR #125 and PR #126, and since then PR #129 and PR #132, which changed how later reviews check a new string and two sentences of the architecture document. The instruction quoted in each "Merge decision" comment is an agent's quotation of what a person typed in the orchestrator session, and the repo holds no other record of it. `[confirm before submitting]`

   Who decided: the choice to let an agent draft these strings was made on 8 Dec 2026 by the agent session that was orchestrating the build, as its recommended option, after it asked a person and had no answer. It is recorded on #50 and on PR #126 so that a person can reverse it; reverting PR #126 brings back the English copies. `[confirm before submitting]`
3. **Every directory row is an example.** All 10 rows in `content/directory/anuradhapura.csv` are marked `synthetic`. The hospital names and grades are real, from a Ministry of Health circular. The clinic days, hours, services and what to bring are placeholders, because no public source gives them (PR #81). The app labels each row "Example listing: these details are not real" (F3; `directory_synthetic` in `app/lib/l10n/app_en.arb`).
4. **The Google AI call is built, and there is no record of it being made.** Firebase is not set up, so on this commit the app cannot call Gemini, and it skips sign-in (#4). The code also names a model that Google's lifecycle page lists as retired, as #136 records ("Google AI products used"). No record shows the app running on a phone or an emulator (#20). "What works today" and "How you use Google AI" give the detail. `[confirm before submitting]`

It must not be used by real patients. A clinician signs off all clinical content before that (T7, M2).

### Google AI products used

**For the field:** Gemini, on Vertex AI, called from the app through Firebase AI Logic. The call is built and unit-tested, and there is no record of it being made: no Firebase project is set up, and no record shows a call to Gemini from the app or from the eval tool. The model the code names, `gemini-2.5-flash`, is one that Google's model lifecycle page lists as retired, and the change to its replacement is not made yet. `[confirm before submitting]`

**Behind it.**

- **State today.** The Gemini call is built and unit-tested, and there is no record of it being made: no PR, log or issue records a call from the app or from the eval tool. The app as it stands cannot make one. `app/lib/app/bootstrap.dart` does nothing yet, so Firebase is not started, and the repo holds no Firebase project config (#4). PR #38, which added the call, says the model, the location and the request format have not been checked against a live project. `[confirm before submitting]`
- **The model.** `app/lib/gemini/gemini_model.dart` names `gemini-2.5-flash` in the Vertex AI location `asia-south1`, at temperature 0 with no thinking budget. #136 (T62, open and claimed) records that Google's model lifecycle page, read on 8 Dec 2026, lists that model with a retirement date of 20 October 2026, and names `gemini-3.8-flash` or `gemini-3.5-flash-lite` as its replacements. If that is right, the first call from this code fails on the model's name. A comment on #136 records that a person chose `gemini-3.5-flash-lite` on 8 Dec 2026. The quotation in it is an agent session's, and the repo holds no other record of it. The change is not made. By the coding agent's reading of Google's pages (a second comment on #136), pay-as-you-go use of that model is not listed for `asia-south1`, and where a patient's words are processed is left to a person. The same comment says the replacement ignores a custom temperature and takes a thinking level in place of a thinking budget, so those two settings change with the model. No pull request is open for #136. This draft did not read Google's pages itself, and no call has confirmed any of it. Before submitting, read `gemini_model.dart` and #136 again and write here what they say then. `[confirm before submitting]`
- **The route.** Firebase AI Logic with the Vertex AI backend, never the Gemini Developer API (`app/lib/gemini/firebase_gemini_transport.dart`; test "lib/gemini/ uses the Vertex AI backend, never the Gemini Developer API"). The reason given in `docs/architecture.md` is health-data privacy: Vertex AI prompts are not used to train Google's models.

### How you use Google AI

**For the field:**

Gemini has one job. When a patient types an answer, or speaks one, Gemini maps it onto question ids and answer ids the app already knows. One sentence can fill several answers. That is all it does.

- **It returns ids only, through structured output.** The response schema is built for each request from the question bank. It makes each question an enum of that question's own answer ids, so the model cannot return a question or an answer that does not exist. The app then checks every pair against the bank again and drops any that is not in it.
- **It never decides anything about safety, and never writes a word the patient reads.** Judging a danger sign, picking the next question, and deciding the urgency and the place to go are plain Dart code over content in the repo.
- **Danger signs are checked before it is called.** Typed text is matched for danger signs by code first. A hit goes to the emergency card, and the model is never called.
- **Little goes to it.** The answer, the app language, an age band, the sex and the question bank. A test checks that no name, phone number, email, user id or year of birth is in a request, and a header filter drops the sign-in token the SDK would attach.

This describes the code. No record shows the call being made, so there is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers. 186 test sentences are written to measure that, and none has been sent. Voice is off. `[confirm before submitting]`

**Behind it.**

**The one job.** One sentence can fill several answers (C5). The repo's own case is the test scenario `fever_typed_en_several_answers_soon` (`content/scenarios/fever/typed.yaml`). Its sentence is "The fever started this morning. My breathing is fine, there is no bleeding, I am not throwing up, and I passed urine an hour ago." The scenario expects it to fill five answers, for the questions `fever_days`, `breathing_hard`, `bleeding`, `vomits_or_cannot_drink` and `urine_last`. In the test a stand-in returns those five. No record shows what Gemini returns for that sentence. `[confirm before submitting]`

**How the call is built** (`app/lib/gemini/`). The model and the route are under "Google AI products used".

- **Request:** one class, `RequestBuilder`, assembles every request (`request_builder.dart`). It holds the prompt from `content/model/model.yaml` (version `2026-12-05.1`); the language, age band and sex; the id of the question on screen, as a hint; the question bank, with the question text, answer labels and synonyms from the content bundle; and the patient's answer. That text is written in the repo and checked for form by the bundler. Each change to it had one agent review, which does not check question text, answer labels or synonyms against a source (`docs/review-checklist.md`, section 1). No clinician has checked it, and no native speaker has checked its Sinhala and Tamil ("What you built", Read this first).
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

**Not measured.** There is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers. No PR or log records the eval tool (`tools/eval`) being run against Gemini, and PR #38 says it was not.

- **The scenarios for it are on `main` since PR #133** (T56, merged at `d740773`): 186 typed-answer scenarios in six files under `content/scenarios/extraction/`. 58 are in English, 27 each in Sinhala script, Tamil script, romanised Sinhala and romanised Tamil, and 20 are code-mixed. Each is a sentence a patient might type and the answers a careful reader fills from that sentence alone. Eighteen of them say the same thing in each of the five single-language files, so that a first run can compare the languages like with like.
- **An AI agent wrote every sentence and every expected answer.** No clinician and no native speaker has read one. A comment at the top of `tools/eval/lib/scenarios.dart` still calls the expectations "the answers a clinician expects Gemini to fill"; no clinician wrote or read any (#137, proposed, asks for that line to be corrected). The expectations carry no cited source: the review rule that asked for one beside each scenario's `expect` was narrowed for extraction scenarios by PR #138. That was an agent session's choice, and no person was asked (#135; the rule says so in place).
- **None of the 186 has been sent to Gemini.** PR #133 says no call was made. Its own checks echo the expectations back through a stand-in, which shows only that they are well formed. Its author and its reviewer each ran every sentence through the app's red-flag matcher, with scripts kept outside the repo: none fires, so each would reach the model. No test in the repo keeps that so (#137).
- **The first run is a step on #4** (the comment there from T56). It is 186 paid calls, one per scenario, and it needs the model change in #136 first. `[confirm before submitting]`

**For "use of Google AI and technical depth", what a judge can check in the code:**

- Structured output with a schema generated per request from the question bank, so the model's output is closed to known ids (`app/lib/gemini/response_schema.dart`).
- One request builder, with a test that only text from the content bundle, the request's fields and the answer are in a request (`app/test/gemini/privacy_test.dart`).
- A header allowlist that drops the ID token the SDK adds (`app/lib/gemini/header_filter.dart`).
- The Vertex AI backend rather than the Developer API, pinned by a test.
- An eval tool that sends the app's own request, prompt and schema to Vertex AI (`tools/eval`), and 186 scenarios for it. No record shows it run against Gemini. `[confirm before submitting]`

### Architecture

**For the field:**

- **The app** is Flutter, one codebase for Android and iPhone.
- **Clinical content is data, not code.** Each kind of problem has a table: possible causes, a bank of questions with fixed answers, and rows saying which answers support a cause or rule it out. The red flags, the tips and the hospital directory are data in the repo too.
- **A build step checks the content** and refuses to build when a string is missing in one of the three languages, a cause has no urgency, service, likely test or warning sign, or card text contains a term from the project's list of banned wording: illness names as a conclusion, medicines, doses, and diet or fluid advice.
- **All safety logic is plain Dart** with no clock, no randomness and no network: the red-flag matcher, the engine that picks the next question, and the card builder. The same answers always give the same questions and the same card.
- **Gemini sits to one side.** It is called only for a typed or spoken answer, after the red-flag check on typed text, and returns ids only.
- **There is no backend of our own and no database.** The language and the profile are stored on the phone.
- **Offline:** the emergency card, the 1990 button, the tips, the directory and an assessment answered with buttons need no network. Only a typed or spoken answer needs it, and, once sign-in works, the first sign-in. `[confirm before submitting]`

**Behind it.**

- **The app** is Flutter, one codebase for Android and iPhone, with Noto Sans Sinhala and Tamil bundled as fonts (`app/pubspec.yaml`).
- **Clinical content is data, not code.** Each kind of problem has a table: possible causes, a bank of questions with fixed answers, and rows saying which answers support a cause or rule it out (T1; `content/pathways/`). On this commit the fever table has 13 causes, 18 questions and 20 evidence rows, with a cap of 18 question screens; the cough table has 12 causes, 17 questions and 16 evidence rows, with a cap of 17. Each count of questions includes the screening questions the two tables share.
- **The bundler** (`tools/bundle`) refuses to build when a file has no `reviewed_by`, a string is missing in one of the three languages, a cause has no urgency band, service, likely test or warning sign, an id is unknown, or card text contains a term from `content/banned-terms.yaml` (T2, L1, D3, D4, D6). It checks that `reviewed_by` is filled in, not what it says.
- **All safety logic is plain Dart** with no clock, no randomness and no network: the red-flag matcher, the differential engine and the card builder. The same answers always give the same questions and the same card (T4).
- **Stored on the phone, and nowhere else by the app:** the language, and the profile (`app/lib/storage/stores.dart`). There is no backend of our own and no database. Two things worked out from the profile go to Gemini with a typed answer: the age band and the sex ("Risks and safeguards", Privacy).
- **Offline:** the emergency card, the 1990 button, tips, the directory and an assessment answered with buttons need no network (E2, Q3). On this commit only a typed or spoken answer needs it. Once sign-in works, the first sign-in needs it too (`docs/architecture.md`, Offline). `[confirm before submitting]`

The full design is in `docs/architecture.md`.

### Other tools and services

**For the field:**

- **Flutter and Dart**, for the app, the content checker and the eval tool.
- **Firebase Auth**, for sign-in by phone number or Google account, and **Firebase App Check**, to keep the Gemini route for the app alone. Both are in the design. Neither is set up. `[confirm before submitting]`
- **Cloud Build**, to run the checks on every push. The build file is written. No trigger is connected, and no record shows a run. `[confirm before submitting]`
- **GitHub**, for the code, the task issues and the reviews.
- **Flutter packages** the app uses: `go_router` for navigation, `shared_preferences` for the profile on the phone, `url_launcher` for the 1990 dial, `record` for the microphone (voice is off), `google_sign_in`, and `http`.
- **Fonts:** Noto Sans Sinhala and Noto Sans Tamil, bundled in the app.
- The AI tools used to build it are under "How you built it".

**Behind it.**

- **Google services the design uses:** Firebase Auth for sign-in, Firebase App Check to keep the Gemini route for the app alone, Firebase AI Logic, and Gemini on Vertex AI (`docs/architecture.md`). No record shows any of them set up: there is no Firebase project config in the repo, and `firebase_app_check` is a dependency that no code calls (#4). `[confirm before submitting]`
- **Cloud Build:** `cloudbuild.yaml` is written, and connecting the trigger to the repo is an open item on #4. `[confirm before submitting]`
- **The packages** are the `dependencies` in `app/pubspec.yaml`, each imported somewhere under `app/lib/`. The fonts are in the same file.

### Architecture diagram

**For the field:** `[confirm before submitting]` The page does not say whether this field takes an image, a link or text; the form in the portal will. A person supplies the diagram in the form it asks for. Two sources are in the repo:

- The text diagram below. It shows what runs today, apart from the Gemini step, which is built and not connected.
- Two diagrams in `docs/architecture.md`, "Components" and "Deployment", written in Mermaid, which GitHub draws on the file's page. Both show Firebase Auth, App Check, Firebase AI Logic and Gemini as parts of the running system, and "Deployment" also shows Cloud Build and Firebase App Distribution. None of those is set up. If one of them goes into the form, mark those parts "designed, not set up", or say so in the caption.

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

## What's new

*Scored on: Innovation and originality, 20%. The page asks why this is more than a copy of something that exists.*

### What makes it different

**For the field:**

The approach is the new part: the model reads, and never writes or decides.

- **The model cannot talk to the patient.** In a chat assistant the model writes the reply. Here Gemini returns only ids from a fixed list, and every word on screen comes from content in the repo. So the app cannot show invented advice, and "never names an illness" holds by design, not by a prompt.
- **The clinical reasoning is a table, not a prompt.** For each kind of problem there is a table of possible causes, a question bank, and rows saying which answers support a cause or rule it out. Plain code picks each next question from it. The table is data that a clinician could read and correct, though none has yet, and the same answers always give the same questions and the same card.
- **Danger signs do not wait for AI or for a network.** They are matched by code on the typed words, in Sinhala, Tamil, English and romanised text, before any model call. The emergency card and the 1990 button work with no network.
- **The build refuses unsafe wording.** A check stops card text that contains a term from a list of banned wording: illness names as a conclusion, medicines, doses, and diet or fluid advice. A list catches only the terms on it.
- **It starts with a question and buttons, not an empty chat box,** for someone who is unwell and may not type easily.

This compares the design with a chat-style assistant in general. This draft did not survey existing apps, so it makes no claim about any named product. The tables and patterns are an AI agent's drafts that no clinician has reviewed, and the Sinhala and Tamil patterns are drafts no native speaker has read. What is new here is the design, not proven clinical content. `[confirm before submitting]`

**Behind it.** The idea is stated in `docs/architecture.md`, "The idea". The closed schema is `app/lib/gemini/response_schema.dart`. The tables are `content/pathways/`, and the engine that reads them is `app/lib/engine/differential/table_differential_engine.dart`. The red-flag check before any call is `_onTyped` in `app/lib/flow/assessment_flow.dart`. The wording check is the bundler's scan against `content/banned-terms.yaml`; a list catches only the terms on it. The opening question and the buttons are UX principles 3 and 4 in `docs/requirements-and-ux.md`. "Risks and safeguards" says where each of these falls short.

## Working prototype

*Scored on: Working prototype, 15%. The page asks to show it working, says it does not need to be hosted, and says a demo video of the real prototype is enough. The criterion asks whether the prototype works end to end, as the demo video shows it.*

With Firebase not set up, a video of `main` cannot show the Gemini call or a sign-in (`demo-script.md`, recording A). A person decides whether to submit on that footing (checklist, "The decision that shapes the rest"). `[confirm before submitting]`

### Demo video

**For the field:** `[confirm before submitting]` The link to the video. It is not recorded yet. A person records it from `demo-script.md` and puts the link here.

**Behind it.** The page asks for a video of 3 minutes or less that shows the real prototype working. It does not say where to host the video or how to hand it in; the portal's form will (checklist steps 1 and 11). No record shows the app running on a phone, so every shot is untried (#20).

### Code repository

**For the field:** https://github.com/JanakaSandaruwan/suwa-maga `[confirm before submitting]`

**Behind it.** The repo is private today (`gh repo view`, 8 Dec 2026). The page asks for the code in a public repository. Making it public is a person's step, after reading what becomes visible (checklist step 14). Then check that the link opens in a browser that is not signed in (#22).

### Live link

**For the field:** `[confirm before submitting]` None today. Leave the field empty unless a person publishes a build and has tried it.

**Behind it.** The app is a phone app and is not hosted anywhere. No PR records an Android build, so there is no file to share either. The page says hosting is not required.

### What works today

**For the field:**

"Works" below means: the code is on `main`, and automated tests pass on a laptop. **Nobody has recorded running the app on a phone or an emulator yet.** No record shows an Android build, a sign-in or a call to Gemini. `[confirm before submitting]`

| Part | State at `d740773` |
| --- | --- |
| Choosing a language: three buttons, each in its own script; saved; changeable from every screen | Works. With Sinhala or Tamil chosen, the app's own strings show in that language, as agent drafts no native speaker has read. `[confirm before submitting]` |
| Profile: name, year of birth, sex, and a pregnancy question where relevant; stored on the phone; can be changed | Works. |
| Sign-in by phone number or Google account | **Does not work yet.** The code and its tests exist, but Firebase is not set up, so the app skips sign-in: first open goes language, profile, home. `[confirm before submitting]` |
| Assessment answered with buttons, for fever and for cough or difficult breathing | Works, with no network and no model call. |
| Red flags: 15 rules, checked on every answer, and on typed text before any model call | Works. The check on typed text needs no network. |
| Typed answers read by Gemini | **Does not work yet.** The request builder, schema, parser and transport are written and unit-tested. With Firebase not started every call fails, and the screen asks the patient to tap a choice or type again. The model the code names is listed as retired (#136). `[confirm before submitting]` |
| Spoken answers | **Off.** No record shows spoken Sinhala tested. Voice needs the Gemini call, so it also waits for the Firebase setup. `[confirm before submitting]` |
| "This is what I understood": every answer played back before any result, and fixable | Works. |
| Outcome card, and "Show this to the doctor" | Works. |
| Possible-causes line | Built, and switched off, because no clinician has signed it off. |
| "I cannot check this kind of problem yet" card, with warning signs and the OPD | Works. |
| Emergency card and the 1990 button | Works in tests. No record shows 1990 dialled from the app on a real phone. `[confirm before submitting]` |
| Health tips: 11 tips in two topics, each with its source and the date it was published | Works, with no network. |
| Directory: 10 listings for 9 hospitals in Anuradhapura district, each with a last-updated date | Works, with no network. Every row is an example. |
| "This is a test version. A doctor has not checked this advice yet." on the outcome card, the not-covered card and the tips screen | Works, in the three languages. The Sinhala and Tamil of the notice are agent drafts no native speaker has read. `[confirm before submitting]` |
| Past assessments | Not kept at all. |

**How it was tested.** On a laptop, at commit `d740773`: 1630 automated tests pass. Among them, 612 scenarios each run one patient through the real app and the real content, and every one ends on the urgency it expects; all 373 that expect the emergency card reach it. These are not accuracy figures. A stand-in plays Gemini in every run. An AI agent, not a clinician, set the expected results. The typed sentences in Sinhala and Tamil are an AI agent's drafts. And a laptop is not a phone. `[confirm before submitting]`

**Behind it.**

**Where to check each row of the table.**

| Part | Requirements | Where to check |
| --- | --- | --- |
| Choosing a language | L2, L3 | `app/lib/features/language/`, `app/test/app/router_test.dart`, `app/test/features/language/translations_test.dart` |
| Profile | P1 to P4 | `app/lib/features/onboarding/profile_screen.dart`, `app/lib/storage/stores.dart`. "Risks and safeguards", Privacy, says which parts of it go with a typed answer. |
| Sign-in | A1 | `app/lib/app/bootstrap.dart` (does nothing yet), `app/lib/features/onboarding/onboarding.dart`, test "a first open before Firebase starts (T03) goes language, profile, home" in `app/test/features/onboarding/redirect_test.dart` |
| Assessment answered with buttons | C2, C9 | Test "reaches the card with no network and no model call (Q3)" in `app/test/flow/assessment_flow_test.dart`; the scenario runs below |
| Red flags | R1 to R5, E3 | `content/redflags.yaml`, `app/lib/engine/redflags/`, test "typed text is checked before any model call; a hit never reaches the model" in `app/test/flow/assessment_flow_test.dart` |
| Typed answers read by Gemini | C3 to C6 | `app/lib/main.dart` (the comment on `extractor:`), `app/lib/gemini/` |
| Spoken answers | C3, L8 | `app/lib/main.dart` does not turn voice on, and no record shows spoken Sinhala tested (#12). Voice needs the Gemini call, so it also waits for #4 and #136. Both platforms declare the microphone since PR #118. Test "with content.json, the flow over it, voice off" in `app/test/flow/main_test.dart`; `app/test/platform/platform_settings_test.dart` |
| "This is what I understood" | C7 | `app/lib/features/assessment/check_screen.dart` |
| Outcome card, and "Show this to the doctor" | D1 to D7 | `app/lib/features/outcome/` |
| Possible-causes line | D9 | `show_possible_causes: false` in both tables: `content/pathways/*.yaml`, `app/lib/features/outcome/possible_causes_line.dart` |
| "I cannot check this kind of problem yet" card | C10 | `content/not-covered.yaml` |
| Emergency card and the 1990 button | E1 to E3 | `app/lib/features/emergency/`, test "dials on the tap itself, with nothing awaited first (E3)" in `app/test/features/emergency/call_1990_button_test.dart` |
| Health tips | H1 to H3 | `content/tips/`, `app/lib/features/tips/tips_screen.dart` |
| Directory | F1 to F3, Q3 | `content/directory/anuradhapura.csv`, `app/lib/features/directory/directory_screen.dart`. The teaching hospital has one listing for its OPD and one for its emergency unit. |
| The test-version notice | D10 | `app/lib/features/outcome/prototype_notice.dart`, `app/test/features/outcome/prototype_notice_test.dart`. The notice is not on the emergency card. |
| Past assessments | X3 | A store for them exists, and nothing calls it: `createSessionStore` in `app/lib/storage/stores.dart` |

Nobody has recorded running the app on a phone or an emulator yet (comment of 5 Dec on #4; the device pass is #20). PR #118 records one build for the iOS simulator, with nothing run on it. No PR records an Android build. `[confirm before submitting]`

**The numbers.** All numbers below are from one run on 8 Dec 2026, on a laptop, at commit `d740773`, with Flutter 3.50.1. They are a snapshot of `main` at that commit, which has T56 (PR #133), T58 (PR #129), T59 (PR #132) and T60 (PR #138) in it. The agent session that merged PR #133 ran the same checks before merging, on the PR's head `928a558`: its "Merge note" comment records the same content version, test counts and scenario totals. Any later merge can change them. Checklist step 12 has a person run the checks again, and replace these numbers, before submitting. `[confirm before submitting]`

**The content build.** From `tools/bundle`, `flutter pub get` then `dart run bin/bundle.dart`:

```text
Wrote …/app/assets/content.json: content version 5d13e32818cf74fe, 2 presentations (0 errors, 0 warnings, 0 notices).
```

The file it wrote is 943,818 bytes. The version and the size are the same as at `fac76a6`: no merge since then changed a file the bundle is built from. At `2863cdd` the file was 423,712 bytes: the difference is the red-flag patterns PR #125 added ("Risks and safeguards", Known limits).

**The app's tests.** From `app/`, with `build/unit_test_assets` deleted first, `flutter pub get` then `flutter test`:

```text
fixtures: routing 31 of 31 (100%); red flags 11 of 11 (100%); buttons 19 of 19 (100%); english 6 of 6 (100%); native 2 of 2 (100%); romanised 2 of 2 (100%); code_mixed 2 of 2 (100%); every red-flag rule has a scenario
content/scenarios: routing 612 of 612 (100%); red flags 373 of 373 (100%); buttons 81 of 81 (100%); english 106 of 106 (100%); native 248 of 248 (100%); romanised 167 of 167 (100%); code_mixed 10 of 10 (100%); tag code_mixed 8 of 8 (100%); every red-flag rule has a scenario
03:16 +1630: All tests passed!
```

The first two lines are printed part-way through the run, by the two tests that score routing. The last is the total: 1630 tests, in 3 minutes 16 seconds. The count and the scenario line are the same as at `fac76a6`: the four merges since then added no test, and the 186 extraction scenarios of PR #133 are not in these numbers, because the app's scenario tests skip an `extraction:` list. At `2863cdd` the total was 1509 tests: PR #125 added 119 scenarios and PR #126 added two tests.

`flutter analyze` reports "No issues found!" in `app/` and in `tools/bundle/`, and the bundler's own tests end `+134: All tests passed!`.

From `app/`, `dart run test/features/language/translations.dart` prints its header line and then `0 strings are still English copies.` That shows each Sinhala and Tamil app string has a draft. It shows nothing about whether the draft is right ("What you built", Read this first).

**What the `content/scenarios:` line means.** Apart from the extraction scenarios, `content/scenarios/` holds 612 scenarios. Each is one patient: an age band, a sex, a language, the buttons they tap or a sentence they type, and the card the scenario expects, with the source for that expectation beside it. The test runs every scenario through the real app (router, screens, flow, red-flag matcher, engine and card builder) over the real content (`app/test/scenarios/support/runner.dart`).

- `routing 612 of 612`: every scenario ended on the urgency band it expects. The test fails below 90% overall or in any one script (`routingThreshold` in `app/test/scenarios/support/suite.dart`).
- `red flags 373 of 373`: every scenario that expects the emergency card reached it. Here the bar is 100%: one miss fails the run.
- `buttons`, `english`, `native`, `romanised`, `code_mixed`: the same count split by how the patient answered. "Native" is Sinhala or Tamil script.
- `every red-flag rule has a scenario`: each of the 15 rules fires in at least one scenario. A rule with none fails the run (PR #108).

Every scenario run is also checked for the rules listed at the top of `app/test/scenarios/support/checks.dart`. Among them: it ends on a card (D1); typed text is matched for red flags before any model call (E3); a must-not-miss cause is dropped only by a row that rules it out; possible causes appear only where the switch is on, and it is off in both tables (D9); every card string comes from the content, and none contains a banned term (D3); a captured model request carries the age band, sex and language and no name or year of birth (X1, X2). Each scenario is run twice and the two runs must match (T4).

**What these numbers do not show.** They are not an accuracy figure for the app or for Gemini.

- **Gemini is not in them.** In every run a stand-in plays the model and returns the answers the scenario file says the model should read. The numbers show that the red-flag patterns fire on the typed sentences and that the tables route as written. They say nothing about how well Gemini reads an answer ("How you use Google AI", Not measured).
- **The expected cards were not set by a clinician.** They were drafted from the cited sources by the same AI-assisted process that drafted the tables. 100% means the app does what the drafted content says. It does not mean the content is clinically right.
- **The typed sentences are drafts.** The Sinhala, Tamil and romanised sentences were written by an AI agent, not collected from patients, and no native speaker has checked them (#50).
- **Three scenarios record a known error on purpose.** They expect the emergency card for a baby of 30 weeks or 100 days whose age is typed in Sinhala or romanised Sinhala (the three ids ending `_over_triage` in `content/scenarios/redflags/redflags.yaml`). They pass because the app does send that baby to the emergency unit, which PR #125 chose over missing a younger one ("Risks and safeguards", Known limits). So 100% here includes three results that are more urgent than the rule means to be.
- **The screens are drawn in a test font.** Since PR #126 the layout tests that run in Sinhala or Tamil draw the drafted strings. Flutter's test font draws one square for each character, so a pass shows that a long line wraps without overflowing. It says nothing about real glyphs, stacked vowel signs or real line breaks (PR #126, the review's "Fit").
- **A laptop is not a phone.** These are widget tests on a development machine (#20).

**Other tests worth knowing.**

- `app/test/gemini/privacy_test.dart`: a request "carries no name, phone, email, uid, profile id, device id, year of birth or history", and a call's headers "carry no ID token, uid, phone, email or other identifier".
- `app/test/features/language/translations_test.dart`: each of the two string files "is marked as an agent draft that no native speaker or clinician has checked (L5, L6)". The marker cannot be dropped without changing this test.
- `app/integration_test/app_test.dart`: the acceptance list as taps on the real buttons, written to run on a phone. It has run on the laptop only, over a fixture bundle (`app/test/scenarios/acceptance_widget_test.dart`). `[confirm before submitting]`
- Several pull requests record breaking the code on purpose to see a test fail, for example 57 deliberate breakages of the engine rules in PR #37. Those are the PRs' own reports; this draft did not repeat them.

**Not run for this draft.** `tools/eval`'s own `flutter analyze` and `flutter test`. The reviewer of PR #133 ran them on that PR's commit `d9c7402`, and records "No issues found!" and `+22: All tests passed!`. No merge has changed a file under `tools/` since `7fc891c` (`git diff --name-only 7fc891c d740773 -- tools/` lists none), and those checks were not run on `d740773` for this draft. Those tests read their own fixtures, not `content/scenarios/`, and make no Gemini call.

**No record of a run.** Cloud Build: `cloudbuild.yaml` is written, and connecting the trigger to the repo is an open item on #4. `[confirm before submitting]`

**Where the acceptance list stands** (`docs/requirements-and-ux.md`, "Acceptance criteria"):

| Line | State |
| --- | --- |
| Every M1 requirement implemented or waived in writing | No. "What's next" lists what is open. |
| `reviewed_by` in the prototype form, and one agent review of each file against its source | Yes. The reviews are on PRs #81, #84, #85 and #86; the later content PRs (#99, #105, #110, #119, #125, #133) each had one agent review too. An AI agent did them, not a clinician. On #81 the reviewer could not open the sources, and a second agent session recorded the check against them. The expectations in #133's extraction scenarios cite no source, by the rule PR #138 changed ("How you use Google AI", Not measured). |
| Red-flag scenarios at 100% | Yes: `red flags 373 of 373`. Three of them record over-triage on purpose (above). |
| No output names a condition outside the possible-causes line; no dose, medicine, diet or fluid advice | Checked on every scenario card and by the bundler, against `content/banned-terms.yaml`. A list catches only the terms on it, and its Sinhala and Tamil entries await a native speaker (#21). |
| Routing agrees with the expected band on at least 90% | Yes: `routing 612 of 612`, with the limits above. |
| Same answers, same questions and card | Yes: each scenario is run twice and compared. |
| No must-not-miss cause dropped without a row that rules it out | Yes: checked on every scenario run. |
| Possible-causes line off in every presentation | Yes. |
| Prototype notice on every advice screen | Yes, in the three languages. Its Sinhala and Tamil are agent drafts no native speaker has read ("What you built", Read this first). `[confirm before submitting]` |
| Romanised and code-mixed input passes at the same rate | For red-flag matching and routing with a stand-in model: `romanised 167 of 167`, `code_mixed 10 of 10`. For Gemini itself: not measured. The 186 scenarios for it are written (PR #133) and none has been sent (#4). `[confirm before submitting]` |
| Phone and Google sign-in complete; the profile saves and reloads | Sign-in: not done (#4, #20). The profile saving is tested with fakes only. `[confirm before submitting]` |
| Choices render, with text and voice reachable on every question | Text: yes. Voice: off. `[confirm before submitting]` |
| Sinhala and Tamil render on a real Android device | Not done (#20). The fonts are bundled, and `app/test/features/language/script_fonts_test.dart` checks on the laptop that they have a glyph for every character the app's strings use. Nobody has seen the drafted app strings on a phone or an emulator. `[confirm before submitting]` |
| Reading level checked in three languages | Not done (#21). `[confirm before submitting]` |
| Emergency card and 1990 work with the network off | In tests only (#20). `[confirm before submitting]` |
| Synthetic directory rows labelled in the interface | Yes: test "a synthetic row carries a visible label; a real one does not (F3)" in `app/test/features/directory/directory_screen_test.dart`. |
| No outgoing model request carries a name, number or profile id, verified by inspecting it | By unit test. No real request has been captured, and no record shows one sent (#4). `[confirm before submitting]` |
| AI tool list complete | Draft in `ai-tools.md`, with open questions for a person. `[confirm before submitting]` |
| Repo opens logged out; demo runs without a retake; template read by someone else | Not done (#22). `[confirm before submitting]` |
| The submission says plainly that the content is an unreviewed prototype and that its Sinhala and Tamil are agent drafts | In these drafts: "What you built" here, and `demo-script.md`. The submission itself is not written (#22). `[confirm before submitting]` |

## Responsible AI and what's next

*Scored on: Responsible AI and what's next, 5%. The page asks for the risks the team has thought about, and where this goes from here. The criterion names privacy, safety, bias and limitations, and a credible next step.*

### Risks and safeguards

**For the field:**

**Safeguards in the design**

- **The model cannot put words on the screen.** It returns ids from a fixed list. A wrong id gives a wrong answer on the check screen, which the patient can fix. It cannot give invented advice.
- **The model decides nothing about safety.** Danger signs, the next question, the urgency and the place to go are plain code over content in the repo.
- **Emergencies do not wait for the model or the network.** Typed text is matched for danger signs before any call. The emergency card and the 1990 button are built from content inside the app.
- **No illness is named as a conclusion,** and no medicine, dose, or diet or fluid advice is given. A build check and the scenario tests scan every card against a list of banned terms. A list catches only the terms on it.
- **The app says what it is:** an AI assistant, not a doctor, and a test version whose advice a doctor has not checked.
- **Privacy.** The profile is stored on the phone. With a typed answer go the answer itself, the app language, an age band, the sex and the question bank. The name, phone number, email, user id and year of birth are never sent, and the sign-in token the SDK would attach is dropped.

**Known risks and limits**

- **The clinical content is not clinically reviewed.** An AI agent drafted it from cited public sources, and no clinician has read it. It must not be used by real patients.
- **The Sinhala and Tamil a patient reads were written by an AI, the safety strings included,** and no native speaker has read them. A wrong word there could mislead a patient. The project's own requirements for a human translation (L5) and a native-speaker clinician's review (L6) are M1 requirements, and neither is met. `[confirm before submitting]`
- **The danger-sign check reads words, not meaning.** "No chest pain" matches "chest pain" and gives the emergency card. It can also miss a sign typed in words that no pattern covers.
- **A baby's age, typed, is read badly at the edges.** Some older babies are sent to the emergency unit, and some wordings for a baby under 2 months are missed. `[confirm before submitting]`
- **Bias is not measured.** There is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers against English ones, so nobody can say the app serves each language equally. Sentences are written to compare them like with like, and none has been sent. `[confirm before submitting]`
- **What a patient types goes to the model as typed.** If they type their name or number into an answer, the app does not remove it.
- **Where a patient's words would be processed is not settled.** The model the code names is listed as retired, and its replacement may not be offered on the same terms in the location the code names. `[confirm before submitting]`
- **On iPhone, the phone's own backup includes the stored profile,** and no line in the app tells the patient that a typed or spoken answer goes to Google's Gemini service. `[confirm before submitting]`
- **Nothing has been tried on a phone or with patients.** No record shows a Gemini call, a sign-in, an Android build or a run on a phone. `[confirm before submitting]`

**Behind it.**

#### What the design does

- **The model cannot put words on the screen.** It returns ids from a fixed list. A wrong id gives a wrong answer on the check screen, which the patient can fix (C7). It cannot give invented advice.
- **The model does not decide anything about safety.** Red flags, the next question, the urgency and the place to go are plain code over content in the repo ("How you use Google AI").
- **Emergencies do not wait for the model or the network.** Typed text is matched for red flags before any call. The emergency card and the 1990 button are built from content inside the app (E1 to E3).
- **No illness is named as a conclusion.** The bundler scans card text against `content/banned-terms.yaml`, and the scenario tests scan every card again (D3). The possible-causes line, the one place a cause's name could appear, is off (D9).
- **The app says what it is.** The home screen says "Suwa Maga is an AI assistant. It does not diagnose and it is not a doctor." The check screen says "I will not name an illness." The outcome card says a doctor has not checked the advice (`app/lib/l10n/app_en.arb`). With Sinhala or Tamil chosen, each of these lines is an AI agent's draft that no native speaker has read ("What you built", Read this first). `[confirm before submitting]`
- **Where a source leaves room, the content takes the more urgent option.** Each such choice is marked in the file (`content/pathways/fever.yaml`, header).
- **Sources are shown.** Each tip shows its source and its published date (H2). Each directory row shows when it was last updated and that it is an example (F2, F3).

#### Privacy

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

**Where the text is processed.** The code names the Vertex AI location `asia-south1` (Mumbai), for a model that Google's lifecycle page lists as retired ("Google AI products used"). For the replacement, the reading of Google's pages recorded on #136 is that pay-as-you-go use is listed only for `global`, `us` and `eu`, and that `global` gives no promise of where the text is processed. Which location to use is a person's decision, and it is not made (#136). Until it is, this write-up cannot say where a patient's words would be processed. `[confirm before submitting]`

**The profile is stored on the phone (P4, X3).** The name, year of birth, sex and pregnancy answer are kept in the app's own storage on the phone (`shared_preferences`, `app/lib/storage/stores.dart`). No code sends the name, the year of birth or the pregnancy answer anywhere. The sex, and the age band worked out from the year of birth, go to Gemini with each typed answer, and with each spoken one once voice is on (the table above; `_context` in `app/lib/gemini/request_builder.dart`, filled from the profile in `app/lib/flow/patient.dart`). The app's own line promises only this much: "Your name and year of birth stay on this phone." (`profile_stays_on_phone` in `app/lib/l10n/app_en.arb`).

The phone's own backup is the other way the stored profile can leave the phone:

- **Android.** Android's automatic backup copies an app's data to the user's Google Drive unless the app turns it off. Since PR #118 the app turns it off: `android:allowBackup="false"`, with rules that keep every storage area out of cloud backup and out of a transfer to a new phone (`app/android/app/src/main/AndroidManifest.xml`, `app/android/app/src/main/res/xml/data_extraction_rules.xml`; test "the manifest has the microphone, the tel query and backup off" in `app/test/platform/platform_settings_test.dart`). No Android build has been made with these settings, so the Android build tools have not checked them (PR #118, "Not done, and not verified"). `[confirm before submitting]`
- **iPhone.** iOS has no per-app switch to keep this kind of storage (`NSUserDefaults`) out of a device backup. So the profile is part of the user's own iCloud or computer backup of the phone (comment of 5 Dec on #4, from T12). Nothing on `main` changes this; #122 (proposed) tracks it.

**Sign-in.** Once sign-in works, Google's servers hold a sign-in record in the team's Firebase project: the phone number, or the Google account's email, name and photo address. The app's own code reads only the user id and never the email (A2; `app/lib/auth/firebase_auth_service.dart`). M1 has no way to delete that record (A8 is M2). On the phone, the sign-in SDKs keep the signed-in account, email included, in their own storage until sign-out (`docs/architecture.md`, Privacy). `[confirm before submitting]`

**What is kept during an assessment.** The answers, and what the patient typed, are held in memory until the card shows or the patient goes back to the first screen. Nothing is saved or logged (`app/lib/flow/assessment_flow.dart`, class comment).

**Voice, once it is on.** A recording could hold a spoken name. The app's buffer is overwritten with zeros when the call ends (`app/lib/gemini/gemini_answer_extractor.dart`). Copies inside the SDK or the HTTP client are left to the runtime to free, and the test for this does not catch a copy the app itself might keep (#116). `[confirm before submitting]`

**What the patient is told about where an answer goes.** On iPhone, the system's microphone prompt says: "Suwa Maga records your spoken answer and sends it to Google's Gemini service to understand it. The app does not keep the recording." (`app/ios/Runner/en.lproj/InfoPlist.strings`; its Sinhala and Tamil are agent drafts, #50). iOS shows it in the phone's language, not the language chosen in the app, and Android shows its own microphone dialog with no sentence from the app (PR #118). No line inside the app tells the patient that a typed or spoken answer goes to Google's Gemini service (#122, proposed). `[confirm before submitting]`

#### Bias

Nothing here measures it. The one place a language model acts is reading an answer, and a model can read one language or one way of writing better than another. The extraction scenarios of PR #133 are built to show that: eighteen sentences say the same thing in English, Sinhala script, Tamil script, romanised Sinhala and romanised Tamil, with the same expected answers. None has been sent ("How you use Google AI", Not measured). The red-flag patterns do not behave the same in each language either. Known limits, below, gives cases where a baby's age typed in Sinhala fires differently from the same age typed in English or Tamil, and #50 lists wordings known to be missing, for a native speaker to judge. `[confirm before submitting]`

#### Known limits

- **The red-flag matcher reads words, not meaning.** "No chest pain" matches "chest pain" and gives the emergency card (`content/redflags.yaml`, header). This errs towards the emergency unit.
- **It can also miss.** A sign typed in words that no pattern covers is not caught by the typed-text check. It is then caught only if the screening questions are answered that way, or the model maps the words to an answer. Wordings known to be missing, and patterns known to fire on an ordinary sentence, are listed for a native speaker (#50).
- **A baby's age, typed: what the fix cost, and what it still gets wrong.** One red flag is a baby under 2 months old (`rf_young_baby` in `content/redflags.yaml`). Before PR #125, 102 of its patterns carried no number (`weeks old`, and the like in each language), so "my baby is 12 weeks old" gave the emergency card. Now each of those wordings carries its number, 1 to 8 weeks and 1 to 59 days, as a digit and as a word. The matcher has no way to say "a number up to 8", so every number is its own pattern.
  - **The cost.** The rule has 9,674 patterns, where it had 1,008; all 15 rules together have 11,673. `content/redflags.yaml` is 12,983 lines. The content bundle inside the app is 943,818 bytes, where it was 423,712. Two things got slower. Every figure for them is from a laptop or a desktop computer, and none is from a phone. The first is the app's start, which every patient pays every time, not only an under-5: the app builds the matcher before its first screen (`app/lib/main.dart`). The author of PR #125 measured about 110 ms warm and 216 ms cold at the merged version, against 18 and 58 before the PR. Its reviewer measured 210 to 218 ms at the PR's first version against 42 to 53 before, and resident memory after the first answer of 56 MB against 28 MB. The reviewer of PR #129, the PR that brought this draft up to `fac76a6`, measured 217 ms against 59 with the bundles from before and after (its review comment there). The second is the first typed answer of an under-5, when the matcher compiles the rule's patterns: 126 ms at the first version against 12 before (the reviewer of PR #125), 105 ms at the merged version against 29 (its author), and 101 to 104 ms against 28 for an answer in Latin letters (the reviewer of PR #129). By that last measurement alone, the first answer in Sinhala or Tamil script pays once more on top: 128 ms against 33. Each later answer takes 2.2 to 3.2 ms against 0.6 to 0.8 (the author of PR #125), or 1.3 to 2.4 ms against 0.6 to 0.7 (the reviewer of PR #129). **Nobody has measured a phone.** The review of PR #125 expects a low-end phone to be several times slower, at start-up and on that first answer. A comment on #20 adds both timings to the device pass, and the result goes on #127 (proposed). #127 asks for a number range in the pattern syntax, so that one pattern can say "1 to 8 weeks"; it is not for this submission. `[confirm before submitting]`
  - **Still fires for an older baby.** All of these fired before the PR too. In Sinhala and romanised Sinhala, where the number comes after the word for weeks or days, a bare digit fires for 20 to 89 weeks and for 100 to 599 days (and for any longer number that starts with the same digit), because "3" also begins "30"; 9 to 19 weeks and 60 to 99 days fire nothing. In English, Tamil and romanised Tamil a number in words is read by its last word, so "twenty two weeks old" fires. This is over-triage: an older baby is sent to the emergency unit.
  - **Still misses a baby under 2 months.** After the review, the author of PR #125 ran the reviewer's 741 sentences again. By its count, 192 of them are a baby under 2 months that fired before the PR and stopped at its first version; in the merged version 169 fire again and 23 do not. Nobody reviewed that count: it was made on a fix commit, which is not reviewed again, and the reviewer's lists are not in the repo. Two smaller checks were made on the merged files, each with the app's matcher. The agent session that merged the PR ran 99 sentences of its own: 98 did what it expected, and one fired an earlier emergency rule instead (the "Merge decision" comment on PR #125). The reviewer of PR #129 ran 31 sentences on the bundles from before and after, among them "2 n half weeks old", "under 60 days old" and the Sinhala "8-9" days, and found each as this section says. Examples of the 23, as the author lists them: "2 n half weeks old"; an age given as a limit ("under 60 days old"); a Sinhala range such as "8-9" days, which reads as 89; Tamil spellings that are not listed. The PR's own table adds kinds that were not in the reviewer's list: in Sinhala and romanised Sinhala, 1 week or 6 to 9 days typed as a digit with no ending, or with one that is not listed. One Tamil wording, "the baby is N weeks" (`குழந்தைக்கு N வாரம் ஆகிறது`), is left out, because it also fired on the length of an illness; it did not fire before the PR either. The PR's description and its two lists on #50 hold the rest. `[confirm before submitting]`
  - **Where a miss matters most.** In the fever and cough pathways every under-5 is asked the child's age by button, so an age no pattern catches still reaches the emergency band. After "Something else", a complaint in neither pathway gets the not-covered card (see a doctor today) with no age asked, and so does anything typed there with no network. For those sentences the patterns are the only catch.
  - **Who chose.** Two of these were a choice between two errors: letting a bare Sinhala digit fire again, and leaving the Tamil wording out. The agent session that was orchestrating the build made both, as its recommended option, and recorded them on PR #125 so that a person can reverse them. No record shows that a person was asked first. No clinician and no native speaker has read the patterns. `[confirm before submitting]`
- **The Sinhala and Tamil a patient reads were written by an AI, the safety strings included.** That covers the emergency card, the urgency lines, the "this is not a diagnosis" lines and the prototype notice, as well as the questions and answers. A wrong word there could mislead a patient, and no person who speaks either language has read it. L5 and L6 are not met ("What you built", Read this first; #50, #21). `[confirm before submitting]`
- **A baby under 2 months with a fever: the card comes late, and its likely test is a project choice.** Since PR #119, an under-5 answered by buttons is asked the child's age (`fever_child_age` in `content/pathways/fever.yaml`). "Under 2 months" or "I am not sure" ends, on every path, on an outcome card in the emergency band that sends the patient to the emergency unit (`content/scenarios/fever/young_baby.yaml`). That card comes 2 to 5 questions after the answer, because the engine goes on asking until the travel answer settles which test the card names. Nothing asked in between changes the urgency, the place to go or the warning signs (#123, proposed). The likely test on that card, a full blood count, is a choice the file declares: the sources it cites for the band name no blood test for this baby (the comment above `fever_young_baby`). A baby's age typed in a wording the red-flag list has still gives the emergency card at once.
- **A spoken red flag is caught later than a typed one, and not at all if the call fails;** the patient is then asked to tap or type (`docs/architecture.md`, Privacy). Voice is off today.
- **The model could fill an answer the patient never saw asked.** The safeguard is the check screen, which plays back every answer, including those the model filled (C7).
- **The age band comes from the year of birth alone,** so at the edges the app takes the band that escalates earlier (`app/lib/flow/patient.dart`).
- **Pregnancy does not change the red flags** in M1 (R6 is M2).
- **Nothing here has been tried with patients.**

### What's next

**For the field:**

In this order:

1. **Connect the Google side and make the first Gemini call.** Set up the Firebase project, settle the model and where a patient's words are processed, and capture one real request to check that nothing identifying is in it.
2. **Measure how well Gemini reads answers,** with the 186 sentences written for it, and compare English, Sinhala, Tamil, romanised and code-mixed. Test spoken Sinhala, and decide whether voice ships in Sinhala.
3. **Run the app on real Android phones and an iPhone:** offline, Sinhala and Tamil on screen, sign-in, the 1990 dial.
4. **Have people translate and check the Sinhala and Tamil,** safety strings first, and have a native-speaker clinician review them, with the reading level. That is what L5 and L6 ask.
5. **Have a clinician review and sign off the clinical content.** Nothing goes to a real patient before that.
6. **Replace the example hospital listings with real, checked details** for one district.
7. **Then build what is designed and not built:** a profile for a family member, so a son, a daughter or a midwife can use the app for someone else; use with no account; clinic alerts; more kinds of problem; deleting an account.

The order is this draft's suggestion. The team sets its own. `[confirm before submitting]`

**Behind it.**

Issue and PR states are as GitHub gave them on 8 Dec 2026, with `main` at `d740773`. They move, so check each again. `[confirm before submitting]`

Closed since this draft was first written, each by a merged PR: #112 (PR #118, the platform settings that need no Firebase project), #114 (PR #119, a baby under 2 months with a fever, by buttons), #115 (PR #125, T55: the young-baby patterns) and #124 (PR #126, T57: the app's Sinhala and Tamil strings as agent drafts). Closed since the pass at `fac76a6`: #128 (PR #129, T58: that pass), #131 (PR #132, T59: lines that still said the app strings were human-translated), #135 (PR #138, T60: an extraction scenario's `expect` needs no source) and #117 (PR #133, T56: the extraction scenarios). #120, a comment in the red-flag file that PR #125 corrected, is closed too. No pull request is open, other than the one for this pass (for #134, T61), which changes documents only.

| Not done | Tracked in | What it blocks |
| --- | --- | --- |
| Firebase project, `flutterfire configure`, starting Firebase and App Check in `bootstrap.dart`, the first Android build, the Cloud Build trigger | #4 (T03), open; needs a person with billing access | Sign-in, every Gemini call, voice, CI |
| The Gemini model: the code names `gemini-2.5-flash`, which Google's lifecycle page lists as retired, as #136 records. The replacement, its settings, and where a patient's words are processed | #136 (T62), open and claimed. It waits on a person's choice of Vertex AI location. No pull request is open for it. `[confirm before submitting]` | Every Gemini call, the eval run, the spoken Sinhala test |
| iPhone backups include the on-phone profile; no line in the app says a typed or spoken answer goes to Gemini | #122 (proposed) | P4 and X3 on iPhone |
| The emergency-band card for a baby under 2 months with a fever comes 2 to 5 questions after the age answer | #123 (proposed) | |
| The first run of the eval against Gemini. Its 186 scenarios are merged (PR #133); none has been sent | #4 (the comment there from T56); needs #136 | Any figure for how well Gemini reads an answer |
| A test that keeps the extraction sentences clear of the red-flag patterns; the comment in `tools/eval` that says a clinician wrote the expectations | #137 (proposed) | |
| Spoken Sinhala test, and the decision it feeds (L8) | #12 (T11) | Whether voice ships in Sinhala |
| Running the app on a real Android phone and a real iPhone: offline, Sinhala and Tamil on screen, sign-in, 1990 | #20 (T19) | The demo video |
| A person's translation and check of the app's Sinhala and Tamil strings, which are agent drafts since PR #126; a native speaker's check of the content's Sinhala and Tamil | #50 (proposed). Its comments list the safety strings to read first, and the wordings in the red-flag patterns to judge. Its first comment lists the content files, and leaves to a person whether #50 or a new issue tracks them | L5, which is not met. L1: the strings exist, as drafts; whether that meets it is a person's call (checklist step 13) |
| A native-speaker clinician's review of the translations; the reading-level check | #21 (T20), open and labelled `blocked` | L6, which is not met; H4 |
| The drafted app strings seen on a phone; a layout test in Sinhala or Tamil at phone width for the profile screen, the recording row and sign-in | #20 (T19) for the phone: a comment there adds these screens to the device pass. #130 (proposed) for the tests | Showing the Sinhala or Tamil interface in the video |
| A clinician's sign-off of the clinical content | M2 (T7); no issue | Any real patient use; the possible-causes line |
| Real directory details | No issue | F4: one district covered properly |
| A baby's age, typed: the wordings that still fire for an older baby, and the ones that still miss a young one ("Risks and safeguards", Known limits) | #50, for a native speaker and a clinician to judge (the two lists there from PR #125) | |
| A number range in the red-flag pattern syntax, to replace the 9,674 listed patterns and to bound a bare Sinhala digit; the cost of those patterns measured on a phone | #127 (proposed) for the range. The measurement has no issue of its own: a comment on #20 adds it to the device pass, and the result goes on #127 | |
| A stricter test that no copy of a recording is kept | #116 (proposed) | |
| A Gemini script that drafts a table from guideline text | #25 (proposed, optional) | |
| The video, the proof for any bonus that is claimed, making the repo public, the form | #22 (T21), open and labelled `blocked` | The submission |

Designed and not built, by decision: the proxy and anonymous paths, clinic alerts, more than two kinds of problem, and deleting an account (`docs/requirements-and-ux.md`, M2 rows; `docs/m2-clinic-alerts.md`).

## Bonus points

*Not scored. The page says this section is optional, and that each bonus the team can prove earns points on top of the judging score: +5 each, once judges have checked the proof.*

Both answers are claims about what people did. This draft fills in neither.

### Did your team claim the Gemini credits from Google?

**For the field:** `[confirm before submitting]` Yes or no: a person answers. If yes, attach the proof.

**Behind it.**

- **What the page says.** Eligible teams could claim 12-hour Gemini credits, once a day from 1 to 7 Dec, from a link on the team's dashboard (teams of 2 or more). Teams that claimed them earn the bonus. In the submission the team answers yes and attaches proof. The page does not say what the proof is; the portal's form may (checklist step 1).
- **The window is over.** If nobody on the team claimed the credits between 1 and 7 Dec, the answer is no. Nothing can be done about it now.
- **What the repo shows.** No record of a claim, and no record of any Gemini call. That is not evidence either way: a claim is made on the dashboard, not in the repo.

### Did your team use Google Antigravity to build it?

**For the field:** `[confirm before submitting]` Yes or no: a person answers. If yes, attach a screenshot of the project in Antigravity.

**Behind it.**

- **What the page says.** Teams that use Google Antigravity to build their project earn the bonus. In the submission the team answers yes and attaches a screenshot of the project in Antigravity as proof.
- **What the repo shows.** The repo is set up so that Antigravity can work in it (`AGENTS.md`, `.agents/skills/`, PR #23). No PR and no log records any work done in Antigravity: every "AI tools used" section names Claude Code (`ai-tools.md`).
- **So.** Answer yes only if someone on the team did build part of the project in Antigravity. If so, log that work in `docs/ai-tools/<github-username>.md` first, so the tool list and the answer agree, and keep the screenshot. If not, the answer is no (checklist step 10).

## How you built it

*Not scored. The page says it is required all the same.*

### AI tools used to build it

**For the field:**

The project's records name one AI tool: **Claude Code (Anthropic), with the Claude Opus 5.5 model.** It wrote the app's code and tests, the content checker and the eval tool. It drafted the clinical content from cited public sources, with its Sinhala and Tamil. It drafted the Sinhala and Tamil of the app's own screens. It wrote the test scenarios, and edited the project documents. In a separate session that had not written the change, it reviewed every merged pull request except the first.

The records show a person taking decisions that the project's rules keep for a person, such as the decision that the content ships as an unreviewed prototype. They also show some decisions taken by an agent session in a person's place, recorded so that a person can reverse them. No clinician and no native-speaker translator has worked on the project yet.

The records have gaps: the first commit and the first pull request name no tool. `[confirm before submitting]`

**Behind it.** The full list is `ai-tools.md`: every merged pull request, what its own "AI tools used" section says, and the questions only a person can answer (checklist step 9). It also says what is not a build tool: Gemini is the Google AI product inside the app, and no record shows anyone calling it while building. If Antigravity or any other tool was used, it goes on the list before the form says so. `[confirm before submitting]`

## Every `[confirm before submitting]` in this file

1. All the Sinhala and Tamil, in the app's own strings and in the content, is an AI agent's draft that no native speaker or clinician has read. L5 and L6 are M1 requirements that are not met. An agent session, not a person, decided that an agent would draft the app's strings, after a person was asked and had not answered (#50, #21, PR #126). Five values changed after the one review, three of which tell a patient when to act.
2. Nobody has recorded running the app on a phone or an emulator, and no PR records an Android build. So Sinhala and Tamil on a real screen, offline use, dialling 1990 and the on-device acceptance tests are unchecked (#20, #4).
3. Firebase is not set up: sign-in does not work, and no Google service is configured (#4). A diagram that goes into the form must not show those services as running.
4. There is no record of Gemini being called, from the app or the eval tool; typed answers are not read; no real request has been captured (#4).
5. Whether to submit with the Gemini call built and not connected is a person's decision. A video of `main` cannot show the call or a sign-in (checklist, "The decision that shapes the rest").
6. The model the code names, `gemini-2.5-flash`, is listed as retired, as #136 records. The replacement was a person's choice by an agent session's quotation; the change waits on a person's choice of Vertex AI location; and this draft did not read Google's pages itself. Read `gemini_model.dart` and #136 again before submitting.
7. There is no figure for Gemini's reading of answers, and none for bias between languages. The 186 extraction scenarios are merged (PR #133) and none has been sent; the first run waits for #4 and #136. An AI agent wrote their sentences and expected answers, and no native speaker or clinician has read them (#137, #135).
8. Voice is off; no record shows spoken Sinhala tested; the stricter test for kept recordings is open (#12, #4, #116).
9. Android backup is turned off in the manifest, and no Android build has been made with it (PR #118, #4). An iPhone backup includes the profile, and no line in the app says where a typed or spoken answer goes (#122).
10. Where a patient's words would be processed is not settled (#136), and the sign-in record on Google's servers exists once sign-in works (#4).
11. The young-baby patterns from PR #125: their cost on a phone is not measured, they still fire for some older babies and miss some young ones, the count of the sentences they still miss is the PR author's and nobody reviewed it, and the two choices between errors were an agent session's, not a person's or a clinician's, with no record that a person was asked ("Risks and safeguards", Known limits; #20, #127, #50).
12. The test numbers are from `d740773`; run them again if `main` has moved (checklist step 12).
13. No record shows the checks running in Cloud Build (#4).
14. The reading-level check is not done (#21).
15. The AI tool list has open questions for a person (see `ai-tools.md`).
16. The repo is private; the video and the form are not done; the "Demo video" and "Live link" fields have no link (#22).
17. The track is the team's choice. "Impact in your track" has two versions, and one must be deleted. Neither has a measurement behind it.
18. The two bonus answers, and the proof for each, are a person's to give. The window for the Gemini credits closed on 7 Dec.
19. The challenge page was read on 8 Dec 2026 and can change. The portal's form was not read: field lengths, where the video goes, what proof is accepted, and the form of the architecture diagram are unknown. The team's registration (2 to 4 people) is the team's to confirm.
20. The repo holds no record of the problem being measured or of the app being tried with patients, and the figures about computer literacy, internet use and people offline have no source in the repo.
21. "What makes it different" compares the design with a chat-style assistant in general; no existing app was surveyed.
22. Every issue and PR state in "What's next", the order of the next steps there, and the offline line in "Architecture" (the first sign-in will need the network), are a snapshot of 8 Dec 2026 at `d740773`.
23. PR #125, PR #126, PR #129 and PR #132 were each merged after an agent review that said "Needs a person: yes", on a standing instruction that only an agent's quotation records ("What you built", Read this first; checklist step 13).
