# Suwa Maga: submission write-up (draft, in the submission template's shape)

> **A draft for a person to edit, not the submission.** Written on 8 Dec 2026 from `main` at commit `2863cdd`, and brought up to `fac76a6` the same day. A third pass that day put it in the shape of the submission template on the hackathon's challenge page, and brought it up to `main` at commit `d740773`. That pass read the challenge page on 8 Dec 2026, ran the checks again on `d740773`, and read the four pull requests merged since `fac76a6`: #129 and #132 (wording in documents, string descriptions and one test's name), #138 (two sentences in the review rules) and #133 (186 extraction scenarios for the Gemini eval). Those four changed `AGENTS.md`, `docs/architecture.md`, `docs/review-checklist.md`, the descriptions in `app/lib/l10n/app_en.arb`, one test's name, six new files under `content/scenarios/extraction/` and these four drafts (`git diff --name-only fac76a6 d740773` lists those files and nothing else). A claim that rests on anything else stands as it was checked on `2863cdd` or `fac76a6`. A fourth pass, after the one agent review of that pass's pull request (#139), made each field text plain text inside the form's limit, and read again the records that had moved since: the comments on #4, #136 and #22, and PR #140. PR #140 (T62: the Gemini model, its location and its settings) was merged at 09:07 UTC on 8 Dec 2026, which put `main` at `a86c4f0`. The pass then merged `main` into its branch, read `app/lib/gemini/gemini_model.dart` and `docs/architecture.md` as they are there, and ran the checks again on the merged code. It read the records between 08:44 and 09:17 UTC on 8 Dec 2026, and they were still moving then. A fifth pass the same day (T66, #141) was narrower. Two pull requests had merged since the fourth: PR #146 (T63: a test that keeps the extraction sentences clear of the red-flag matcher, and a corrected comment in `tools/eval`), and PR #145 (T03, the repo side: `bootstrap.dart` now starts Firebase and App Check, from config files that each machine supplies and that are never committed), which put `main` at `f9f09ad`. The fifth pass corrected the sentences those two made untrue, and no others. It read both pull requests with their reviews and merge comments, the last comment on #4, #147, and the files the two changed. A third pull request was merged while the pass was under way, at 10:54 UTC: PR #149 (T64: layout tests in Sinhala and Tamil for the profile screen, the recording row and sign-in, and three shortened Sinhala and Tamil labels), which put `main` at `901bfc9`. A fourth was merged at 11:22 UTC, after the one agent review of the pass's own pull request (#153): PR #151 (T65: on an iPhone build whose Firebase config has no Google client id, the app no longer calls Google sign-in, a call that was expected to end it), which closed #142 and put `main` at `8663a17`. The pass merged `main` into its branch, corrected what this file said of that tap, and ran the bundle and the tests again on that commit, in a fresh checkout of its own branch with no Firebase config. The numbers under "What works today" were from that run, until the sixth pass replaced them (below). **So this file is current to `main` at `8663a17` in what PR #145, PR #146 and PR #151 changed. It was not brought up to PR #149.** The sentences here that say no test draws the profile screen, the recording row or sign-in in Sinhala or Tamil at phone width are from before it, and are no longer true. Nor does this file say anything yet of the test PR #149 added that measures titles and one-line labels in the bundled fonts, of the three labels it shortened, or of the two Tamil labels it found too wide (#148). Nor were the pull-request sections under "AI tools used to build it" counted again: the 55, 33 and 22 there stop at PR #140. #152 lists these lines. A sixth pass the same day (T69, #158) was narrower again. T69 switched the possible-causes line on in both tables (D9), on Janaka's request, and this pass corrected what that made untrue and nothing else: one sentence added to the "What you built" field text, and lines behind the fields under "One-line pitch", "What you built", "What makes it different", "What works today", "Risks and safeguards" and "What's next". It also replaced the numbers under "What works today" with those of its own run, on T69's branch: `main` at `decd566` with T69's changes. Two pull requests were merged between `8663a17` and `decd566`, PR #157 (T68) and PR #155 (T67); this pass took from them only the test totals they record, and brought no other sentence of this file up to them. **So the numbers, and what this file says of the possible-causes line, are current to T69's branch, and every other sentence stands as the fifth pass left it.** `demo-script.md` was not changed by this pass: its shot 4 and its line on the possible-causes line describe the app as it was before T69. Every sentence neither the fifth pass nor the sixth changed stands as it was checked on `a86c4f0`. Each claim was checked against the code, the content, a test, a record on GitHub or the challenge page, and says where to look. A sentence that depends on work not finished on `a86c4f0`, or that no check proves, ends with `[confirm before submitting]`. The last section lists them all. Before this goes into the form, check each one again, correct the sentence, and only then delete the marker.

> **A seventh pass, 9 Dec 2026 (T81, #187), for `main` at `5ac2d76`.** Between T69's branch and that commit, nine pull requests put a second path into the repo behind a build switch, `AI_TREE`, that is off by default: #166, #170, #177, #178, #179, #181, #182, #185 and #186. This pass added the section "The `AI_TREE` switch" below, which says what the fields say with the switch off and what changes with it on; one clause in the "How you use Google AI" field text and one sentence in "What works today", both counted again; and the lines #152 and #156 list for this file. It ran no test, built nothing and called nothing. **The test totals under "What works today" are still those of T69's branch**; the gate recorded on PR #186 gives 2192 for the app's tests, and step 12 of the checklist replaces every number with a run on the commit that is submitted. The pull-request counts under "AI tools used to build it" still stop at PR #140. Every other sentence stands as the pass that last touched it left it. The section on the switch was brought up to `6cb0f24` the same day: a tenth pull request, #190, changed which possible causes a card names after Gemini's questions, and no field text changes for it. It was brought up to `0a1f849` the same day again: an eleventh, #193 (T73), put the test report into the check on that path. For it one word of the "What works today" field text changed, "untried" to "unmeasured", and the field was counted again (989); no other field text changed. The section on the switch was brought up to #205 (T87) the same day: the report question is the last question of a check, and the values the patient confirms go on the summary for the doctor and into no request. No field text changed for it.

> **An eighth pass, 9 Dec 2026 (T89, #210), for `main` at `448d953`, narrower still.** It brings the run record up to what #4 and #208 record of 9 Dec 2026, and changes nothing else. On that day agent sessions started builds with the team's Firebase config on the iPhone simulator, and Google sign-in was turned on in the project. The pass changed the sentences that said no such build had been started or that Google sign-in was off: under "What it is", "Google AI products used", "Architecture", "Other Google services used", "What works today", the demo's footing, the sign-in row and the typed-answers row, and items 2 and 3 of the last section. The "What works today" field text keeps its length.

> **A ninth pass, 9 Dec 2026 (T90, #212).** With the switch on, fever and cough now start with Gemini's questions, at Janaka's request ("Does this cough and fever hard code? make it dynamic as well"). The pass changed the sentences that said the app's own danger-sign questions come first for fever and cough, and nothing else.

> **A tenth pass, 9 Dec 2026 (T91, #215).** Colombo's hospitals are in the directory, and "where to go" puts the nearest place first when the phone gives its location, at Janaka's request ("Add hospitals in colombo"; "Yes, add it", to "Do you want "Where to go" sorted by the phone's location?"). The pass changed the sentences that said the directory lists Anuradhapura only, and the two field counts that changed with them.

**How to read the references.** File paths are in this repo. Ids such as C5 or E3 are requirements in `docs/requirements-and-ux.md`. M1 is the hackathon submission and M2 is what comes after it. `#4` is an issue or pull request in the GitHub repo. "The challenge page" is https://hack.devfest.lk/challenge/, as read on 8 Dec 2026. "The page's script" is the script file that page loads, which holds the form's definition; it was read the same day.

**How this file is laid out.** The sections and fields below are the template's, with its names and in its order (the challenge page, "What you submit"). Under each section heading is the criterion the page says that section is scored on. Under each field heading is the kind of field and its limit, as the page's script gives them. Each field has two parts:

- **For the field:** what goes into the form. For a text field it is plain text with no Markdown in it, so it can be pasted as it stands. Only the markers are deleted, each after its sentence has been checked.
- **Behind it:** what that text rests on, and where to check it. The form has no room for it. It is for the person who checks the field, and for any question a judge asks.

**The lengths.** Each text field has a limit in characters. Every field text below is inside its limit, counted without the markers; the table under "What the challenge page asks for" gives each count. A corrected sentence changes the count, so count again after any edit. If a text has to be cut further, cut detail and keep the plain statements: what no clinician has reviewed, what no native speaker has read, and what has never been run. `[confirm before submitting]`

## What the challenge page asks for

Read on 8 Dec 2026: https://hack.devfest.lk/challenge/, and the landing page https://hack.devfest.lk for the time zone. The form's kinds and limits are from the page's script, read the same day (the table below). This is a summary in this draft's words. Only the names of the tracks, criteria, sections, fields and list options are the page's own. Read the page itself before submitting, because it can change. `[confirm before submitting]`

**What every project needs.**

- A working prototype with "at least one Google AI product at its core". The page's examples include the Gemini API, Google AI Studio, Vertex AI, Gemma and ADK. Here the product is Gemini on Vertex AI, through Firebase AI Logic. The call is built, and no record shows the app or the eval tool making it ("Google AI products used", below). `[confirm before submitting]`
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

**What the form asks for, field by field.** The page as a browser draws it lists the field names and no more. The script the page loads holds the form's definition: for each field its kind and a line of help, and for a text field the fewest and the most characters. It was read on 8 Dec 2026, at 08:50 UTC, with a plain request for the public page's own script; nothing was sent. This is the public page's script, not the form in the portal. The portal is behind the team's login, and this draft could not read it. A person confirms each line of this table there (checklist step 1). `[confirm before submitting]`

| Field | Kind | Limit, in characters | This draft's text |
| --- | --- | --- | --- |
| Project name | Text | 3 to 80 | 9 |
| One-line pitch | Text | 10 to 140 | 135 |
| Track | One of the four tracks | | Left to the team |
| The problem and who it affects | Text | 50 to 1500 | 722 |
| Impact in your track | Text | 30 to 1000 | 927 for Government Digitalisation, 985 for Language and Local Knowledge |
| What you built | Text | 50 to 2000 | 1993 |
| Google AI products used | A tick list of 14 products; at least one | | Left to a person |
| How you use Google AI | Text | 50 to 1500 | 1476 |
| Architecture | Text | 30 to 1500 | 1467 |
| Other tools and services | A tick list of 8; optional | | Left to a person |
| Architecture diagram | A file, optional: PNG, JPG or PDF, up to 5 MB | | Not made |
| What makes it different | Text | 30 to 1000 | 958 |
| Demo video | A link, required. The video is on YouTube or Google Drive, and anyone with the link can view it | | Not recorded |
| Code repository | A link, required. A public repository whose README says how to run it | | The link. The repo is private. Its README has run steps since #141 |
| Live link | A link, optional | | None |
| What works today | Text | 20 to 1000 | 989 |
| Risks and safeguards | Text | 30 to 1000 | 996 |
| What's next | Text, optional | up to 1000 | 983 |
| Did your team claim the Gemini credits from Google? | Yes or no. A yes needs a file as proof: a screenshot or PDF that shows the credits on the account (PNG, JPG or PDF, up to 5 MB). An optional note | | Left to a person |
| Did your team use Google Antigravity to build it? | Yes or no. A yes needs a file as proof: a screenshot of the project open in Antigravity (the same kinds of file). An optional note | | Left to a person |
| AI tools used to build it | Text, required | 1 to 1000 | 951 |

Each count is of the text between "For the field" and "Behind it", without the markers, with a line break counted as one character. Each text also fits if the form counts a line break as two. By the same script, a link must start with `https://`, the form can be saved as a draft before it is submitted, and it does not submit with a required part missing, with a yes that has no proof, or with fewer team members than the hackathon's minimum.

The repo's own notes agreed with the page on the 25% weight, the public repo, the 3-minute video and the two bonuses. One line was out of date: it told agents to claim the daily Gemini credits "until 7 Dec". That window is over, and `AGENTS.md` now says so.

## The `AI_TREE` switch

Not a field of the form. It is here because it decides what several fields may say.

**What it is.** Since 8 Dec 2026 the repo holds a second path, behind a build switch that is off by default (`--dart-define=AI_TREE=true` turns it on). With it on, Gemini writes the questions and the possible causes of a check: for fever and cough, and for any other problem the patient types, from the first question (#203, #212). Since PR #193 the check also asks for a recent test report (#163), and since #205 as its last question, after Gemini's questions and never on the way to an emergency card: the patient photographs it and Gemini reads its numbers from the part the patient frames, or the patient types them. Every value is shown for the patient to confirm, and the confirmed values go on the summary for the doctor and into no request (#205). The full account is in `docs/architecture.md`, "Behind the `AI_TREE` switch".

**Why it exists.** Janaka tried the app on 8 Dec 2026 and asked for it. In his words, as recorded on #161: "I want to gemini AI based dynamic tree" (typed in the orchestrating session), and "Ask questions from the patient and pin point the disease. As the output give possible disease as well" (relayed by the coordinating session). What was built shows two or three possible causes and never one: D3 is not changed. That it sits behind a switch that is off, and every safety rule on the path, is an agent session's decision, not his (`docs/requirements-and-ux.md`, the notes on the switch).

**What nobody has done.** Run a build with the switch on, on a phone or an emulator. Asked Gemini for a tree from the app. Measured the trees the prompt on `main` gives, in English, Sinhala or Tamil: one measurement exists, of an earlier prompt (#161). Had Gemini read a report from the app, or sent the report prompt on `main` at all. Opened the camera from the app. Had a clinician read a prompt or a tree. Written a test for the evaluator, the flow with a tree, the card of a tree, the report question and its values screen, or the report request (#175). The check on Gemini's reply, the conversion and the tree request do have tests (`docs/architecture.md`, "What tests cover on this path"). `[confirm before submitting]`

**Every field text below describes the app with the switch off.** That is the build to submit and to record, unless Janaka has tried a build with the switch on, on a phone, and says so (checklist, "The `AI_TREE` switch: a second decision").

**With the switch off,** the field texts stand, with two changes this pass made so that the form does not hide what is in the repo:

- "How you use Google AI" opens "In the app as submitted, Gemini has one job."
- "What works today" ends its third paragraph "Behind a switch, off and unmeasured: Gemini writes the questions." To make room, that paragraph no longer says that phone sign-in is on with test numbers, that both are built, or that the config is not in the repo; "Behind it" still does. The word was "untried" until the pass for `0a1f849`: an agent session has tried the path twice in a browser, each time with a saved reply and no call to Gemini (#180, #188), so "untried" said too much; what is true is that nothing on the path has been measured with the prompts on `main`. The sentence does not name the test report: the field has no room for it, and with the switch off no patient is asked for one.

Both texts were counted again: 1476 and 989 characters, and each still fits if the form counts a line break as two (1484 and 997).

Five more sentences are true of the submitted app and not of all the code in the repo. A judge who reads the code will find the other path, so be ready to say so: "never writes a word the patient reads" (How you use Google AI); "the model reads, and never writes or decides", "The model cannot talk to the patient" and "the same answers always give the same card" (What makes it different); "every word on screen comes from content in the repo" (the same field). `[confirm before submitting]`

**With the `AI_TREE` switch on,** those fields are wrong as they stand and have to be rewritten, then cut to their limits and counted again. Nothing below is counted. What each has to say instead:

| Field | What changes |
| --- | --- |
| One-line pitch, What you built | "Never names an illness as its conclusion" stays true. Add that for any problem, fever and cough included, Gemini writes the questions from the first one (#212), and that the card then shows two or three possible causes, never one, marked as written by AI. |
| How you use Google AI | Gemini has three jobs in the app. It reads a typed answer into ids, as now. It reads the numbers of four blood tests, and the dengue NS1 result, from the part of a test-report photo the patient frames; the app shows each beside its standard form, and only what the patient confirms goes on the summary for the doctor. It writes a small table for the check, in the patient's language: possible causes, each with an urgency band, questions with fixed answers, and which answer supports which cause. Code checks every reply and rejects a failing one whole. Code asks the questions. The urgency comes from the bands and rows Gemini wrote: code applies fixed rules to them and bounds the result, with the app's check of the patient's words for danger signs first, an emergency only on two answers that point to one cause, and no card below "see a doctor today". When the call fails the app falls back to its own table or says it cannot check the problem. The tree request goes to `gemini-3.8-flash`, the rest to `gemini-3.5-flash-lite`. It gets the problem in the patient's own words, the language, the age band, the sex, and the answers the app's reading took from those words for its own questions (since #203 and #212 it asks none of its own before Gemini's); no test value, since the report question comes after Gemini's questions (#205). The report request is the framed picture alone, with no language, age band or sex. Say what is not measured: no tree from this prompt, in any language; no report read from the app. |
| Architecture | Add the second request, the safety check on its reply, the evaluator in plain Dart, and the fall-back. Add the third request, for the report photo, and the screen on which the patient confirms each value before it goes on the summary for the doctor. "Every patient-facing word comes from content" becomes "from content, or from Gemini and marked as such on the screen". |
| What makes it different | "The model reads, and never writes or decides" is false, in both halves: the model writes the questions, the names, each cause's urgency band and which answer supports which cause. What is still true and unusual: code bounds what the model wrote. Danger signs are checked by code before any call; since #212 no hard-coded question comes before Gemini's, for fever and cough too; code applies fixed rules to the table's bands and rows, gives an emergency only on two answers that point to one cause, and gives no card below "see a doctor today"; every AI-written word is marked; the emergency card has none; a number Gemini read from a report counts only once the patient has confirmed it against the paper. A wrong band or row in the table is still used as written. "The same answers always give the same card" is false: two checks can get two tables, and a failed call gives another card. |
| What works today | Say which of this has been tried on the phone, and only that. Tests cover the check on Gemini's reply, the conversion and the tree request. They do not cover the evaluator, the flow with a tree, the card of a tree, the report question, the screen of values, the reader or the report request (#175). No report has been read by Gemini from the app, and nobody has opened the camera from the app. |
| Risks and safeguards | Add: a patient reads questions, names and warning signs that no person has read first. A wrong table is used as written; code only bounds it (nothing below "see a doctor today", an emergency cause is never ruled out). One real danger sign on an AI-written question can give "see a doctor today" and not the emergency card. The app asks no danger-sign question of its own before Gemini's, for a problem with no table (#203) and, since #212, for fever and cough: a danger sign the patient does not type is caught only if Gemini's table asks about it and enough answers support that cause. The possible causes a card names can have no answer behind them: a patient who says no to everything still sees two or three names Gemini listed (PR #190). The scan for medicines, doses and conclusions is thin outside fever and cough, most of all in Sinhala and Tamil (#183). More of the patient's own words go to Gemini. A button-only check now needs the network and a paid call. For the test report: a name the patient leaves inside the frame reaches Gemini (the screen says to keep it out; no code removes it). The 1990 button is hidden while the phone's camera or photo chooser is open. A value read wrong, or in the wrong unit, is caught only if the patient sees it on the screen of values. No rule acts on a dangerous value: code reads none of them, and since #205 no request carries them, so Gemini's questions do not take them into account; they are only listed on the summary for the doctor. The values are not on the check screen. |
| What's next | Measure the trees in three languages; a clinician reads the prompts and samples of the trees; tests for the path (#175); for the test report, a measurement of how well Gemini reads one, the values on the check screen, and a rule in code for a dangerous value (PR #193, "Not built"). |

The waivers that go with a switch-on submission are in checklist step 13: C5, C10, T1 to T4, D9, E1, X1 and X2 do not hold as written on that path.

## Overview

*Scored on: Presentation and clarity, 10%. The page says this is the first thing judges read, and that presentation is scored on how clear the whole submission and the demo video are.*

### Project name

*Text, 3 to 80 characters.*

**For the field:** Suwa Maga

### One-line pitch

*Text, 10 to 140 characters. The form's help asks for one sentence a judge could repeat: who it is for and what it does.*

**For the field:**

Prototype app, not clinically reviewed: asks an unwell person in Sri Lanka how they feel, and says how soon to be seen and where to go.

**Behind it.** The line is cut to fit the form's 140 characters. Each part of it is in "What you built". What the limit left out is there too: that the app is in Sinhala, Tamil and English, and that it never names an illness as its conclusion. If a longer line is wanted somewhere with no limit, this one says all of it: "Suwa Maga is a prototype phone app for Sri Lanka, in Sinhala, Tamil and English, that asks someone who feels unwell how they feel and says how soon to be seen and where to go, never which illness; no clinician has reviewed its advice yet, and its Sinhala and Tamil are an AI agent's unchecked drafts." Since 8 Dec 2026 a card can also list two or three possible causes behind a tap (D9, #158). "Never which illness" still holds in this sense and no wider one: the card never says which of them it is. Three cautions. Do not shorten either line into one that reads as a finished, checked product: "not clinically reviewed" stays. The short line names no language, so it needs no word on the drafts; a line that names Sinhala or Tamil must say they are unchecked drafts ("What you built", Read this first). And neither line mentions Gemini, because no record shows the app calling it; if that changes, a person can add it. `[confirm before submitting]`

### Track

*One of the page's four tracks, picked from a list. The form's help says judges may move a submission if another track fits better.*

**For the field:** `[confirm before submitting]` The team chooses the track. This draft does not. The page asks for one submission, in the track that fits best, and says judges may move it.

**Behind it.** The page has four tracks: Government Digitalisation, Sustainability, Language and Local Knowledge, and Future of Work. Two fit this app. For each, the table gives what the page says the track is and what judges look for in it (summarised; the page has the exact words), how the app fits, and what weakens the fit.

| | Government Digitalisation | Language and Local Knowledge |
| --- | --- | --- |
| The track, on the page | Making public services easier to find, understand and use, for citizens and for the people who run them | Sinhala and Tamil AI, translation, and keeping Sri Lanka's local knowledge and history |
| What judges look for, on the page | That it saves citizens time, trips or confusion. That it works for everyone, Sinhala and Tamil speakers and people who are not at ease with technology included. That a public office could realistically adopt it. That it handles personal data carefully. | Sinhala or Tamil that is accurate and natural, code-mixed Singlish or Tanglish included where it fits. Respect for cultural context. How the team checked the quality of the language output. |
| How the app fits | It helps someone decide how soon to be seen and where to go. The places it lists are hospitals in one district, with names and grades taken from a Ministry of Health circular. It is in three languages, with a button for every answer, and its emergency parts need no network. The name and the year of birth stay on the phone, and a test checks that no name, number or id is in a request to the model. | Gemini's one job in the app is to read an answer typed in Sinhala, Tamil, English, romanised Sinhala or Tamil, or a mix, onto fixed answer choices. The content, the app's own strings and the test scenarios are in the three languages, and the scenarios include romanised and code-mixed sentences. |
| What weakens the fit | Every directory row is an example, not real clinic details. No record shows any contact with a public office, so nothing here shows one could adopt it. No trip or time saved has been measured, and the app has not been tried with patients. | This track is judged on the quality of the Sinhala and Tamil and on how it was checked. Here all of it is an AI agent's draft that no native speaker has read, and L5 and L6 are not met. The only checks were AI agents': one translated the safety strings back into English, and another did the same for the Sinhala, Tamil, romanised and code-mixed sentences written for the Gemini eval. There is no figure for how well Gemini reads any of it, because none of those sentences has been sent to it. |

"Impact in your track", below, has text for each of the two. Use the one for the track the team picks and delete the other. `[confirm before submitting]`

## Problem and impact

*Scored on: Impact and fit to the theme, 25%. The page asks for a real problem within the track, and the difference the solution makes, measured the way the track cares about.*

### The problem and who it affects

*Text, 50 to 1500 characters. The form's help asks what the problem is, for whom, and why it matters, and asks for any evidence: people spoken to, numbers, the team's own experience.*

**For the field:**

Someone in Sri Lanka who feels unwell has to decide how soon to be seen and where to go. Suwa Maga is for that person, on their own phone, in Sinhala, Tamil or English; the Sinhala and Tamil are an AI agent's unchecked drafts. This first version has one user: an adult checking their own symptoms. It covers two kinds of problem, fever, and cough or difficult breathing, and it lists hospitals in Anuradhapura and Colombo. The project's requirements assume that in rural Sri Lanka the person holding the phone is often a son, a daughter or a midwife, not the patient; they name no source. That path is designed and not built. The repo holds no record of the problem being measured, or of the app being tried with patients. `[confirm before submitting]`

**Behind it.**

- **Who it is for.** M1 has one user: an adult checking their own symptoms on their own phone (`docs/requirements-and-ux.md`, "Who uses it, and in what state"). The same document says that in rural Sri Lanka the person holding the phone is often a son, a daughter or a midwife. It names no source for that, so the field text gives it as what the requirements assume, not as a fact. That path is designed for M2 and is not built.
- **The state that user is in,** from the same table: unwell, often anxious, sometimes in a queue. That is why the requirements ask for few questions, large buttons and no jargon. "Few" is the requirement's aim, not a count: the demo path is 12 question screens (`demo-script.md`, shot 3), and the two tables cap at 18 and 17 ("Architecture", Behind it).
- **What M1 covers.** Two kinds of problem: fever, and cough or difficult breathing (C9). Two districts in the directory: Anuradhapura (F4) and, since #215, Colombo, nearest first when the phone gives its location.
- **The languages.** The field text says "in Sinhala, Tamil or English" and, in the same sentence, that the Sinhala and Tamil are an AI agent's unchecked drafts ("What you built", Read this first, point 2).
- **Evidence.** The form asks for it. The repo holds none: no record of anyone spoken to, no measurement, and no trial with patients. The field text says so. If the team has evidence of its own, a person adds it. `[confirm before submitting]`
- **Figures.** `docs/requirements-and-ux.md` gives three: computer literacy in North Central Province is 24.2%, 17.8% of people aged 60 to 69 use the internet, and about 40% of the country is offline. The document names no source for any of them, and none is in the repo. This draft did not look for one elsewhere. Do not put a figure in the form without its source. `[confirm before submitting]`

### Impact in your track

*Text, 30 to 1000 characters. The form's help asks what changes for those people if this works, how that would be measured, and for the measure the track cares about.*

`[confirm before submitting]` Two texts follow, one for each of the two tracks that fit. Use the one for the track the team picks, and delete the other.

**For the field, if the track is Government Digitalisation:**

Nothing here has been measured, and the app has not been tried with patients. What the app is built to change is the trip. Before a person travels, it says how soon to be seen and at which kind of service, what to bring, and which signs mean the emergency unit now. It is built for the people this track names: it is in Sinhala and Tamil as well as English, every question has buttons so nobody has to type, and the emergency card, the 1990 button, the health tips and the hospital directory need no network. It keeps the name and the year of birth on the phone. At least these stand between this prototype and use by a public office. No clinician has reviewed the content. The Sinhala and Tamil are an AI agent's drafts that no native speaker has read. Every hospital listing is an example. No record shows any contact with a public office. No record shows the app running on a phone, a sign-in, or a Gemini call from the app. `[confirm before submitting]`

**For the field, if the track is Language and Local Knowledge:**

No person has measured the quality of the language. All of the Sinhala and Tamil, in the app's own strings and in its content, is an AI agent's draft that no native speaker has read. The project's own requirements for a human translation of the safety strings (L5) and a native-speaker clinician's review (L6) are M1 requirements, and neither is met. The app is built to let a person answer in the words they would use: in Sinhala or Tamil script, in romanised Sinhala or Tamil, or mixed with English. Gemini's job is to read that onto fixed answer choices, and danger signs typed in any of those forms are matched by code. So far only AI agents have checked the language, by translating the safety strings and the Gemini eval's sentences back into English. That is not a native speaker's reading. There is no figure for how well Gemini reads these answers: 186 sentences are written to measure it, and none has been sent. No record shows the app calling Gemini, or running on a phone. `[confirm before submitting]`

**Behind it.** The page asks for impact measured the way the track cares about. There is no measurement to give for either track, and each text says so. What each sentence rests on: the three statements about what is unreviewed are in "What you built", Read this first. The network claim is tested on a laptop, and nothing has been tried on a phone ("What works today"). The first text says "at least these" because its list is not the whole list: "What's next" has the rest.

What the limit cut from the second text, kept here in full. The quality was checked so far only by AI agents. One translated the 37 safety strings back into English and found no wrong meaning ("What you built", Read this first, point 2). Another read the 128 Sinhala, Tamil, romanised and code-mixed sentences written for the Gemini eval back into English ("How you use Google AI", Not measured). Neither is a native speaker's reading. 612 test scenarios pass with a stand-in for the model, 425 of them typed in Sinhala or Tamil script, romanised or code-mixed. That shows the app's patterns and tables behave as drafted, not that the language is right. The 425 is the sum of the `native`, `romanised` and `code_mixed` counts in the `content/scenarios:` line (248, 167 and 10); the 612 scenarios and what they do not show are in "What works today". The 186 sentences written to measure Gemini's reading are in "How you use Google AI", Not measured. None has been sent, and no record shows the app or the eval tool calling Gemini. `[confirm before submitting]`

## Solution and Google AI

*Scored on: Use of Google AI and technical depth, 25%. The page asks what was built, and how Google AI does the real work in it.*

### What you built

*Text, 50 to 2000 characters. The form's help asks what it does and how someone uses it, as a walk through the main flow.*

**For the field:**

Suwa Maga is a phone app: one Flutter codebase for Android and iPhone.

It opens with a question, "How do you feel today?", not an empty chat box. It asks one question at a time, with buttons for the answers. An answer can also be typed. Typed words are checked for danger signs by code. Turning them into an answer is Gemini's one job, and no record shows the app making that call. Before any result the app shows what it understood, and the patient can fix it. It ends on a card that says how urgent it is, where to go, what to bring, which test a doctor is likely to ask for, and which signs mean "go to the emergency unit now". Behind a tap it can list two or three possible causes, never one. It never names an illness as its conclusion, and never gives a medicine, a dose, or diet or fluid advice. A 1990 ambulance button is on every screen. It covers fever, and cough or difficult breathing, and lists hospitals in Anuradhapura and Colombo.

It is a prototype, and four things are true of all of it.

(1) The clinical content is not clinically reviewed. An AI coding agent drafted it from public sources, which each file cites. No clinician has reviewed any of it.

(2) All of the Sinhala and Tamil was written by an AI agent, and no native speaker has read any of it. That covers the questions and answers, and the app's own buttons, headings and notices, the emergency card among them. The project's own requirements for a human translation of the safety strings (L5) and a native-speaker clinician's review (L6) are M1 requirements, and neither is met. `[confirm before submitting]`

(3) Every hospital listing is an example. The hospital names are real. The clinic days, hours and services are placeholders.

(4) The Gemini call is built and tested with a stand-in, and no record shows the app or the eval tool making it: the only calls recorded are three one-line test calls with no patient text. No record shows a sign-in, an Android build, or the app running on a phone. `[confirm before submitting]`

It must not be used by real patients.

**Behind it.**

Where each line of the description is in the repo:

- "How do you feel today?", not an empty chat box: C1; `app/lib/features/assessment/home_screen.dart`.
- One question at a time, with buttons: C2, C8.
- The card: D1, D2, D4, D6; `app/lib/features/outcome/outcome_screen.dart`.
- Never an illness as the conclusion, never a medicine, a dose, or diet or fluid advice: D3.
- Two or three possible causes behind a tap, never one: D9; `app/lib/features/outcome/possible_causes_line.dart`. The line is on since 8 Dec 2026 (T69, #158), on Janaka's request and with no clinician's sign-off. An outcome card outside the emergency band can show it; the emergency card, a card in the emergency band and the "not covered" card never do. Open, it carries the line "This is not a diagnosis." The names are an AI agent's drafts from the sources each table cites: no clinician has checked one, and no native speaker has read the Sinhala or Tamil (#50). "What works today" says how often it shows. `[confirm before submitting]`
- The 1990 button on every screen: E1; `app/lib/app/shell.dart`.
- One Flutter codebase for Android and iPhone: `app/`. The questions, answers, warning signs, tips and directory are in Sinhala, Tamil and English, and so are the app's own buttons, headings and notices. All of the Sinhala and Tamil is a draft written by an AI agent, and no native speaker has read it (point 2 below). `[confirm before submitting]`

**Read this first: it is a prototype.** These four things are true of everything in this write-up. The first three are about what a patient reads. The fourth is about the build.

1. **The clinical content is an unreviewed prototype.** The red flags, the two symptom tables, the answer wording, the "not covered" card and the health tips were drafted by an AI coding agent from public sources, which each file cites. **No clinician has reviewed any of it** (T2, T7; decided 6 Dec 2026, #76, recorded in PR #79). Every file says so at the top, and in its `reviewed_by` line, which begins `Not clinically reviewed: M1 prototype, drafted from` (`content/redflags.yaml`, `content/not-covered.yaml`, `content/pathways/fever.yaml`, `content/pathways/cough_breathing.yaml`). The app says so too, on every screen that gives advice (D10).
2. **All of the Sinhala and Tamil was written by an AI agent, and no native speaker has read any of it.** There are two parts:
   - The clinical content (questions, answers, warning signs, tips, directory) has Sinhala and Tamil text that an AI agent drafted. It is waiting for a native speaker (#50; L5 and L6 are open).
   - The app's own screen text (buttons, headings, notices) is an AI agent's draft too, since PR #126: 148 strings in each language. Among them are the safety strings: the emergency card, the urgency lines on the outcome card, the "this is not a diagnosis" lines and the prototype notice. Each file says so in its `@@x-status` line (`app/lib/l10n/app_si.arb`, `app_ta.arb`), and a test keeps that line in place (`app/test/features/language/translations_test.dart`). So with Sinhala chosen, a question, its answers and the buttons and headings around them all show in Sinhala, and all of it is a draft.

   **L5 and L6 are M1 requirements, and neither is met.** L5 asks that safety-critical strings be translated by a person. L6 asks that a native-speaker clinician review the translations before shipping. An AI wrote these strings, and no person has checked one (#50, #21). `[confirm before submitting]`

   What was checked, and by whom: the agent that reviewed PR #126 translated all 37 safety strings back into English, in both languages, and found no wrong meaning. Its review says it is not a native speaker, that it cannot settle register, and that it does not stand in for #50, L5 or L6. Five values changed after that review, to wording the reviewer had proposed, and a fix made after a review is not reviewed again. Three of the five tell a patient when to see a doctor or go to the emergency unit. PR #149 later shortened three more Sinhala and Tamil values, none of them a safety string, and found two Tamil labels too wide (#148). One is a safety string by #124's rule: the Sinhala of the self-care line. Two are the heading over the warning signs on the outcome card, in Sinhala and in Tamil ("Go to the emergency unit now if"): each read "if it is like this" and now reads "if any of these", which spells out what the English leaves implied, and PR #126 and #50 both leave that for a native speaker or a clinician to confirm. The other two are the Tamil profile title and a Sinhala field hint. `[confirm before submitting]`

   What nobody has checked: how either language reads to a native speaker; whether a clinician accepts the safety strings; the reading level; and how any of it looks on a phone. Layout tests for the profile screen, the recording row (Cancel beside Done) and sign-in in Sinhala and Tamil at phone width were added by PR #149, which closed #130; they run on a laptop, and nobody has seen those screens on a phone. Nor has anybody verified the standing instruction on which pull requests are merged after an agent review that said "Needs a person: yes". On `main` at `8663a17` there are seven, by number: PR #125 and PR #126; then PR #129 and PR #132, which changed how later reviews check a new string and two sentences of the architecture document; PR #140, which changed the Gemini model, its location and its settings, the request builder, and what the architecture document says of where a patient's words are processed; PR #145, which made the app start Firebase and App Check, added the Google services plugin to the Android build, and changed what the architecture document says of the Firebase setup; and PR #151, which changed when the app may call Google sign-in on an iPhone. The review of the fifth pass's own pull request (#153) gave the same verdict, and that pull request is not merged as this is written; if it is merged the same way it is the eighth, and a later pass adds to this list by number. The instruction quoted in each "Merge decision" comment is an agent's quotation of what a person typed in the orchestrator session, and the repo holds no other record of it. `[confirm before submitting]`

   Who decided: the choice to let an agent draft these strings was made on 8 Dec 2026 by the agent session that was orchestrating the build, as its recommended option, after it asked a person and had no answer. It is recorded on #50 and on PR #126 so that a person can reverse it; reverting PR #126 brings back the English copies. `[confirm before submitting]`
3. **Every directory row is an example.** All 18 rows, the 10 in `content/directory/anuradhapura.csv` and the 8 in `colombo.csv` (#215), are marked `synthetic`. The Anuradhapura hospital names and grades are real, from a Ministry of Health circular. The Colombo names are as OpenStreetMap gives them, with no other source recorded (#215). The clinic days, hours, services and what to bring are placeholders, because no public source gives them (PR #81). The app labels each row "Example listing: these details are not real" (F3; `directory_synthetic` in `app/lib/l10n/app_en.arb`).
4. **The Google AI call is built, and no record shows the app or the eval tool making it.** Since PR #145, merged on 8 Dec 2026, `app/lib/app/bootstrap.dart` starts Firebase and App Check before the first screen. It starts them from two Firebase config files that are not in the repo: they hold the project's API keys, so each machine that builds the app supplies its own copy, and git ignores both (#4; `docs/architecture.md`, One-time setup). A build made from the repo alone has neither file. In it Firebase is not started, the app skips sign-in, and a typed answer falls back to tapping a choice. A build that has the two files is meant to ask for sign-in and to be able to call Gemini. The author of PR #145 built one for the iPhone simulator and could not launch it, and its reviewer built for the simulator without the files. On 9 Dec 2026 agent sessions started builds with the files on the iPhone simulator: Firebase started and the sign-in screen showed (#4, comments of 09:44 and 10:45 UTC). In the one with the `AI_TREE` switch on, every Gemini call failed before it was sent, because that build had no registered App Check debug token (#208). No record shows an Android build. So no completed sign-in is recorded, and no Gemini call has been made from the app. Since PR #140, merged on 8 Dec 2026, the code names the model `gemini-3.5-flash-lite` at Google's `global` location; the model it named until then is retired ("Google AI products used"). On 8 Dec 2026 an agent session, at a person's request, began the Firebase setup on the cloud side and made three one-line test calls straight to Vertex AI, with no patient text. The comments on #4 record both. Neither is the app calling Gemini. No record shows the app running on a phone or an emulator (#20). "What works today" and "How you use Google AI" give the detail. `[confirm before submitting]`

It must not be used by real patients. A clinician signs off all clinical content before that (T7, M2).

### Google AI products used

*A tick list, not a text field: 14 products, and at least one must be ticked. The form's help asks for every Google AI product the prototype actually uses.*

**For the field:** `[confirm before submitting]` A person ticks the boxes. Two options on the list match what the app is built to use: "Vertex AI" and "Firebase AI Logic (Genkit)". Ticking a box says the prototype actually uses that product. On `main` the call through both is built and unit-tested. Since PR #145 a build that is given the project's Firebase config is meant to start Firebase. Such builds were started on the iPhone simulator on 9 Dec 2026 (#4, #208), and no record shows the app or the eval tool calling Gemini. Whether to tick them on that footing is a person's call. It is the same call as the one in the checklist, "The decision that shapes the rest". The form needs at least one box.

**Behind it.**

- **The list.** Its 14 options, as the page's script gives them: Gemini API, Google AI Studio, Vertex AI, Gemma, Agent Development Kit (ADK), Vertex AI Agent Engine, Gemini Live API, Imagen, Veo, Vertex AI Search, Document AI, Speech-to-Text / Text-to-Speech, Cloud Translation, Firebase AI Logic (Genkit). None is called "Gemini" alone. "Gemini API" is the nearest by name. The app is built to reach Gemini through Vertex AI and never through the Gemini Developer API (the route, below), so whether that option describes it is a person's reading. Confirm the list in the portal (checklist step 1). `[confirm before submitting]`
- **A tick list holds no caveat.** The text the earlier draft had for this field said that the call is built and unit-tested, and that no record shows it being made. A tick list has no room for that. The same statement is now in the field texts of "How you use Google AI" and "What works today".
- **State today, in the repo.** The Gemini call is built and unit-tested, and no PR, log or issue records a call from the app or from the eval tool. A build made from the repo alone cannot make one: the repo holds no Firebase config, so in that build Firebase is not started. Since PR #145 `app/lib/app/bootstrap.dart` starts Firebase and App Check when the build has the two config files a machine supplies (#4; `docs/architecture.md`, One-time setup). Its tests run it with the native side faked (`app/test/app/bootstrap_test.dart`). No build with the config has been started on a phone or an emulator. Builds with it were started on the iPhone simulator on 9 Dec 2026 (#4), and none called Gemini (#208). PR #38, which added the call, says the model, the location and the request format have not been checked against a live project. `[confirm before submitting]`
- **What #4 records since, on the cloud side.** Five comments on #4, made between 08:27 and 08:46 UTC on 8 Dec 2026, are agent sessions' accounts: four of work one session did on the cloud side at a person's request or yes, and one of a person's decision. This draft read the comments, not a console or a log. They record as done: a Google Cloud project with billing on and a budget alert; Firebase added to it; the Android and iOS apps registered; phone sign-in turned on, with test numbers; and App Check debug tokens registered, with enforcement off. They record as not done: Google sign-in, the Android fingerprints, the restriction of the API keys, the Cloud Build trigger, and a call through Firebase AI Logic itself. They also record a person's decision, relayed from one session to another, that no API key is committed: the Firebase config files are supplied on each machine and git-ignored. None of the cloud-side work is in the repo. The repo side came later, with PR #145 ("State today", above). The last comment on #4, made at 10:33 UTC on 8 Dec 2026 after that merge, lists what is left, each item for a person: Google sign-in; the Android fingerprints and the first Android build; seeing the app start with Firebase on a phone, sign in, and send one typed answer to Gemini; App Check enforcement and the restriction of the API keys; the Cloud Build trigger; and iPhone backups, which can still include the profile (#122). The fifth pass read that comment and not the earlier ones again. `[confirm before submitting]`
- **Three test calls.** The same comments record three calls made straight to Vertex AI on 8 Dec 2026, each with a one-line prompt and no patient text. The model the code now names, `gemini-3.5-flash-lite`, answered at the location `global` and at `asia-south1`. The model the code named until PR #140, `gemini-2.5-flash`, returned 404 at `global`. That session made them itself: they are not calls from the app or from `tools/eval`, and they did not go through Firebase AI Logic. They show that the new model answers a one-line prompt and that the old one does not. That is all that calls have shown. Nothing shows that the model takes the app's request and schema, that it answers through Firebase AI Logic, or how well it reads an answer in any language (`gemini_model.dart`; `docs/architecture.md`, The Gemini call). The comment says the call at `asia-south1` does not show where the text was processed. `[confirm before submitting]`
- **The model, its location and its settings.** On `main` at `a86c4f0`, `app/lib/gemini/gemini_model.dart` names `gemini-3.5-flash-lite` at Google's `global` location, with the thinking level `MINIMAL`, the lowest that model takes, and no temperature. PR #140 (T62, for #136) made the change and was merged on 8 Dec 2026. Until then the code named `gemini-2.5-flash` in `asia-south1`, at temperature 0 with a thinking budget of 0. #136 records that Google's model lifecycle page, read on 8 Dec 2026, lists that model with a retirement date of 20 October 2026, and names `gemini-3.8-flash` or `gemini-3.5-flash-lite` as its replacements. Three things follow, and the submission has to say each plainly wherever it speaks of the call. **(1) The location.** With `global`, Google gives no guarantee of where a patient's words are processed ("Risks and safeguards", Privacy). **(2) No temperature is sent.** By `gemini_model.dart`, Google's page for this model says it ignores a custom one. So extraction cannot be pinned to repeat: the same words can map to different ids from one call to the next, results of `tools/eval` can differ between runs, and one eval run is a sample (`docs/architecture.md`, The Gemini call). The schema's enums and the app's check against the bank hold whatever the model returns (C5), and the engine still gives the same questions and the same card for the same answers (T4). Whether a typed answer falls under T4's "the same inputs" is a person's call, which the "Merge decision" comment on PR #140 leaves open. **(3) What calls have shown.** The three test calls above, and nothing more: no call from the app or from `tools/eval` has been made. **Who chose.** Two comments on #136 record that a person chose the model, and then the location. Each quotation is an agent session's. The one for the location reached the orchestrator relayed by another session, and the repo holds no other record of either. Nobody chose the two settings: the model forces them (the same "Merge decision" comment). The agent review of PR #140 said "Needs a person: yes", because the PR changes the request builder and the architecture document. The orchestrator session merged it on a standing instruction that only its own quotation records ("What you built", Read this first, point 2). This draft did not read Google's pages itself; the review of PR #139 read the lifecycle page's row and records the same dates. Before submitting, read `gemini_model.dart` again, and write here what it says then. `[confirm before submitting]`
- **The route.** Firebase AI Logic with the Vertex AI backend, never the Gemini Developer API (`app/lib/gemini/firebase_gemini_transport.dart`; test "lib/gemini/ uses the Vertex AI backend, never the Gemini Developer API"). The reason given in `docs/architecture.md` is health-data privacy: Vertex AI prompts are not used to train Google's models.

### How you use Google AI

*Text, 50 to 1500 characters. The form's help asks what each product does in the solution and why it was chosen, and how the team checked that the results are good.*

**For the field:**

In the app as submitted, Gemini has one job. When a patient types or speaks an answer, Gemini maps it onto question ids and answer ids the app already knows. One sentence can fill several answers.

It returns ids only, through structured output. The response schema is built per request from the question bank, and makes each question an enum of its own answer ids. The app checks every pair against the bank again.

It never decides anything about safety, and never writes a word the patient reads. Danger signs, the next question, the urgency and the place to go are decided by plain Dart code. Code matches typed text for danger signs before any call; on a hit, the model is never called.

It gets little: the answer, the language, an age band, the sex, the id of the question on screen and the question bank. Unit tests check that no name, phone number, email, user id or year of birth is in a request.

The route is Gemini on Vertex AI, through Firebase AI Logic, at Google's global location: Google gives no guarantee of where a patient's words are processed. No temperature is sent, so the same words can map to different ids on another call, and one eval run is a sample. `[confirm before submitting]` No record shows the app or the eval tool making the call: the only calls recorded are three one-line test calls with no patient text. So there is no figure for how well it reads Sinhala, Tamil, romanised or code-mixed answers: 186 test sentences are written, and none has been sent. Voice is off. `[confirm before submitting]`

**Behind it.**

**What the limit left out, kept here.** The closed schema means the model cannot return a question or an answer that does not exist (the response schema, below). A header filter drops the sign-in token the SDK would attach (`app/lib/gemini/header_filter.dart`). The form asks how the results were checked: nothing has checked them yet, and the field text says so. A hit on the danger-sign check goes to the emergency card (E3, in the table below). The model, its location and its settings, what no temperature means, and the three test calls of 8 Dec are under "Google AI products used".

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

**Not measured.** There is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers. No PR or log records the eval tool (`tools/eval`) being run against Gemini, and PR #38 says it was not. When it is run, one run is a sample: no temperature is sent, so the same sentence can map to different ids on another run, and two runs can give different figures (`docs/architecture.md`, The Gemini call, and the table under "How the acceptance criteria get checked"). `[confirm before submitting]`

- **The scenarios for it are on `main` since PR #133** (T56, merged at `d740773`): 186 typed-answer scenarios in six files under `content/scenarios/extraction/`. 58 are in English, 27 each in Sinhala script, Tamil script, romanised Sinhala and romanised Tamil, and 20 are code-mixed. Each is a sentence a patient might type and the answers a careful reader fills from that sentence alone. Eighteen of them say the same thing in each of the five single-language files, so that a first run can compare the languages like with like.
- **An AI agent wrote every sentence and every expected answer.** No clinician and no native speaker has read one. The comment at the top of `tools/eval/lib/scenarios.dart` says so since PR #146: the expectations are the scenario author's, no clinician wrote or has read them, and the ones in `content/scenarios/extraction/` are an AI agent's. Until then it called them "the answers a clinician expects Gemini to fill". The expectations carry no cited source: the review rule that asked for one beside each scenario's `expect` was narrowed for extraction scenarios by PR #138. That was an agent session's choice, and no person was asked (#135; the rule says so in place).
- **None of the 186 has been sent to Gemini.** PR #133 says no call was made. Its own checks echo the expectations back through a stand-in, which shows only that they are well formed. Its author and its reviewer each ran every sentence through the app's red-flag matcher, with scripts kept outside the repo: none fires, so each would reach the model. Since PR #146 (T63) a test keeps that so: `app/test/scenarios/extraction_red_flags_test.dart`, part of the app's `flutter test`, runs every typed sentence of every `extraction:` list through the app's red-flag matcher, for its scenario's own age band, and fails on one that fires. On `8663a17` it reads 186 sentences and none fires ("What works today", The app's tests). Two limits, from the review of that PR and recorded on #147: the test passes on a smaller set of sentences than today's, as long as one is left, and it reads the rules from the bundle as last built, so it sees a new pattern only once the bundle is rebuilt.
- **The first run is a step on #4** (the comment there from T56). It is 186 paid calls, one per scenario. The model change it waited for is merged (PR #140). `[confirm before submitting]`

**For "use of Google AI and technical depth", what a judge can check in the code:**

- Structured output with a schema generated per request from the question bank, so the model's output is closed to known ids (`app/lib/gemini/response_schema.dart`).
- One request builder, with a test that only text from the content bundle, the request's fields and the answer are in a request (`app/test/gemini/privacy_test.dart`).
- A header allowlist that drops the ID token the SDK adds (`app/lib/gemini/header_filter.dart`).
- The Vertex AI backend rather than the Developer API, pinned by a test.
- An eval tool that sends the app's own request, prompt and schema to Vertex AI (`tools/eval`), and 186 scenarios for it. No record shows it run against Gemini. `[confirm before submitting]`

### Architecture

*Text, 30 to 1500 characters. The form's help asks how the parts fit together: interface, back end, data and AI.*

**For the field:**

The app is Flutter, one codebase for Android and iPhone.

Clinical content is data, not code. Each kind of problem has a table: possible causes, a bank of questions with fixed answers, and rows saying which answers support a cause or rule it out. The red flags, the tips and the hospital directory are data too.

A build step refuses to build when a string is missing in any of the three languages, a cause has no urgency, service, likely test or warning sign, or card text holds a banned term: an illness named as a conclusion, a medicine, a dose, or diet or fluid advice.

All safety logic is plain Dart with no clock, no randomness and no network: the red-flag matcher, the engine that picks the next question, and the card builder. The same answers always give the same questions and the same card.

Gemini is called only for a typed or spoken answer, after the red-flag check on typed text, and returns ids only. It runs at Google's global location, with no guarantee of where a patient's words are processed, and with no temperature, so the same words can map to different ids on another call. It is built, and no record shows the app calling it. `[confirm before submitting]`

There is no backend of our own and no database. The language and the profile are stored on the phone.

Offline: the emergency card, the 1990 button, the tips, the directory and an assessment answered with buttons need no network. Only a typed or spoken answer needs it, and, once sign-in works, the first sign-in. `[confirm before submitting]`

**Behind it.**

- **The app** is Flutter, one codebase for Android and iPhone, with Noto Sans Sinhala and Tamil bundled as fonts (`app/pubspec.yaml`).
- **Clinical content is data, not code.** Each kind of problem has a table: possible causes, a bank of questions with fixed answers, and rows saying which answers support a cause or rule it out (T1; `content/pathways/`). On this commit the fever table has 13 causes, 18 questions and 20 evidence rows, with a cap of 18 question screens; the cough table has 12 causes, 17 questions and 16 evidence rows, with a cap of 17. Each count of questions includes the screening questions the two tables share.
- **The bundler** (`tools/bundle`) refuses to build when a file has no `reviewed_by`, a string is missing in one of the three languages, a cause has no urgency band, service, likely test or warning sign, an id is unknown, or card text contains a term from `content/banned-terms.yaml` (T2, L1, D3, D4, D6). It checks that `reviewed_by` is filled in, not what it says.
- **All safety logic is plain Dart** with no clock, no randomness and no network: the red-flag matcher, the differential engine and the card builder. The same answers always give the same questions and the same card (T4).
- **Stored on the phone, and nowhere else by the app:** the language, and the profile (`app/lib/storage/stores.dart`). There is no backend of our own and no database. Two things worked out from the profile go to Gemini with a typed answer: the age band and the sex ("Risks and safeguards", Privacy).
- **Firebase and App Check are meant to start when the app starts, if the build has the config.** Since PR #145, `app/lib/app/bootstrap.dart` is written to start both before the first screen, from two config files that each machine supplies: `app/android/app/google-services.json` and `app/ios/Runner/GoogleService-Info.plist`. They hold the project's API keys, so git ignores them and they are never committed (#4; `docs/architecture.md`, One-time setup). The App Check debug token is passed in by name when the app is built, and is in no file of the repo. Without the config the start-up is written to report the error and go on: no sign-in is asked for, a typed answer falls back to tapping, and the 1990 button and the emergency card are untouched. Unit tests cover the start-up itself, with the native side faked (`app/test/app/bootstrap_test.dart`), and the first open without sign-in (`app/test/features/onboarding/redirect_test.dart`). The app also builds for the iPhone simulator with the config and without it. On 9 Dec 2026 builds with the config were launched there: Firebase started and the sign-in screen showed (#4). No Android build has been run, and the app has not been started on a phone either way. App Check uses its debug provider only, and enforcement is off, so it does not protect the project yet. `[confirm before submitting]`
- **Offline:** the emergency card, the 1990 button, tips, the directory and an assessment answered with buttons need no network (E2, Q3). In a build with no Firebase config, which is what the repo alone gives, only a typed or spoken answer would use it. A build that has the config is meant to ask for sign-in at the first open, and the first sign-in needs the network too (`docs/architecture.md`, Offline). No sign-in has been made. `[confirm before submitting]`

The full design is in `docs/architecture.md`.

### Other tools and services

*A tick list, not a text field, and optional: 8 options. The form's help asks for the rest of the stack.*

**For the field:** `[confirm before submitting]` A person ticks the boxes. The options are Firebase, Cloud Run, BigQuery, Next.js / React, Flutter, Python, Node.js and Runs locally. "Flutter" matches the app as it is. "Firebase" matches the design: sign-in and App Check are built for it, and since PR #145 the app is meant to start Firebase when a build has the project's config. Such builds have been started only on the iPhone simulator, on 9 Dec 2026 (#4), and no completed sign-in is recorded. "Runs locally" may fit an app with no backend, whose button-only parts need no network; that is a person's reading. Nothing in the repo uses the other five.

**Behind it.** A tick list cannot hold the list the earlier draft had for this field. It is kept here, for the person who ticks the boxes, and for any question about the stack:

- **Flutter and Dart**, for the app, the content checker and the eval tool.
- **Firebase Auth**, for sign-in by phone number or Google account, and **Firebase App Check**, to keep the Gemini route for the app alone. Both are in the design, and since PR #145 the app is meant to start Firebase and App Check when a build has the project's config. Such builds have been started only on the iPhone simulator, on 9 Dec 2026 (#4, #208). No completed sign-in is recorded. An agent session sent the team's registered iOS debug token to App Check directly and got an App Check token for it; no record says whether the app has exchanged one. App Check uses its debug provider only, and enforcement is off, so it does not keep anyone else off the Gemini route yet (`docs/architecture.md`, Deployment). `[confirm before submitting]`
- **Cloud Build**, to run the checks on every push. The build file is written. No trigger is connected, and no record shows a run. `[confirm before submitting]`
- **GitHub**, for the code, the task issues and the reviews.
- **Flutter packages** the app uses: `go_router` for navigation, `shared_preferences` for the profile on the phone, `url_launcher` for the 1990 dial, `record` for the microphone (voice is off), `google_sign_in`, and `http`.
- **Fonts:** Noto Sans Sinhala and Noto Sans Tamil, bundled in the app.
- The AI tools used to build it are under "How you built it".

Where to check:

- **Google services the design uses:** Firebase Auth for sign-in, Firebase App Check to keep the Gemini route for the app alone, Firebase AI Logic, and Gemini on Vertex AI (`docs/architecture.md`). Since PR #145 `app/lib/app/bootstrap.dart` calls `firebase_core` and `firebase_app_check` when the app starts. The config they start from is not in the repo: each machine supplies its two files, and git ignores them (#4; `docs/architecture.md`, One-time setup). Builds with the config have been started only on the iPhone simulator, on 9 Dec 2026: Firebase started there, and no completed sign-in and no Gemini call is recorded (#4, #208). On the cloud side the comments on #4 record a start: phone sign-in on, App Check debug tokens registered, Google sign-in turned on on 9 Dec 2026, and enforcement not on ("Google AI products used", What #4 records since). `[confirm before submitting]`
- **Cloud Build:** `cloudbuild.yaml` is written, and connecting the trigger to the repo is an open item on #4. `[confirm before submitting]`
- **The packages** are the `dependencies` in `app/pubspec.yaml`, each imported somewhere under `app/lib/`. The fonts are in the same file.
- **The other five options.** The repo has no Python, JavaScript or TypeScript file, and nothing in it uses Cloud Run or BigQuery (`git ls-files`, 8 Dec 2026).

### Architecture diagram

*A file, not text, and optional: PNG, JPG or PDF, up to 5 MB.*

**For the field:** `[confirm before submitting]` Not made. A person makes the picture and uploads it, or leaves the field empty. Two sources are in the repo:

- The text diagram below. It shows what runs today, apart from the Gemini step, which is built and which no record shows the app making. It is text, so it has to be drawn or captured as a picture first.
- Two diagrams in `docs/architecture.md`, "Components" and "Deployment", written in Mermaid, which GitHub draws on the file's page. Both show Firebase Auth, App Check, Firebase AI Logic and Gemini as parts of the running system, and "Deployment" also shows Cloud Build and Firebase App Distribution. None of them has been used from the app: since PR #145 the code is written to start Firebase and App Check when a build has the config, no such build has been started, the Cloud Build trigger is not connected, and nothing has been distributed ("Google AI products used", State today). If one of them goes into the form, mark those parts "designed, not yet run" in the picture itself: a file has no caption.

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

*Text, 30 to 1000 characters. The form's help asks what exists today for this problem, and what this solution does that those do not.*

**For the field:**

The approach is the new part: the model reads, and never writes or decides.

The model cannot talk to the patient. In a chat assistant the model writes the reply. Here Gemini is built to return only ids from a fixed list, and every word on screen comes from content in the repo. So "never names an illness as its conclusion" holds by design, not by a prompt.

The clinical reasoning is a table, not a prompt. Plain code picks each next question from it, so the same answers always give the same card. A clinician could read and correct the table, though none has yet.

Danger signs do not wait for AI or a network: code matches them on the typed words before any model call. The emergency card and the 1990 button work with no network in tests on a laptop.

This compares the design with a chat-style assistant in general; no existing app was surveyed. The content is not clinically reviewed, and no record shows the app running on a phone or calling Gemini. `[confirm before submitting]`

**Behind it.** The idea is stated in `docs/architecture.md`, "The idea". The closed schema is `app/lib/gemini/response_schema.dart`. The tables are `content/pathways/`, and the engine that reads them is `app/lib/engine/differential/table_differential_engine.dart`. The red-flag check before any call is `_onTyped` in `app/lib/flow/assessment_flow.dart`. The wording check is the bundler's scan against `content/banned-terms.yaml`; a list catches only the terms on it. The opening question and the buttons are UX principles 3 and 4 in `docs/requirements-and-ux.md`. "Risks and safeguards" says where each of these falls short.

The form asks what exists today for this problem. This draft did not survey existing apps, so it makes no claim about any named product. The field text says only that the comparison is with a chat-style assistant in general. If the team knows the existing tools, a person adds that. `[confirm before submitting]`

What the limit cut from the field text, kept here:

- Because Gemini returns only ids from a fixed list, the app cannot show invented advice.
- **The table.** For each kind of problem there is a table of possible causes, a question bank, and rows saying which answers support a cause or rule it out. The same answers always give the same questions as well as the same card.
- **Danger signs** are matched in Sinhala, Tamil, English and romanised text. The Sinhala and Tamil patterns are drafts no native speaker has read.
- **The build refuses unsafe wording.** A check stops card text that contains a term from a list of banned wording: illness names as a conclusion, medicines, doses, and diet or fluid advice. A list catches only the terms on it.
- **It starts with a question and buttons, not an empty chat box,** for someone who is unwell and may not type easily.
- The tables and patterns are an AI agent's drafts that no clinician has reviewed. What is new here is the design, not proven clinical content.
- The claim is "never names an illness as its conclusion", and no wider one. Five of the 11 health tips name an illness in their own text, as general information (`demo-script.md`, shot 7). And since 8 Dec 2026 an outcome card outside the emergency band can list two or three possible causes by name, never one, behind a tap and with the line "This is not a diagnosis." (D9, #158; "What works today"). Those names come from the content like every other word, and are an AI agent's drafts that no clinician has checked.

## Working prototype

*Scored on: Working prototype, 15%. The page asks to show it working, says it does not need to be hosted, and says a demo video of the real prototype is enough. The criterion asks whether the prototype works end to end, as the demo video shows it.*

A build made from the repo alone has no Firebase config, so a video of it cannot show the Gemini call or a sign-in (`demo-script.md`, recording A). Since PR #145 a build that has the config is meant to show both. Such builds have been started only on the iPhone simulator, on 9 Dec 2026, and neither a completed sign-in nor a Gemini call is recorded there (#4, #208). A person decides whether to submit on that footing (checklist, "The decision that shapes the rest"). `[confirm before submitting]`

### Demo video

*A link, required. By the page's script: 3 minutes or less, showing the real prototype in use, on YouTube or Google Drive, and viewable by anyone with the link.*

**For the field:** `[confirm before submitting]` The link to the video. It is not recorded yet. A person records it from `demo-script.md`, puts it on YouTube or Google Drive so that anyone with the link can view it, and puts the link here.

**Behind it.** The page asks for a video of 3 minutes or less that shows the real prototype working. Where the video goes is from the page's script, not from the page as drawn: confirm it in the portal (checklist steps 1 and 11). Open the link in a browser that is not signed in before submitting. No record shows the app running on a phone, so every shot is untried (#20).

### Code repository

*A link, required. By the page's script: a public repository with a README that says how to run it.*

**For the field:** https://github.com/JanakaSandaruwan/suwa-maga `[confirm before submitting]`

**Behind it.** The repo is private today (`gh repo view`, 8 Dec 2026). The page asks for the code in a public repository. Making it public is a person's step, after reading what becomes visible (checklist step 14). Then check that the link opens in a browser that is not signed in (#22). The form's help also asks for a README that says how to run the project. `README.md` has run steps since the fifth pass's pull request, for #141 (T66): what to install, the content bundle, the checks, the Android build and the iPhone build, where the two Firebase config files go and that they are never committed, how the App Check debug token is passed in by name, and what a clone with no Firebase config gives. The fifth pass ran the steps that its Mac can run, in the README's order, in a fresh checkout with no Firebase config: the bundle, the bundler's checks and the app's checks pass ("What works today", The numbers), and `flutter build ios --simulator --debug` builds an app that was not launched, because that Mac has no simulator runtime. It did not run `flutter build apk`: that Mac has no Android SDK, and no record shows anyone running that build. Nor has anyone started a build made with the Firebase config. The README says each of these. `[confirm before submitting]`

### Live link

*A link, optional. By the page's script: a link judges can try, to be kept running until 3 Jan if one is given.*

**For the field:** `[confirm before submitting]` None today. Leave the field empty unless a person publishes a build and has tried it.

**Behind it.** The app is a phone app and is not hosted anywhere. No PR records an Android build, so there is no file to share either. The page says hosting is not required.

### What works today

*Text, 20 to 1000 characters. The form's help asks what works end to end and what is still mocked or missing, and says that honesty here counts in the team's favour.*

**For the field:**

"Works" means the code is on main and automated tests pass on a laptop. No record shows the app run on a phone or an emulator, an Android build, a sign-in, or a Gemini call from the app or the eval tool. `[confirm before submitting]`

Works in those tests, offline: language choice, the profile, a button-only assessment (fever; cough or difficult breathing), the danger-sign check, the check screen, the outcome card, the emergency card and the 1990 button, health tips and the hospital directory.

Google sign-in is on; no sign-in has completed. `[confirm before submitting]` Untried from the app: phone sign-in and typed answers read by Gemini. Both need the team's Firebase config. Voice is off. Behind a switch, off and unmeasured: Gemini writes the questions.

The clinical content is not clinically reviewed. The Sinhala and Tamil are an AI agent's drafts that no native speaker has read; M1 requirements L5 and L6 are not met. `[confirm before submitting]` Every hospital listing is an example.

1754 tests pass, with a stand-in for Gemini. They are not accuracy figures. `[confirm before submitting]`

**Behind it.**

**The state of each part.** The field text is cut from this table, which a plain text field cannot hold. "Works" means: the code is on `main`, and automated tests pass on a laptop. **Nobody has recorded running the app on a phone or an emulator yet.** No record shows an Android build, a sign-in, or a call to Gemini from the app or from the eval tool. `[confirm before submitting]`

| Part | State at `8663a17` |
| --- | --- |
| Choosing a language: three buttons, each in its own script; saved; changeable from every screen | Works. With Sinhala or Tamil chosen, the app's own strings show in that language, as agent drafts no native speaker has read. `[confirm before submitting]` |
| Profile: name, year of birth, sex, and a pregnancy question where relevant; stored on the phone; can be changed | Works. |
| Sign-in by phone number or Google account | **By Google: turned on in the project on 9 Dec 2026; on the iPhone simulator the button opens iOS's sheet for accounts.google.com, and no sign-in has been completed. By phone: untried.** The code and its tests exist. Since PR #145 the app is meant to start Firebase when the build has the machine's two config files, and then to ask for sign-in at the first open. A build made from the repo alone has neither file, so it skips sign-in: first open goes language, profile, home. Builds with the config have been started only on the iPhone simulator, on 9 Dec 2026 (#4). #4 records phone sign-in turned on in the cloud project on 8 Dec 2026, with test numbers, and says no sign-in has run on any device. Google sign-in was turned on there on 9 Dec 2026. With a plist that has the client id, the Google button opens iOS's sheet for accounts.google.com (#4, 10:45 UTC). On an iPhone build whose plist has no client id, tapping it was expected to end the app (#142, read from the sources and not run). Since PR #151 the app does not call Google sign-in on such a build, and the tap is meant to show "Sign-in is not working right now" and leave the app running. Unit tests show that. PR #151 records that nothing was run on an iPhone or a simulator, and on 9 Dec 2026 it was seen on the iPhone simulator, with a plist that had no client id (#4, 09:44 UTC). One case is still expected to end the app: a plist that has a client id but not the URL scheme that goes with it (#150, T67). `[confirm before submitting]` |
| Assessment answered with buttons, for fever and for cough or difficult breathing | Works, with no network and no model call. |
| Red flags: 15 rules, checked on every answer, and on typed text before any model call | Works. The check on typed text needs no network. |
| Typed answers read by Gemini | **Untried.** The request builder, schema, parser and transport are written and unit-tested. In a build made from the repo alone Firebase is not started, so every call fails, and the screen asks the patient to tap a choice or type again. A build that has the Firebase config is meant to make the call. Such builds were started only on the iPhone simulator, on 9 Dec 2026, and none made the call (#4, #208). Since PR #140 the code names `gemini-3.5-flash-lite` at Google's `global` location, and no call from the app has tried it. `[confirm before submitting]` |
| Spoken answers | **Off.** No record shows spoken Sinhala tested. Voice needs the Gemini call, so it also waits for the Firebase setup. `[confirm before submitting]` |
| "This is what I understood": every answer played back before any result, and fixable | Works. |
| Outcome card, and "Show this to the doctor" | Works. |
| Possible-causes line | Works, and on since 8 Dec 2026 (T69, #158; later than `8663a17`), on Janaka's request and with no clinician's sign-off. Behind a tap, an outcome card outside the emergency band lists two or three possible causes, never one, with "This is not a diagnosis." The names are an AI agent's drafts from the sources each table cites. No clinician has checked one, and no native speaker has read the Sinhala or Tamil. The numbers below say how often it shows. `[confirm before submitting]` |
| "I cannot check this kind of problem yet" card, with warning signs and the OPD | Works. |
| Emergency card and the 1990 button | Works in tests. No record shows 1990 dialled from the app on a real phone. `[confirm before submitting]` |
| Health tips: 11 tips in two topics, each with its source and the date it was published | Works, with no network. |
| Directory: 18 listings for 16 hospitals in Anuradhapura and Colombo districts, each with a last-updated date, nearest first when the phone gives its location (#215) | Works, with no network. Every row is an example. The sort by distance was tried only in a browser with a made-up position; not on a phone. |
| "This is a test version. A doctor has not checked this advice yet." on the outcome card, the not-covered card and the tips screen | Works, in the three languages. The Sinhala and Tamil of the notice are agent drafts no native speaker has read. `[confirm before submitting]` |
| Past assessments | Not kept at all. |

**How it was tested.** On a laptop, on the code of T69's branch (`main` at `decd566` with T69's changes, #158), with no Firebase config present: 1754 automated tests pass. Among them, 612 scenarios each run one patient through the real app and the real content, and every one ends on the urgency it expects; all 373 that expect the emergency card reach it. These are not accuracy figures. A stand-in plays Gemini in every run. An AI agent, not a clinician, set the expected results. The typed sentences in Sinhala and Tamil are an AI agent's drafts. And a laptop is not a phone. `[confirm before submitting]`

**Where to check each row of the table.**

| Part | Requirements | Where to check |
| --- | --- | --- |
| Choosing a language | L2, L3 | `app/lib/features/language/`, `app/test/app/router_test.dart`, `app/test/features/language/translations_test.dart` |
| Profile | P1 to P4 | `app/lib/features/onboarding/profile_screen.dart`, `app/lib/storage/stores.dart`. "Risks and safeguards", Privacy, says which parts of it go with a typed answer. |
| Sign-in | A1 | `app/lib/app/bootstrap.dart` (starts Firebase and App Check when the build has the config; `app/test/app/bootstrap_test.dart` runs it with the native side faked), `app/lib/features/onboarding/onboarding.dart`, test "a first open before Firebase starts (T03) goes language, profile, home" in `app/test/features/onboarding/redirect_test.dart` |
| Assessment answered with buttons | C2, C9 | Test "reaches the card with no network and no model call (Q3)" in `app/test/flow/assessment_flow_test.dart`; the scenario runs below |
| Red flags | R1 to R5, E3 | `content/redflags.yaml`, `app/lib/engine/redflags/`, test "typed text is checked before any model call; a hit never reaches the model" in `app/test/flow/assessment_flow_test.dart` |
| Typed answers read by Gemini | C3 to C6 | `app/lib/main.dart` (the comment on `extractor:`), `app/lib/gemini/` |
| Spoken answers | C3, L8 | `app/lib/main.dart` does not turn voice on, and no record shows spoken Sinhala tested (#12). Voice needs the Gemini call, so it also waits for #4. Both platforms declare the microphone since PR #118. Test "with content.json, the flow over it, voice off" in `app/test/flow/main_test.dart`; `app/test/platform/platform_settings_test.dart` |
| "This is what I understood" | C7 | `app/lib/features/assessment/check_screen.dart` |
| Outcome card, and "Show this to the doctor" | D1 to D7 | `app/lib/features/outcome/` |
| Possible-causes line | D9, D3 | `show_possible_causes: true` in both tables, each cause's `label` and the `other_common_causes` list: `content/pathways/*.yaml`. Which names a card gets: `app/lib/engine/differential/table_differential_engine.dart` and `app/lib/engine/card/content_card_builder.dart`. The tap and the disclaimer: `app/lib/features/outcome/possible_causes_line.dart`. Every card the buttons can reach in the two tables: `app/test/engine/content_tables_test.dart`. The line in Sinhala and Tamil at phone width, in the bundled fonts: `app/test/features/outcome/possible_causes_layout_test.dart`. The decision and whose it is: the dated note under D9 in `docs/requirements-and-ux.md` |
| "I cannot check this kind of problem yet" card | C10 | `content/not-covered.yaml` |
| Emergency card and the 1990 button | E1 to E3 | `app/lib/features/emergency/`, test "dials on the tap itself, with nothing awaited first (E3)" in `app/test/features/emergency/call_1990_button_test.dart` |
| Health tips | H1 to H3 | `content/tips/`, `app/lib/features/tips/tips_screen.dart` |
| Directory | F1 to F3, Q3 | `content/directory/anuradhapura.csv` and `colombo.csv` (#215), `app/lib/features/directory/directory_screen.dart`, and `nearest.dart` for the nearest place first. The teaching hospital at Anuradhapura and the National Hospital in Colombo each have one listing for the OPD and one for the emergency unit. |
| The test-version notice | D10 | `app/lib/features/outcome/prototype_notice.dart`, `app/test/features/outcome/prototype_notice_test.dart`. The notice is not on the emergency card. |
| Past assessments | X3 | A store for them exists, and nothing calls it: `createSessionStore` in `app/lib/storage/stores.dart` |

Nobody has recorded running the app on a phone or an emulator yet (comment of 5 Dec on #4; the device pass is #20). PR #118 records one build for the iOS simulator, with nothing run on it. PR #145 records more, by its author and by its reviewer, with the Firebase config and without it; nothing was launched, because the Mac they were made on has no simulator runtime. On 9 Dec 2026 agent sessions launched builds on the iPhone simulator, with the Firebase config and the `AI_TREE` switch on. The first, of `main` at `93a0f8e`, started Firebase and showed the sign-in screen (#4, 09:44 UTC). Then `641caeb` (#4, 10:45 UTC; #208 records it in `README.md` and `docs/architecture.md`). That first build had no App Check debug token, so App Check refused the token the SDK made itself, and every Gemini call the app tried failed before it was sent. The session rebuilt it with the team's registered iOS token, which App Check accepted when the session sent it directly; no record says whether the rebuilt app has exchanged one. The rebuilt app has made no Gemini call. No PR records an Android build. `[confirm before submitting]`

**The numbers.** All numbers below are from one run on 8 Dec 2026, on a laptop, with Flutter 3.50.1, made by the sixth pass in T69's worktree, on T69's branch: `main` at `decd566` with T69's changes (#158), as they stood once the review of its pull request (#172) was answered. No Firebase config file was in the worktree, which is what the repo alone gives. So the numbers are a snapshot of that branch, and they are `main`'s only once T69's pull request is merged as it stood at that run. `decd566` has T68 (PR #157) and T67 (PR #155) on top of what `8663a17` had. The sixth pass did not run the checks on `decd566` itself: the figures given below for it (1701 tests, the bundler's 134, content version `5d13e32818cf74fe`) are the ones PR #157 and PR #155 record, each from its own branch with `main` merged in. The fifth pass's run was on its own branch, which differed from `main` at `8663a17` only in four documents; it gave 1697 tests, that same content version, a bundle of 943,818 bytes and the same routing totals. PR #151's description and its "Merge decision" comment record the same test total on that PR's own branch. The fifth pass also ran the checks at the two merges before: 1686 tests on `901bfc9` and 1663 on `f9f09ad`, each with the same content version and scenario totals. The agent session that merged PR #145 records the 1663 in its "Merge decision" comment, from that PR's head `9b6767e`. The fourth pass's run, on `a86c4f0`, gave 1630 tests and the same scenario totals. Any later merge can change them. Checklist step 12 has a person run the checks again, and replace these numbers, before submitting. `[confirm before submitting]`

**The content build.** From `tools/bundle`, `flutter pub get` then `dart run bin/bundle.dart`:

```text
Wrote …/app/assets/content.json: content version 11e714d84dc17a71, 2 presentations (0 errors, 0 warnings, 0 notices).
```

The file it wrote is 941,606 bytes. Both changed with T69, which changed the two pathway files: the version was `5d13e32818cf74fe` and the size 943,818 bytes from `fac76a6` to `decd566`, since no merge between them changed a file the bundle is built from. The file is smaller because causes of one disease now share one short name. At `2863cdd` the file was 423,712 bytes: the difference is the red-flag patterns PR #125 added ("Risks and safeguards", Known limits).

**The app's tests.** From `app/`, in that worktree: `flutter pub get`, `flutter analyze`, then `flutter test`. The lines below are the ones the run prints about the scenarios, with its last line; it also prints one line for each different list of names shown, and the lines of the table walk given after them:

```text
content/scenarios: 186 typed extraction sentences read from 6 files and run through the red-flag matcher, each for its own age band, against 15 rules of content version 11e714d84dc17a71: 0 fire a rule; content/scenarios/extraction/code_mixed.yaml 20; content/scenarios/extraction/english.yaml 58; content/scenarios/extraction/romanised_sinhala.yaml 27; content/scenarios/extraction/romanised_tamil.yaml 27; content/scenarios/extraction/sinhala.yaml 27; content/scenarios/extraction/tamil.yaml 27
fixtures: routing 31 of 31 (100%); red flags 11 of 11 (100%); buttons 19 of 19 (100%); english 6 of 6 (100%); native 2 of 2 (100%); romanised 2 of 2 (100%); code_mixed 2 of 2 (100%); every red-flag rule has a scenario
content/scenarios: routing 612 of 612 (100%); red flags 373 of 373 (100%); buttons 81 of 81 (100%); english 106 of 106 (100%); native 248 of 248 (100%); romanised 167 of 167 (100%); code_mixed 10 of 10 (100%); tag code_mixed 8 of 8 (100%); every red-flag rule has a scenario
content/scenarios: possible causes, cough_breathing: 18 of 28 outcome cards outside the emergency band show the line (18 on the table's names alone, 0 only with an other common cause)
content/scenarios: possible causes, fever: 53 of 53 outcome cards outside the emergency band show the line (28 on the table's names alone, 25 only with an other common cause)
content/scenarios: possible causes, in all: 71 of 81 outcome cards outside the emergency band show the line (46 on the table's names alone, 25 only with an other common cause); the line is never on the 124 not-covered cards, the 34 outcome cards in the emergency band or the 373 emergency cards
06:44 +1754: All tests passed!
```

All but the last are printed part-way through the run: the first by the test PR #146 added, the next two by the two tests that score routing, and the three `possible causes` lines by the count T69 added to the scenario test (D9). Ten of the 28 cough cards show no line: one disease is left on each, a cold or flu, and a single name is never shown. The last is the total: 1754 tests, in 6 minutes 44 seconds, on a laptop that was running other sessions' checks at the same time, so the time measures nothing. Some of it is new work: T69's table walk, below. PR #157 and PR #155 record 1701 tests on `decd566`, so T69 adds 53. The fifth pass's run, on `8663a17`, took 3 minutes 35 seconds for 1697; PR #157 added four, in `app/test/scenarios/extraction_red_flags_test.dart`, and PR #155 changed no test. At `a86c4f0` the total was 1630. PR #146 added 19 tests, all in `app/test/scenarios/extraction_red_flags_test.dart`, PR #145 added 14, all in `app/test/app/bootstrap_test.dart`, PR #149 added 23, under `app/test/features/`, and PR #151 added 11, in `app/test/auth/` (23 and 11 are those PRs' own counts; 1630, 19, 14, 23 and 11 make 1697). The two routing lines are the same as at `fac76a6`: T69 changed no question and no card but for the names in the possible-causes line. The 186 extraction scenarios of PR #133 are still not in the routing numbers, because the app runs none of them as an assessment. Since PR #146 it reads their typed sentences for the red-flag check, which is the first line. At `2863cdd` the total was 1509 tests: PR #125 added 119 scenarios and PR #126 added two tests.

**The table walk (T69).** For every age band and sex, `app/test/engine/content_tables_test.dart` follows every interview the buttons allow on each table, with the real red-flag matcher, engine and card builder and no screen, and checks the possible-causes rules on every card it reaches. It is skipped where no bundle has been built. The run prints:

```text
content tables: cough_breathing: 21806 endings: 22 on the emergency card, 286 outcome cards in the emergency band, 8 not-covered cards, 21490 other outcome cards, of which 21380 show the possible-causes line (2 names: 896, 3 names: 20484; 0 only with an other common cause) and 110 show none (80 with fewer than two names left, 30 where the cap weighed the not-covered card). Triage digest, names left out: ca481d7daca68e96
content tables: fever: 94756 endings: 40 on the emergency card, 89264 outcome cards in the emergency band, 0 not-covered cards, 5452 other outcome cards, of which 5452 show the possible-causes line (2 names: 648, 3 names: 4804; 648 only with an other common cause) and 0 show none (0 with fewer than two names left, 0 where the cap weighed the not-covered card). Triage digest, names left out: 7ed762c1c4ce0657
```

An ending is one age band and sex with one way of answering, or the card the question cap would give part-way through one. So these count ways to answer, not patients, and say nothing of how often a card would be seen. Of the 110 cough cards with no line, 80 have one disease left, and a single name is never shown. The other 30 have two names or more, and the question cap ended the interview while the not-covered card was still possible. No fever card is without the line, because the fever table adds "A viral fever, such as flu" where dengue alone is left: that is the 648. The digest is a hash of every ending: who, the answers, and the card's band, service, likely test, warning signs and whether the cap ended it, with the names left out. T69's pull request records the same two digests from `decd566`'s engine, card builder and names with only the switch turned on, which is its evidence that it changed nothing but the names.

`flutter analyze` reports "No issues found!" in `app/` and in `tools/bundle/`, and the bundler's own tests end `+153: All tests passed!` (`+134` at `decd566`, by PR #157's and PR #155's records).

From `app/`, `dart run test/features/language/translations.dart` prints its header line and then `0 strings are still English copies.` That shows each Sinhala and Tamil app string has a draft. It shows nothing about whether the draft is right ("What you built", Read this first).

**What the `content/scenarios:` line means.** Apart from the extraction scenarios, `content/scenarios/` holds 612 scenarios. Each is one patient: an age band, a sex, a language, the buttons they tap or a sentence they type, and the card the scenario expects, with the source for that expectation beside it. The test runs every scenario through the real app (router, screens, flow, red-flag matcher, engine and card builder) over the real content (`app/test/scenarios/support/runner.dart`).

- `routing 612 of 612`: every scenario ended on the urgency band it expects. The test fails below 90% overall or in any one script (`routingThreshold` in `app/test/scenarios/support/suite.dart`).
- `red flags 373 of 373`: every scenario that expects the emergency card reached it. Here the bar is 100%: one miss fails the run.
- `buttons`, `english`, `native`, `romanised`, `code_mixed`: the same count split by how the patient answered. "Native" is Sinhala or Tamil script.
- `every red-flag rule has a scenario`: each of the 15 rules fires in at least one scenario. A rule with none fails the run (PR #108).

Every scenario run is also checked for the rules listed at the top of `app/test/scenarios/support/checks.dart`. Among them: it ends on a card (D1); typed text is matched for red flags before any model call (E3); a must-not-miss cause is dropped only by a row that rules it out; the possible-causes line shows two or three different names from the content, or none, only where the switch is on, and never on an emergency-band or not-covered card (D9; the switch is on in both tables since 8 Dec 2026); every card string comes from the content, and none contains a banned term (D3); a captured model request carries the age band, sex and language and no name or year of birth (X1, X2). Each scenario is run twice and the two runs must match (T4).

**What these numbers do not show.** They are not an accuracy figure for the app or for Gemini.

- **Gemini is not in them.** In every run a stand-in plays the model and returns the answers the scenario file says the model should read. The numbers show that the red-flag patterns fire on the typed sentences and that the tables route as written. They say nothing about how well Gemini reads an answer ("How you use Google AI", Not measured).
- **The expected cards were not set by a clinician.** They were drafted from the cited sources by the same AI-assisted process that drafted the tables. 100% means the app does what the drafted content says. It does not mean the content is clinically right.
- **The typed sentences are drafts.** The Sinhala, Tamil and romanised sentences were written by an AI agent, not collected from patients, and no native speaker has checked them (#50).
- **Three scenarios record a known error on purpose.** They expect the emergency card for a baby of 30 weeks or 100 days whose age is typed in Sinhala or romanised Sinhala (the three ids ending `_over_triage` in `content/scenarios/redflags/redflags.yaml`). They pass because the app does send that baby to the emergency unit, which PR #125 chose over missing a younger one ("Risks and safeguards", Known limits). So 100% here includes three results that are more urgent than the rule means to be.
- **The screens are drawn in a test font.** Since PR #126 the layout tests that run in Sinhala or Tamil draw the drafted strings. Flutter's test font draws one square for each character, so a pass shows that a long line wraps without overflowing. It says nothing about real glyphs, stacked vowel signs or real line breaks (PR #126, the review's "Fit"). PR #149 added one test that measures titles and one-line labels in the bundled Sinhala and Tamil fonts (`app/test/features/language/real_font_fit_test.dart`); it runs on a laptop too.
- **A laptop is not a phone.** These are widget tests on a development machine (#20).

**Other tests worth knowing.**

- `app/test/gemini/privacy_test.dart`: a request "carries no name, phone, email, uid, profile id, device id, year of birth or history", and a call's headers "carry no ID token, uid, phone, email or other identifier".
- `app/test/features/language/translations_test.dart`: each of the two string files "is marked as an agent draft that no native speaker or clinician has checked (L5, L6)". The marker cannot be dropped without changing this test.
- `app/integration_test/app_test.dart`: the acceptance list as taps on the real buttons, written to run on a phone. It has run on the laptop only, over a fixture bundle (`app/test/scenarios/acceptance_widget_test.dart`). `[confirm before submitting]`
- Several pull requests record breaking the code on purpose to see a test fail, for example 57 deliberate breakages of the engine rules in PR #37. Those are the PRs' own reports; this draft did not repeat them.

**Not run for this draft.** `tools/eval`'s own `flutter analyze` and `flutter test`. The reviewer of PR #133 ran them on that PR's commit `d9c7402`, and records "No issues found!" and `+22: All tests passed!`. One merge has changed a file under `tools/` since `7fc891c`: PR #140 changed a help line in `tools/eval/bin/eval.dart` (`git diff --name-only 7fc891c a86c4f0 -- tools/` lists that file alone). PR #140's description says its reviewer ran the same two checks on that PR's commit `c645c1d`, with the same two results. One more merge has changed files there since: PR #146 changed a comment at the top of `tools/eval/lib/scenarios.dart` and added an ignore rule to `tools/eval/.gitignore` (`git diff --name-only a86c4f0 8663a17 -- tools/` lists those two alone). Its author did not run the two checks, and its reviewer did, on that PR's commit `aabb335`, with the same two results (the review comment on PR #146). Those checks were not run for this draft, in the fifth pass or before it. Those tests read their own fixtures, not `content/scenarios/`, and make no Gemini call.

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
| Possible-causes line on in both presentations, every name from the content, and the submission says the names are an agent's unchecked drafts (the line read "off in every presentation" until 8 Dec 2026, #158) | On in both. Every name comes from the content: checked on every scenario card, and on every card the buttons can reach in the two tables (`app/test/engine/content_tables_test.dart`). This draft says the names are unchecked drafts in "What you built" (Behind it), in the table above and in "Risks and safeguards" (Known limits). The form's field texts say only that the clinical content is not clinically reviewed, which covers the names. `[confirm before submitting]` |
| Prototype notice on every advice screen | Yes, in the three languages. Its Sinhala and Tamil are agent drafts no native speaker has read ("What you built", Read this first). `[confirm before submitting]` |
| Romanised and code-mixed input passes at the same rate | For red-flag matching and routing with a stand-in model: `romanised 167 of 167`, `code_mixed 10 of 10`. For Gemini itself: not measured. The 186 scenarios for it are written (PR #133) and none has been sent (#4). `[confirm before submitting]` |
| Phone and Google sign-in complete; the profile saves and reloads | Sign-in: not done (#4, #20). The profile saving is tested with fakes only. `[confirm before submitting]` |
| Choices render, with text and voice reachable on every question | Text: yes. Voice: off. `[confirm before submitting]` |
| Sinhala and Tamil render on a real Android device | Not done (#20). The fonts are bundled, and `app/test/features/language/script_fonts_test.dart` checks on the laptop that they have a glyph for every character the app's strings use. Nobody has seen the drafted app strings on a phone or an emulator. `[confirm before submitting]` |
| Reading level checked in three languages | Not done (#21). `[confirm before submitting]` |
| Emergency card and 1990 work with the network off | In tests only (#20). `[confirm before submitting]` |
| Synthetic directory rows labelled in the interface | Yes: test "a synthetic row carries a visible label; a real one does not (F3)" in `app/test/features/directory/directory_screen_test.dart`. |
| No outgoing model request carries a name, number or profile id, verified by inspecting it | By unit test. No real request from the app has been captured, and no record shows the app sending one (#4). `[confirm before submitting]` |
| AI tool list complete | Draft in `ai-tools.md`, with open questions for a person. `[confirm before submitting]` |
| Repo opens logged out; demo runs without a retake; template read by someone else | Not done (#22). `[confirm before submitting]` |
| The submission says plainly that the content is an unreviewed prototype and that its Sinhala and Tamil are agent drafts | In these drafts: "What you built" here, and `demo-script.md`. The submission itself is not written (#22). `[confirm before submitting]` |

## Responsible AI and what's next

*Scored on: Responsible AI and what's next, 5%. The page asks for the risks the team has thought about, and where this goes from here. The criterion names privacy, safety, bias and limitations, and a credible next step.*

### Risks and safeguards

*Text, 30 to 1000 characters. The form's help asks what could go wrong (privacy, safety, bias, wrong answers), what is done about it, and for the limitations by name.*

**For the field:**

The model returns only ids from a fixed list: it cannot put words on the screen, and decides nothing about safety. By the code and its unit tests, a request holds no name, phone number, email, user id or year of birth, unless the patient types one into an answer, and the sign-in token the SDK would attach is dropped. No real request has been captured. `[confirm before submitting]`

The clinical content is not clinically reviewed, and must not be used by real patients. The Sinhala and Tamil, safety strings included, are an AI agent's drafts that no native speaker has read; L5 and L6 are M1 requirements, and neither is met. `[confirm before submitting]` The danger-sign check reads words and can miss a sign. Bias is not measured. `[confirm before submitting]` At Google's global location, Google gives no guarantee of where a patient's words are processed. No temperature is sent, so the same words can map to different ids on another call. `[confirm before submitting]` No record shows the app or the eval tool calling Gemini (only three one-line test calls), a sign-in, an Android build or a run on a phone. `[confirm before submitting]`

**Behind it.**

The field text is cut to the form's 1000 characters. Everything the earlier, longer text for this field said is in the four parts below: what the design does, privacy, bias, and the known limits.

#### What the design does

- **The model cannot put words on the screen.** It returns ids from a fixed list. A wrong id gives a wrong answer on the check screen, which the patient can fix (C7). It cannot give invented advice.
- **The model does not decide anything about safety.** Red flags, the next question, the urgency and the place to go are plain code over content in the repo ("How you use Google AI").
- **Emergencies do not wait for the model or the network.** Typed text is matched for red flags before any call. The emergency card and the 1990 button are built from content inside the app (E1 to E3).
- **No illness is named as a conclusion.** The bundler scans card text against `content/banned-terms.yaml`, and the scenario tests scan every card again (D3). No medicine, dose, or diet or fluid advice is given either: the same list holds those terms. A list catches only the terms on it. The possible-causes line is the one place a cause's name appears (D9), and it is on since 8 Dec 2026 (#158): two or three different names, never one, behind a tap, with the line "This is not a diagnosis.", and never on the emergency card, a card in the emergency band or the "not covered" card. The names are let through the illness-name scan and held to the rest of the list. The build fails if a table with the line on could not give two names, and the engine, the card builder and the screen each keep a single name off the card.
- **The app says what it is.** The home screen says "Suwa Maga is an AI assistant. It does not diagnose and it is not a doctor." For fever and for cough, where the possible-causes line is on, the check screen says "I cannot tell you what illness you have. I will tell you how soon to be seen and where to go, and sometimes what a doctor may check for." Until 8 Dec 2026 it said "I will not name an illness.", which is still the wording for a table with the line off. A card that offers the line ends "Suwa Maga is an AI assistant, not a doctor. The possible causes are not a diagnosis." The outcome card says a doctor has not checked the advice (`app/lib/l10n/app_en.arb`; `demo-script.md` still describes the earlier wording in shot 4). With Sinhala or Tamil chosen, each of these lines is an AI agent's draft that no native speaker has read ("What you built", Read this first). `[confirm before submitting]`
- **Where a source leaves room, the content takes the more urgent option.** Each such choice is marked in the file (`content/pathways/fever.yaml`, header).
- **Sources are shown.** Each tip shows its source and its published date (H2). Each directory row shows when it was last updated and that it is an example (F2, F3).

#### Privacy

**What may reach the model, and what never does (X1, X2).** This describes the code and its unit tests. No record shows the app sending a request, and no real request has been captured. `[confirm before submitting]`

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

**Where the text is processed.** The code calls the model at Google's `global` location (`vertexLocation` in `app/lib/gemini/gemini_model.dart`, since PR #140, merged on 8 Dec 2026). With `global`, Google gives no guarantee of where a patient's words are processed: a typed answer, and a voice clip once voice is on, may be processed in any Google Cloud location (`gemini_model.dart`; `docs/architecture.md`, The Gemini call and Privacy). Nothing in the submission may say or imply that a patient's words stay in one country or region. A comment of 8 Dec 2026 on #136 records that a person chose `global`, over the `eu` that the orchestrator session had recommended. The quotation was relayed: the session that put the question passed the answer on, and the repo holds no other record of it. By the same two files, `us` or `eu` would keep processing inside that jurisdiction; neither was chosen. Until PR #140 the code named the regional location `asia-south1`. No call from the app was ever made there, and by the same files Google's pages do not list the model for pay-as-you-go use there. One test call there, recorded on #4, got an answer, and both files say that this does not show where the text was processed. What reaches the model does not change with the location (the table above). This draft did not read Google's pages on locations or data residency: what it says of them rests on those two files, #136 and PR #140. PR #140 says its author read no page about storage, retention or training, and its "Merge decision" comment lists those terms at `global` among the things nobody has verified. This draft makes no claim about them. `[confirm before submitting]`

**The profile is stored on the phone (P4, X3).** The name, year of birth, sex and pregnancy answer are kept in the app's own storage on the phone (`shared_preferences`, `app/lib/storage/stores.dart`). No code sends the name, the year of birth or the pregnancy answer anywhere. The sex, and the age band worked out from the year of birth, go to Gemini with each typed answer, and with each spoken one once voice is on (the table above; `_context` in `app/lib/gemini/request_builder.dart`, filled from the profile in `app/lib/flow/patient.dart`). The app's own line promises only this much: "Your name and year of birth stay on this phone." (`profile_stays_on_phone` in `app/lib/l10n/app_en.arb`).

The phone's own backup is the other way the stored profile can leave the phone:

- **Android.** Android's automatic backup copies an app's data to the user's Google Drive unless the app turns it off. Since PR #118 the app turns it off: `android:allowBackup="false"`, with rules that keep every storage area out of cloud backup and out of a transfer to a new phone (`app/android/app/src/main/AndroidManifest.xml`, `app/android/app/src/main/res/xml/data_extraction_rules.xml`; test "the manifest has the microphone, the tel query and backup off" in `app/test/platform/platform_settings_test.dart`). No Android build has been made with these settings, so the Android build tools have not checked them (PR #118, "Not done, and not verified"). `[confirm before submitting]`
- **iPhone.** iOS has no per-app switch to keep this kind of storage (`NSUserDefaults`) out of a device backup. So the profile is part of the user's own iCloud or computer backup of the phone (comment of 5 Dec on #4, from T12). Nothing on `main` changes this; #122 (proposed) tracks it.

**Sign-in.** Once sign-in works, Google's servers hold a sign-in record in the team's Firebase project: the phone number, or the Google account's email, name and photo address. The app's own code reads only the user id and never the email (A2; `app/lib/auth/firebase_auth_service.dart`). M1 has no way to delete that record (A8 is M2). #4 records phone sign-in turned on in the cloud project on 8 Dec 2026, with test numbers, and says no sign-in has run on any device, so no such record exists yet. On the phone, the sign-in SDKs keep the signed-in account, email included, in their own storage until sign-out (`docs/architecture.md`, Privacy). `[confirm before submitting]`

**What is kept during an assessment.** The answers, and what the patient typed, are held in memory until the card shows or the patient goes back to the first screen. Nothing is saved or logged (`app/lib/flow/assessment_flow.dart`, class comment).

**Voice, once it is on.** A recording could hold a spoken name. The app's buffer is overwritten with zeros when the call ends (`app/lib/gemini/gemini_answer_extractor.dart`). Copies inside the SDK or the HTTP client are left to the runtime to free, and the test for this does not catch a copy the app itself might keep (#116). `[confirm before submitting]`

**What the patient is told about where an answer goes.** On iPhone, the system's microphone prompt says: "Suwa Maga records your spoken answer and sends it to Google's Gemini service to understand it. The app does not keep the recording." (`app/ios/Runner/en.lproj/InfoPlist.strings`; its Sinhala and Tamil are agent drafts, #50). iOS shows it in the phone's language, not the language chosen in the app, and Android shows its own microphone dialog with no sentence from the app (PR #118). No line inside the app tells the patient that a typed or spoken answer goes to Google's Gemini service (#122, proposed). `[confirm before submitting]`

#### Bias

Nothing here measures it. There is no figure for how well Gemini reads Sinhala, Tamil, romanised or code-mixed answers against English ones, so nobody can say the app serves each language equally. The one place a language model acts is reading an answer, and a model can read one language or one way of writing better than another. The extraction scenarios of PR #133 are built to show that: eighteen sentences say the same thing in English, Sinhala script, Tamil script, romanised Sinhala and romanised Tamil, with the same expected answers. None has been sent ("How you use Google AI", Not measured). The red-flag patterns do not behave the same in each language either. Known limits, below, gives cases where a baby's age typed in Sinhala fires differently from the same age typed in English or Tamil, and #50 lists wordings known to be missing, for a native speaker to judge. `[confirm before submitting]`

#### Known limits

- **The clinical content is not clinically reviewed.** An AI agent drafted it from cited public sources, and no clinician has read it. It must not be used by real patients ("What you built", Read this first, point 1).
- **The possible-causes line names diseases, and no clinician has checked the names.** Since 8 Dec 2026 (#158) an outcome card outside the emergency band can list, behind a tap, two or three possible causes, such as "Dengue" and "Leptospirosis (rat fever)". An AI agent chose each name from the sources the table cites, and wrote the Sinhala and Tamil; no clinician and no native speaker has read them. A patient may read a listed name as what they have, whatever the line beside it says. What is done about it: never one name alone; the tap; "This is not a diagnosis. Only a doctor can tell what is causing this." with the names; no name on the emergency card, a card in the emergency band or the "not covered" card; and nothing else on the card depends on the list, so the urgency, the place to go, the test and the warning signs are the same with the line off. After the table's own names, the fever table adds one common cause it has no question for, "A viral fever, such as flu", so that a fever card where the table leaves dengue alone can still show the line, with two names and never that one alone. That added cause is a name only: the table asks nothing about it, and no answer was weighed against it. The cough table adds none, so a cough card with one disease left shows no line. T69 first added "An allergy" there; the review of PR #172 found it could stand as the only name beside a serious one, such as bleeding in the airways, and it was taken out. Whether a name from outside the table may ever stand beside one serious name on the cough card is open, for Janaka. This second part is an agent session's design, recorded on #158 for a person to reverse. A clinician signs the line off before any real patient use (T7). `[confirm before submitting]`
- **The red-flag matcher reads words, not meaning.** "No chest pain" matches "chest pain" and gives the emergency card (`content/redflags.yaml`, header). This errs towards the emergency unit.
- **It can also miss.** A sign typed in words that no pattern covers is not caught by the typed-text check. It is then caught only if the screening questions are answered that way, or the model maps the words to an answer. Wordings known to be missing, and patterns known to fire on an ordinary sentence, are listed for a native speaker (#50).
- **A baby's age, typed: what the fix cost, and what it still gets wrong.** One red flag is a baby under 2 months old (`rf_young_baby` in `content/redflags.yaml`). Before PR #125, 102 of its patterns carried no number (`weeks old`, and the like in each language), so "my baby is 12 weeks old" gave the emergency card. Now each of those wordings carries its number, 1 to 8 weeks and 1 to 59 days, as a digit and as a word. The matcher has no way to say "a number up to 8", so every number is its own pattern.
  - **The cost.** The rule has 9,674 patterns, where it had 1,008; all 15 rules together have 11,673. `content/redflags.yaml` is 12,983 lines. The content bundle inside the app was 943,818 bytes after that change, where it was 423,712 (941,606 since T69 gave the causes of one disease one short name). Two things got slower. Every figure for them is from a laptop or a desktop computer, and none is from a phone. The first is the app's start, which every patient pays every time, not only an under-5: the app builds the matcher before its first screen (`app/lib/main.dart`). The author of PR #125 measured about 110 ms warm and 216 ms cold at the merged version, against 18 and 58 before the PR. Its reviewer measured 210 to 218 ms at the PR's first version against 42 to 53 before, and resident memory after the first answer of 56 MB against 28 MB. The reviewer of PR #129, the PR that brought this draft up to `fac76a6`, measured 217 ms against 59 with the bundles from before and after (its review comment there). The second is the first typed answer of an under-5, when the matcher compiles the rule's patterns: 126 ms at the first version against 12 before (the reviewer of PR #125), 105 ms at the merged version against 29 (its author), and 101 to 104 ms against 28 for an answer in Latin letters (the reviewer of PR #129). By that last measurement alone, the first answer in Sinhala or Tamil script pays once more on top: 128 ms against 33. Each later answer takes 2.2 to 3.2 ms against 0.6 to 0.8 (the author of PR #125), or 1.3 to 2.4 ms against 0.6 to 0.7 (the reviewer of PR #129). **Nobody has measured a phone.** The review of PR #125 expects a low-end phone to be several times slower, at start-up and on that first answer. A comment on #20 adds both timings to the device pass, and the result goes on #127 (proposed). #127 asks for a number range in the pattern syntax, so that one pattern can say "1 to 8 weeks"; it is not for this submission. `[confirm before submitting]`
  - **Still fires for an older baby.** All of these fired before the PR too. In Sinhala and romanised Sinhala, where the number comes after the word for weeks or days, a bare digit fires for 20 to 89 weeks and for 100 to 599 days (and for any longer number that starts with the same digit), because "3" also begins "30"; 9 to 19 weeks and 60 to 99 days fire nothing. In English, Tamil and romanised Tamil a number in words is read by its last word, so "twenty two weeks old" fires. This is over-triage: an older baby is sent to the emergency unit.
  - **Still misses a baby under 2 months.** After the review, the author of PR #125 ran the reviewer's 741 sentences again. By its count, 192 of them are a baby under 2 months that fired before the PR and stopped at its first version; in the merged version 169 fire again and 23 do not. Nobody reviewed that count: it was made on a fix commit, which is not reviewed again, and the reviewer's lists are not in the repo. Two smaller checks were made on the merged files, each with the app's matcher. The agent session that merged the PR ran 99 sentences of its own: 98 did what it expected, and one fired an earlier emergency rule instead (the "Merge decision" comment on PR #125). The reviewer of PR #129 ran 31 sentences on the bundles from before and after, among them "2 n half weeks old", "under 60 days old" and the Sinhala "8-9" days, and found each as this section says. Examples of the 23, as the author lists them: "2 n half weeks old"; an age given as a limit ("under 60 days old"); a Sinhala range such as "8-9" days, which reads as 89; Tamil spellings that are not listed. The PR's own table adds kinds that were not in the reviewer's list: in Sinhala and romanised Sinhala, 1 week or 6 to 9 days typed as a digit with no ending, or with one that is not listed. One Tamil wording, "the baby is N weeks" (`குழந்தைக்கு N வாரம் ஆகிறது`), is left out, because it also fired on the length of an illness; it did not fire before the PR either. The PR's description and its two lists on #50 hold the rest. `[confirm before submitting]`
  - **Where a miss matters most.** In the fever and cough pathways every under-5 is asked the child's age by button, so an age no pattern catches still reaches the emergency band. After "Something else", a complaint in neither pathway gets the not-covered card (see a doctor today) with no age asked, and so does anything typed there with no network. For those sentences the patterns are the only catch.
  - **Who chose.** Two of these were a choice between two errors: letting a bare Sinhala digit fire again, and leaving the Tamil wording out. The agent session that was orchestrating the build made both, as its recommended option, and recorded them on PR #125 so that a person can reverse them. No record shows that a person was asked first. No clinician and no native speaker has read the patterns. `[confirm before submitting]`
- **The Sinhala and Tamil a patient reads were written by an AI, the safety strings included.** That covers the emergency card, the urgency lines, the "this is not a diagnosis" lines and the prototype notice, as well as the questions and answers. A wrong word there could mislead a patient, and no person who speaks either language has read it. L5 and L6 are not met ("What you built", Read this first; #50, #21). `[confirm before submitting]`
- **A baby under 2 months with a fever: the card comes late, and its likely test is a project choice.** Since PR #119, an under-5 answered by buttons is asked the child's age (`fever_child_age` in `content/pathways/fever.yaml`). "Under 2 months" or "I am not sure" ends, on every path, on an outcome card in the emergency band that sends the patient to the emergency unit (`content/scenarios/fever/young_baby.yaml`). That card comes 2 to 5 questions after the answer, because the engine goes on asking until the travel answer settles which test the card names. Nothing asked in between changes the urgency, the place to go or the warning signs (#123, proposed). The likely test on that card, a full blood count, is a choice the file declares: the sources it cites for the band name no blood test for this baby (the comment above `fever_young_baby`). A baby's age typed in a wording the red-flag list has still gives the emergency card at once.
- **A spoken red flag is caught later than a typed one, and not at all if the call fails;** the patient is then asked to tap or type (`docs/architecture.md`, Privacy). Voice is off today.
- **The model could fill an answer the patient never saw asked.** The safeguard is the check screen, which plays back every answer, including those the model filled (C7).
- **The same typed words can be read differently on another call.** No temperature is sent to the model: by `gemini_model.dart`, Google's page for it says it ignores a custom one. So extraction cannot be pinned to repeat. The same words can map to different ids from one call to the next, and one run of the eval is a sample (`docs/architecture.md`, The Gemini call). What still holds: the schema and the app's check against the bank close the output to known ids (C5), the check screen plays every answer back (C7), and the same answers give the same questions and the same card (T4). Whether a typed answer falls under T4's "the same inputs" is a person's call, which the "Merge decision" comment on PR #140 leaves open (checklist step 13). `[confirm before submitting]`
- **The age band comes from the year of birth alone,** so at the edges the app takes the band that escalates earlier (`app/lib/flow/patient.dart`).
- **Pregnancy does not change the red flags** in M1 (R6 is M2).
- **Nothing here has been tried on a phone or with patients.** No record shows a Gemini call from the app or from the eval tool, a sign-in, an Android build or a run on a phone. What calls have shown is three one-line test calls made straight to Vertex AI on 8 Dec 2026, with no patient text (#4; "Google AI products used"). `[confirm before submitting]`

### What's next

*Text, optional, up to 1000 characters. The form's help asks what would be built next, and how this could reach more people.*

**For the field:**

(1) Call Gemini from the app: finish the Firebase setup, and capture one real request to check nothing identifying is in it.

(2) Measure how well Gemini reads answers in each language and script, with the 186 sentences written for it. One run is a sample, so run it more than once. Test spoken Sinhala, and decide whether voice ships in Sinhala.

(3) Run the app on real Android phones and an iPhone: offline, Sinhala and Tamil on screen, sign-in, the 1990 dial.

(4) Have people translate and check the Sinhala and Tamil, safety strings first, and have a native-speaker clinician review them, with the reading level. That is what L5 and L6 ask.

(5) Have a clinician review and sign off the clinical content. Nothing goes to a real patient before that.

(6) Replace the example hospital listings with real, checked details for one district.

(7) Then build what is designed: a family member's profile, use with no account, clinic alerts, more kinds of problem, deleting an account. `[confirm before submitting]`

**Behind it.**

The order is this draft's suggestion. The team sets its own. `[confirm before submitting]`

What the limit cut from the steps, kept here. Step 1 means: finish what is left of the Firebase setup in #4, which its last comment lists, each item for a person; build the app with the two config files on the machine; make the first call from the app with the model and location that PR #140 put on `main`; and capture one real request from the app. Step 2 compares English, Sinhala, Tamil, romanised and code-mixed answers; no temperature is sent, so one run is a sample and two runs can differ. In step 7, a profile for a family member is so that a son, a daughter or a midwife can use the app for someone else.

Issue and PR states are as GitHub gave them at 09:17 UTC on 8 Dec 2026, with `main` at `a86c4f0`, apart from the few the fifth pass read again (the second paragraph below). They were moving as this was written, so check each again. `[confirm before submitting]`

Closed since this draft was first written, each by a merged PR: #112 (PR #118, the platform settings that need no Firebase project), #114 (PR #119, a baby under 2 months with a fever, by buttons), #115 (PR #125, T55: the young-baby patterns) and #124 (PR #126, T57: the app's Sinhala and Tamil strings as agent drafts). Closed since the pass at `fac76a6`: #128 (PR #129, T58: that pass), #131 (PR #132, T59: lines that still said the app strings were human-translated), #135 (PR #138, T60: an extraction scenario's `expect` needs no source) and #117 (PR #133, T56: the extraction scenarios). #120, a comment in the red-flag file that PR #125 corrected, is closed too. Closed during this pass: #136 (PR #140, T62: the Gemini model, its location and its settings), merged at 09:07 UTC on 8 Dec 2026. One pull request was open then: #139, the one for the fourth pass (for #134, T61), which changes documents only.

What the fifth pass read again, at 11:37 UTC on 8 Dec 2026 with `main` at `8663a17`, and only this: PR #139 is merged, and #134 is closed. PR #146 (T63) is merged and closed #137. PR #145 (T03, the repo side) is merged and closed #143, the ignore rules for what `flutterfire configure` writes. #4 is still open, for what a person does, and is no longer labelled `claimed`; its last comment is still the one of 10:33 UTC. #141 is a task (T66), and the fifth pass's own pull request, #153, closes it; that is the only pull request open. PR #149 (T64) is merged and closed #130. PR #151 (T65) was merged at 11:22 UTC and closed #142; it changed files under `app/lib/auth/` and their tests. #150 is now a task (T67), claimed, with no pull request yet: it covers a plist whose client id has no matching URL scheme, and the lines outside this file that PR #151 made untrue. #144, #147, #148 and #152 are open and labelled `proposed`: #147 keeps two header lines of `content/scenarios/extraction/english.yaml` and the two limits of the new test, and #152 lists the lines the fifth pass left out of date, in this file and outside it. Where this file still calls #130 proposed, check it against `main` as it is then. `[confirm before submitting]`

| Not done | Tracked in | What it blocks |
| --- | --- | --- |
| What is left of the Firebase setup. On the cloud side the comments on #4 record, on 8 Dec 2026: a project with billing on, Firebase added, the two apps registered, phone sign-in on, and App Check debug tokens. The repo side is merged (PR #145): the config files are supplied on each machine and never committed, `bootstrap.dart` starts Firebase and App Check, and `docs/architecture.md`, One-time setup, says how a teammate gets the config and passes the token. Left, by the last comment on #4, each item for a person: turn on Google sign-in, then replace the config files on each machine; add the Android fingerprints and run the first Android build, of which there is no record; see the app start with Firebase on a phone, sign in, and send one typed answer to Gemini; turn on App Check enforcement and restrict the API keys; connect the Cloud Build trigger; and iPhone backups, which can still include the profile (#122, two rows down). `[confirm before submitting]` | #4 (T03), open, and no longer labelled `claimed`: each step needs a person. #142 (T65), closed by PR #151: on an iPhone build whose plist has no client id, tapping Google is now meant to show a message and leave the app running, where before it was expected to end the app. Unit tests show that; it has not been tried on a phone. #150 (T67), open: a plist that has a client id without its URL scheme is still expected to end the app | Sign-in, every Gemini call from the app, voice, CI |
| The first call from the app with the model PR #140 put on `main`, `gemini-3.5-flash-lite` at `global`. Nothing shows yet that it takes the app's request and schema, that it answers through Firebase AI Logic, or how fast it answers at the lowest thinking level | #4 (T03). The "Merge decision" comment on PR #140 lists these among the things nobody has verified. #136 (T62) is closed. `[confirm before submitting]` | Every Gemini call, the eval run, the spoken Sinhala test |
| iPhone backups include the on-phone profile; no line in the app says a typed or spoken answer goes to Gemini | #122 (proposed) | P4 and X3 on iPhone |
| The emergency-band card for a baby under 2 months with a fever comes 2 to 5 questions after the age answer | #123 (proposed) | |
| The first run of the eval against Gemini. Its 186 scenarios are merged (PR #133); none has been sent | #4 (the comment there from T56). No temperature is sent, so one run is a sample | Any figure for how well Gemini reads an answer |
| The test that keeps the extraction sentences clear of the red-flag patterns (PR #146) can still pass on a smaller set of sentences: a file deleted or moved out of the folder, scenarios taken out of a list that keeps at least one, or a typed scenario made spoken show only in the diff and in the count the test prints. PR #157 (T68) did the rest of what this row used to list: a file in the folder that is not read, or has no scenario, now fails the test by name; the printed line names the bundle's content version; and the two header lines of `content/scenarios/extraction/english.yaml` are corrected (#156) | #147, closed by PR #157; what is left has no issue | |
| Spoken Sinhala test, and the decision it feeds (L8) | #12 (T11) | Whether voice ships in Sinhala |
| Running the app on a real Android phone and a real iPhone: offline, Sinhala and Tamil on screen, sign-in, 1990 | #20 (T19) | The demo video |
| A person's translation and check of the app's Sinhala and Tamil strings, which are agent drafts since PR #126; a native speaker's check of the content's Sinhala and Tamil | #50 (proposed). Its comments list the safety strings to read first, and the wordings in the red-flag patterns to judge. Its first comment lists the content files, and leaves to a person whether #50 or a new issue tracks them | L5, which is not met. L1: the strings exist, as drafts; whether that meets it is a person's call (checklist step 13) |
| A native-speaker clinician's review of the translations; the reading-level check | #21 (T20), open and labelled `blocked` | L6, which is not met; H4 |
| The drafted app strings seen on a phone. (The layout tests in Sinhala and Tamil at phone width for the profile screen, the recording row and sign-in are done: PR #149, which closed #130) | #20 (T19) for the phone: a comment there adds these screens to the device pass | Showing the Sinhala or Tamil interface in the video |
| A clinician's sign-off of the clinical content | M2 (T7); no issue | Any real patient use. The possible-causes line is on without it since 8 Dec 2026 (#158), and its names are part of what the clinician signs off |
| Real directory details | No issue | F4: one district covered properly |
| A baby's age, typed: the wordings that still fire for an older baby, and the ones that still miss a young one ("Risks and safeguards", Known limits) | #50, for a native speaker and a clinician to judge (the two lists there from PR #125) | |
| A number range in the red-flag pattern syntax, to replace the 9,674 listed patterns and to bound a bare Sinhala digit; the cost of those patterns measured on a phone | #127 (proposed) for the range. The measurement has no issue of its own: a comment on #20 adds it to the device pass, and the result goes on #127 | |
| A stricter test that no copy of a recording is kept | #116 (proposed) | |
| A Gemini script that drafts a table from guideline text | #25 (proposed, optional) | |
| Trying the README's run steps on a machine that has the Android SDK. The README has the steps since #141 (T66); no record shows its Android build run | #4 (T03): the first Android build | The "Code repository" field, which asks for a README that says how to run the project |
| The video, the proof for any bonus that is claimed, making the repo public, the form. Before the repo is public: a scan of every commit of every branch for a key, the API key restriction and App Check enforcement on, and a decision on the cloud project ids that the comments on #4 name | #22 (T21), open and labelled `blocked`; its comment of 8 Dec 2026 | The submission |

Designed and not built, by decision: the proxy and anonymous paths, clinic alerts, more than two kinds of problem, and deleting an account (`docs/requirements-and-ux.md`, M2 rows; `docs/m2-clinic-alerts.md`).

## Bonus points

*Not scored. The page says this section is optional, and that each bonus the team can prove earns points on top of the judging score: +5 each, once judges have checked the proof.*

Both answers are claims about what people did. This draft fills in neither.

### Did your team claim the Gemini credits from Google?

*Yes or no. By the page's script, a yes needs a file as proof: a screenshot or PDF that shows the credits on the account (PNG, JPG or PDF, up to 5 MB). There is room for an optional note, for example on which account or project the credits are.*

**For the field:** `[confirm before submitting]` Yes or no: a person answers. If yes, attach the proof.

**Behind it.**

- **What the page says.** Eligible teams could claim 12-hour Gemini credits, once a day from 1 to 7 Dec, from a link on the team's dashboard (teams of 2 or more). Teams that claimed them earn the bonus. In the submission the team answers yes and attaches proof. The page as drawn does not say what the proof is. Its script does: a screenshot or PDF that shows the credits on the account. Confirm that in the portal (checklist step 1).
- **The window is over.** If nobody on the team claimed the credits between 1 and 7 Dec, the answer is no. Nothing can be done about it now.
- **What the repo shows.** No record of a claim made from 1 to 7 Dec. A comment of 8 Dec 2026 on #4 mentions an earlier cloud project that had a 12-hour event credit, and says that project is not used. That is not proof of a claim made in the window: it does not say who claimed what, or when. The three test calls recorded on #4 were made on 8 Dec, after the window, on another project. A claim is made on the dashboard, not in the repo, so the answer stays a person's. `[confirm before submitting]`

### Did your team use Google Antigravity to build it?

*Yes or no. By the page's script, a yes needs a file as proof: a screenshot of the project open in Antigravity (PNG, JPG or PDF, up to 5 MB). There is room for an optional note on how it was used.*

**For the field:** `[confirm before submitting]` Yes or no: a person answers. If yes, attach a screenshot of the project in Antigravity.

**Behind it.**

- **What the page says.** Teams that use Google Antigravity to build their project earn the bonus. In the submission the team answers yes and attaches a screenshot of the project in Antigravity as proof.
- **What the repo shows.** The repo is set up so that Antigravity can work in it (`AGENTS.md`, `.agents/skills/`, PR #23). No PR and no log records any work done in Antigravity: every "AI tools used" section names Claude Code (`ai-tools.md`).
- **So.** Answer yes only if someone on the team did build part of the project in Antigravity. If so, log that work in `docs/ai-tools/<github-username>.md` first, so the tool list and the answer agree, and keep the screenshot. If not, the answer is no (checklist step 10).

## How you built it

*Not scored. The page says it is required all the same.*

### AI tools used to build it

*Text, required, 1 to 1000 characters. The form's help asks which AI tools helped build this, and how.*

**For the field:**

The project's records name one AI tool: Claude Code (Anthropic), with the Claude Opus 5.5 model. It wrote the app's code and tests, the content checker and the eval tool. It drafted the clinical content from cited public sources, with its Sinhala and Tamil, and the Sinhala and Tamil of the app's own screens. It wrote the test scenarios, and edited the project documents. In a separate session that had not written the change, it reviewed every merged pull request except the first.

The records show a person taking decisions that the project's rules keep for a person. They also show some decisions taken by an agent session in a person's place, recorded so that a person can reverse them. No clinician and no native-speaker translator has worked on the project yet.

The records have gaps. The first commit and the first pull request name no tool. 22 of the 55 pull-request sections say "Opus" with no version; their review comments name Opus 5.5. `[confirm before submitting]`

**Behind it.** The full list is `ai-tools.md`: every merged pull request, what its own "AI tools used" section says, and the questions only a person can answer (checklist step 9). Three things the field text rests on. The model: 33 of the 55 sections name Opus 5.5, and the other 22 say "Opus" with no version; a person confirms those 22 before the form names one model for all the work (`ai-tools.md`, The model). A person's decisions: for example the decision that the content ships as an unreviewed prototype (#76). An agent session's decisions in a person's place: `ai-tools.md` lists them, and checklist step 13 has a person confirm or reverse each.

`ai-tools.md` also says what is not a build tool. Gemini is the Google AI product inside the app. #4 records three one-line test calls to it on 8 Dec 2026, made to see whether the models answer; no record shows anyone using it to build anything. The cloud and Firebase console work that #4 records was done by an agent session whose tool the comments do not name, and `docs/ai-tools/` has no row for it: `ai-tools.md` lists that as a gap for a person to close. If Antigravity or any other tool was used, it goes on the list before the form says so. `[confirm before submitting]`

## Every `[confirm before submitting]` in this file

1. All the Sinhala and Tamil, in the app's own strings and in the content, is an AI agent's draft that no native speaker or clinician has read. L5 and L6 are M1 requirements that are not met. An agent session, not a person, decided that an agent would draft the app's strings, after a person was asked and had not answered (#50, #21, PR #126). Five values changed after the one review, three of which tell a patient when to act.
2. Nobody has recorded running the app on a phone or an emulator, and no PR records an Android build. The only builds recorded are for the iPhone simulator. PR #118 and PR #145 launched nothing. On 9 Dec 2026 agent sessions launched builds there, of `93a0f8e` and of `641caeb`, with the `AI_TREE` switch on (#4, #208). So Sinhala and Tamil on a real screen, offline use, dialling 1990 and the on-device acceptance tests are unchecked (#20, #4).
3. Since PR #145 the app is meant to start Firebase and App Check when a build has the machine's two Firebase config files, which are not in the repo and are never committed. No build with them has been started on a phone or an emulator. On 9 Dec 2026 builds with them were started on the iPhone simulator. Firebase started and the sign-in screen showed (#4, 09:44 UTC). With a plist that has the client id, "Continue with Google" opens iOS's sheet for accounts.google.com (#4, 10:45 UTC). No completed sign-in is recorded. The build with the `AI_TREE` switch on had no App Check debug token at first, so every Gemini call failed before it was sent (#208). An agent session then sent the team's registered iOS token to App Check directly and got an App Check token for it; no record says whether the rebuilt app has exchanged one, and it has made no Gemini call. A build made from the repo alone skips sign-in. App Check uses its debug provider only, and enforcement is off. On the cloud side the comments on #4 record a start on 8 Dec 2026, as an agent session's account: a project with billing, Firebase, the two apps, phone sign-in and App Check debug tokens. Left there, by its comment of 8 Dec 2026, each item for a person: Google sign-in (turned on on 9 Dec 2026), the Android fingerprints and the first Android build, seeing the app start with Firebase on a phone and sign in and send one typed answer to Gemini, enforcement and the key restriction, the Cloud Build trigger, and iPhone backups (#122). Google sign-in has been turned on, and no completed sign-in is recorded. Since PR #151, tapping the Google button on an iPhone build whose plist has no client id shows a message and leaves the app running, where before it was expected to end the app (#142): unit tests show that, it was seen on the iPhone simulator on 9 Dec 2026 (#4), and it has not been tried on a phone. A plist that has a client id without its URL scheme is still expected to end the app (#150). A diagram that goes into the form must not show those services as running.
4. There is no record of Gemini being called from the app or from the eval tool; no typed answer has been read by it; no real request from the app has been captured (#4). #4 records three one-line test calls made straight to Vertex AI on 8 Dec 2026, with no patient text.
5. Whether to submit with the Gemini call built and never made from the app is a person's decision, and so is which boxes to tick under "Google AI products used". A video of a build made from the repo alone cannot show the call or a sign-in (checklist, "The decision that shapes the rest").
6. Since PR #140, merged on 8 Dec 2026, the code names `gemini-3.5-flash-lite` at Google's `global` location, and sends no temperature. No temperature means that extraction cannot be pinned to repeat: the same words can map to different ids on another call, and one eval run is a sample. The model and the location are a person's choices by an agent session's quotation, the location's a relayed one. This draft did not read Google's pages itself. Read `gemini_model.dart` again before submitting.
7. There is no figure for Gemini's reading of answers, and none for bias between languages. The 186 extraction scenarios are merged (PR #133) and none has been sent; the first run waits for #4, and one run is a sample. An AI agent wrote their sentences and expected answers, and no native speaker or clinician has read them (#135; the comment in `tools/eval` says so since PR #146). A test now keeps the sentences clear of the red-flag patterns, with two limits (#147).
8. Voice is off; no record shows spoken Sinhala tested; the stricter test for kept recordings is open (#12, #4, #116).
9. Android backup is turned off in the manifest, and no Android build has been made with it (PR #118, #4). An iPhone backup includes the profile, and no line in the app says where a typed or spoken answer goes (#122).
10. With the location chosen for the model, `global`, Google gives no guarantee of where a patient's words are processed (#136, PR #140). The sign-in record on Google's servers exists once sign-in works (#4).
11. The young-baby patterns from PR #125: their cost on a phone is not measured, they still fire for some older babies and miss some young ones, the count of the sentences they still miss is the PR author's and nobody reviewed it, and the two choices between errors were an agent session's, not a person's or a clinician's, with no record that a person was asked ("Risks and safeguards", Known limits; #20, #127, #50).
12. The test numbers are from one run on T69's branch (#158), which is `main` at `decd566` with T69's changes, and with no Firebase config present; run them again on `main` once T69 is merged, and again if `main` has moved since (checklist step 12).
13. No record shows the checks running in Cloud Build (#4).
14. The reading-level check is not done (#21).
15. The AI tool list has open questions for a person (see `ai-tools.md`): among them the 22 pull-request sections that name no model version, and the tool behind the cloud and Firebase console work that #4 records.
16. The repo is private. Its README has run steps since #141; no record shows its Android build run, and no build made with the Firebase config has been started. The video and the form are not done; the "Demo video" and "Live link" fields have no link (#22).
17. The track is the team's choice. "Impact in your track" has two versions, and one must be deleted. Neither has a measurement behind it.
18. The two bonus answers, and the proof for each, are a person's to give. The window for the Gemini credits closed on 7 Dec. A mention on #4 of an earlier project's event credit is not proof of a claim.
19. The challenge page was read on 8 Dec 2026 and can change. The form's kinds and limits are from the page's script, not from the form in the portal, which was not read. Confirm each there: the limits, where the video goes, what proof is accepted, and the file for the architecture diagram. The team's registration (2 to 4 people) is the team's to confirm.
20. The repo holds no record of the problem being measured or of the app being tried with patients, and the figures about computer literacy, internet use and people offline have no source in the repo. The line about who holds the phone in rural Sri Lanka is the requirements' assumption, with no source.
21. "What makes it different" compares the design with a chat-style assistant in general; no existing app was surveyed.
22. Every issue and PR state in "What's next", the order of the next steps there, and the offline line in "Architecture" (the first sign-in will need the network), are a snapshot of 8 Dec 2026 at `a86c4f0`, apart from the few states the fifth pass read again at `8663a17`, which "What's next" lists.
23. On `main` at `8663a17`, seven pull requests were each merged after an agent review that said "Needs a person: yes", on a standing instruction that only an agent's quotation records: PR #125, PR #126, PR #129, PR #132, PR #140, PR #145 and PR #151. The review of the fifth pass's own pull request (#153) gave the same verdict, so it is the eighth if it is merged the same way ("What you built", Read this first; checklist step 13).
24. Every field text is counted against the limit in the page's script. A corrected sentence changes the count: count again after any edit, and confirm the limits in the portal first.
25. The Firebase config files are not committed, by a person's decision that #4 records as relayed. Before the repo is public, a person decides whether the cloud project ids named in the comments on #4 stay there (checklist step 14; #22).
