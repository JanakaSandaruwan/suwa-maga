# Architecture — Suwa Maga M1

Draft, 5 Dec 2026. Covers the M1 build for the 10 December submission, for Android and iPhone from one Flutter codebase, on Google technology throughout: Flutter, Firebase and Gemini on Vertex AI. M2 is listed at the end only where M1 has to leave room for it. Requirement ids (A1, C5, R4 …) refer to [requirements-and-ux.md](requirements-and-ux.md).

Every section but one describes the app as it builds by default. Since 8 Dec 2026 there is a second path behind a build switch, `AI_TREE`, off by default: Gemini writes the questions and possible causes of a check, and can read a photo of a test report. It is described in one place, [Behind the `AI_TREE` switch](#behind-the-ai_tree-switch), and the other sections say where it changes them.

## The idea

With the switch off, Gemini does one job: it turns what the patient typed or said, in Sinhala, Tamil, English or a mix, into answers to known questions, picked from fixed ids, possibly several from one sentence. Everything that affects safety (red flags, the differential engine that chooses each next question, the outcome card, the emergency path) is plain Dart code in the app, reading reviewed content from this repo.

With the switch off, the model never writes a sentence the patient reads. Every word on screen comes from reviewed content, so "no output names a condition as a conclusion" holds by design rather than by prompt. The only place a condition's name can appear is the possible-causes line (D9): names from the content, two or three of them and never one, behind a tap, with a disclaimer. It is switched per presentation and is on in the M1 prototype (8 Dec 2026, [#158](https://github.com/JanakaSandaruwan/suwa-maga/issues/158)); its names are an agent's drafts that no clinician has checked.

M1 is a prototype. Its clinical content is drafted from cited public sources and checked against them by one agent review, but no clinician has reviewed it. `reviewed_by` says so (T2), and a clinician signs it off before any real patient use (T7, M2). Every screen that gives health advice says plainly that a doctor has not checked it (D10). Neither the emergency card nor an outcome card in the emergency band does, so nothing casts doubt on "go now". The possible-causes line (D9) is on in both M1 presentations since 8 Dec 2026 ([#158](https://github.com/JanakaSandaruwan/suwa-maga/issues/158)); its names are an agent's drafts that no clinician has checked.

## Components

```mermaid
flowchart LR
  subgraph Phone["Android or iPhone: one Flutter app"]
    UI["Screens<br/>sign-in · home · question · check<br/>outcome · emergency · tips · directory"]
    subgraph Engine["Assessment engine, plain Dart"]
      RF["Red-flag matcher"]
      DE["Differential engine"]
      CARD["Card builder"]
    end
    BUNDLE[("Content bundle<br/>red flags · differential tables · vocabulary<br/>tips · directory · strings · prompt")]
    LOCAL[("On-device store<br/>profile · sessions · language")]
    GC["Gemini client<br/>Firebase AI Logic SDK"]
  end

  subgraph Google["One Google Cloud project, also the Firebase project"]
    AUTH["Firebase Auth<br/>phone number · Google account"]
    CHECK["App Check<br/>Play Integrity · App Attest"]
    LOGIC["Firebase AI Logic"]
    GEMINI["Gemini Flash-Lite<br/>and, behind AI_TREE, Gemini Flash<br/>Vertex AI backend"]
  end

  REPO["This repo<br/>content/ YAML + CSV<br/>reviewed_by on every pathway"] -->|"tools/bundle validates and packs"| BUNDLE

  UI <--> Engine
  BUNDLE --> Engine
  BUNDLE --> UI
  UI --> LOCAL
  UI <-->|"sign in"| AUTH
  Engine -->|"typed or spoken answers only"| GC
  GC -->|"answer, language, age band, sex<br/>question ids and answer values<br/>reviewed question text, answer labels, synonyms"| LOGIC
  CHECK -.->|"only the real app may call"| LOGIC
  LOGIC --> GEMINI
  GEMINI -->|"JSON: question ids and answer values only"| GC
```

| Piece | Technology | Carries |
| --- | --- | --- |
| App | Flutter, one codebase for Android and iOS, Noto Sans Sinhala and Tamil bundled as fonts | Q5, Q7, Q8, L1–L3, the same script rendering on every phone |
| Sign-in | Firebase Auth: phone number with an SMS code, or a Google account (`firebase_auth`, `google_sign_in` packages) | A1, A2, A3 |
| Answer extraction | Gemini through Firebase AI Logic (`firebase_ai` package), Vertex AI backend, structured output with an enum schema | C3, C4, C5, C6 |
| Abuse protection | Firebase App Check: Play Integrity on Android, App Attest on iPhone, debug provider while developing | By design, keeps the Gemini route usable only from the app. Today the app has the debug provider only and enforcement is off, so it does not yet (Deployment) |
| Safety logic | Plain Dart in the app, no model involved: red-flag matcher, differential engine, card builder | R1–R5, T3, T4, C7, C10, C11, D1–D7, D9, E3 |
| Content | YAML and CSV in `content/`, packed into one JSON bundle shipped inside the app | V1, T1, T2, H1–H4, F1–F4, L5 |
| On-device data | Profile, sessions and language choice in local storage | P1–P4, X3, L3 |
| Emergency call | `tel:1990` link, no network needed | E1, E2 |

There is no backend of our own in M1. Firebase AI Logic calls Gemini straight from the app, and App Check is there to stop anyone else from using that route once its enforcement is on (it is off today: see Deployment), so there is nothing to deploy or keep running in a five-day build. There is no database either: nothing about a user is stored on a server apart from the sign-in record. A Firebase project is a Google Cloud project with Firebase turned on, so everything sits in one project with one billing account.

## Sign-in

One screen, two buttons: **Continue with phone number** and **Continue with Google**. Above them, one line says what the account is for (UX principle 7).

- **Phone number:** Firebase sends a one-time SMS code. On Android the code can fill in automatically.
- **Google account:** one tap with the account already on the phone. On iPhone it opens Google's account sheet.
- Both give the same kind of Firebase user, so the rest of the app doesn't care which was used.
- The profile still lives only on the phone (P4). On Google's servers, Firebase holds the sign-in record and nothing else. What that record and the sign-in SDKs on the phone keep is below.
- **Signing out (#217):** "Your profile" on home, then "Sign out" on that profile summary, shown while sign-in is on. The profile a check opens mid-assessment has no "Sign out", so a sign-out never leaves an interview behind it. It asks on the screen, not in a dialog over the 1990 button. Then `AuthService.signOut()` signs out of Firebase and the Google account picker, `ProfileStore.clear()` removes the profile from the phone, and the app opens the sign-in screen. If signing out fails, nothing is removed. The Firebase sign-in record stays on Google's servers: deleting it is A8, M2.

**Decided on 5 Dec 2026 (A1, A2):**
- A1: sign-in is Firebase Auth, by phone number (a number and a one-time code) or by Google account.
- A2: no NIC, address or email is collected, and the app never reads, stores, shows or sends the Google account's email.

**For a person to know:** A2's "never reads, stores, shows or sends" covers the app's own code and stores. It does not cover the sign-in SDKs inside the app or Google's servers, which hold more.
- **The app's own code and stores:** from Google the app takes only the ID token, which it hands to Firebase Auth; from the Firebase user it reads only the uid. No screen, log, store the app writes or Gemini request holds the Google account's email.
- **Firebase Auth's user record, on Google's servers:** for a Google sign-in, the account's email, name and photo URL, which Firebase copies from the Google ID token; for a phone sign-in, the number. It all stays in the team's Firebase project, visible in the console, and M1 cannot delete it (A8 is M2).
- **The SDKs on the phone:** the Firebase Auth SDK keeps the signed-in user, email included, in its own storage until sign-out; that is how a patient stays signed in after a relaunch. On iPhone, Google Sign-In also keeps the account in the keychain.
- **The Firebase ID token** the Gemini SDK attaches carries the uid and details from that user record, such as the email or phone number. The header allowlist drops it (X1).

The reviews of T12 ([#57](https://github.com/JanakaSandaruwan/suwa-maga/pull/57#issuecomment-7440420403)) and T27 ([#58](https://github.com/JanakaSandaruwan/suwa-maga/pull/58#issuecomment-7440426685)) found these.

## Android and iPhone

The screens, the assessment engine, the content bundle and the Gemini call are shared Dart code. Only the setup around the app differs.

| Concern | Android | iPhone |
| --- | --- | --- |
| Building | Any machine with the Android SDK | A Mac with Xcode. The plugins come in through Swift Package Manager, which Xcode has built in, so CocoaPods is not needed: the simulator builds for [#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4) ran on a Mac without it |
| Running on a real phone | USB debugging, no account needed | An Apple ID in Xcode; a free one works for a week at a time, a paid Apple Developer account removes the limit |
| Phone sign-in | Add the app's SHA-1 and SHA-256 fingerprints in Firebase; Play Integrity checks the device | Silent push through an APNs key uploaded to Firebase (needs the paid account); without it Firebase shows a reCAPTCHA page, which also works; URL scheme in `Info.plist` |
| Google sign-in | SHA-1 fingerprint in Firebase | Reversed client id as a URL scheme in `Info.plist` |
| App Check | Play Integrity. Today: the debug provider (Deployment) | App Attest (needs the paid account); debug provider until then |
| Microphone | `RECORD_AUDIO` permission | `NSMicrophoneUsageDescription` text in `Info.plist`, written in all three languages |
| Camera, for the report photo behind `AI_TREE` (only a build with the switch on opens it, from the report question; [#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163), PR #193; nobody has opened it from the app) | No permission: the `image_picker` plugin opens the phone's own camera app, and the manifest declares no camera permission | `NSCameraUsageDescription` text in `Info.plist`, written in all three languages. No photo-library text: the system picker asks for none ([#171](https://github.com/JanakaSandaruwan/suwa-maga/issues/171) for an App Store upload) |
| Calling 1990 | Opens the dialler | iOS asks the user to confirm the call first |
| Sharing for the demo | An APK file | TestFlight (needs the paid account), or install from Xcode onto the demo iPhone |

For the 10 December video, a free Apple ID is enough: install from Xcode onto one iPhone, use Firebase test phone numbers, use Google sign-in as normal, and keep App Check on the debug provider. The paid account only matters for TestFlight, push-based phone checks and App Attest.

The requirements are written for Android (Q1 names a mid-range Android phone, and the acceptance list says a real Android device). The iPhone build gets the same checks on a real iPhone, but the demo video can stay on Android.

## The differential engine

Each presentation has one differential table (T1, T2), drafted for M1 from cited public sources, with clinician sign-off in M2 (T7). It replaces a fixed decision tree. Instead of a path drawn in advance, it lists the possible causes behind a presentation, a bank of questions with fixed answers, and which answers support or rule out which causes. Plain Dart code picks each next question from the table, so the interview adapts to the patient and is still the same for the same answers (T3, T4). Gemini never picks a question, a branch or a cause.

An illustrative shape follows; the real content is drafted from cited sources:

```yaml
presentation: fever                # the file name, content/pathways/fever.yaml
reviewed_by: "Not clinically reviewed: M1 prototype, drafted from …"   # required; empty fails the build (T2)
show_possible_causes: true         # the possible-causes line (D9); true in both M1 presentations since 8 Dec 2026
label: { en: "…", si: "…", ta: "…" }   # the home-screen choice: its label and hint
hint: { en: "…", si: "…", ta: "…" }
question_cap: 8                    # C11; more than the ask_first questions

warning_signs:                     # defined once here, then named by id
  - id: bleeding_gums
    text: { en: "…", si: "…", ta: "…" }

tests:                             # defined once here, then named by id
  - id: full_blood_count
    text: { en: "…", si: "…", ta: "…" }

differentials:
  - id: cause_a
    label: { en: "…", si: "…", ta: "…" }   # the disease's name, shown only in the possible-causes line (D9);
                                   # causes of one disease share it, written the same in all three languages
    must_not_miss: true
    band: see_doctor_today
    service: opd                   # opd or etu: a service the card has a label for
    likely_test: full_blood_count
    warning_signs: [bleeding_gums]
    applies_to: { age_bands: [all], sex: [all] }
  - id: cause_c
    label: { en: "…", si: "…", ta: "…" }
    band: see_doctor_soon
    service: opd
    likely_test: full_blood_count
    warning_signs: [bleeding_gums]

other_common_causes:               # optional, two at most: names of common causes the table does not test for (D9),
  - { en: "…", si: "…", ta: "…" }  # each with a comment citing its source; shown after the causes' names, and nothing else

questions:                         # every question defined here has text, a label and answers
  - id: breathing_hard             # a shared screening question: defined once in redflags.yaml, listed here by id
    ask_first: true                # screening questions come before any other
  - id: fever_days
    text: { en: "…", si: "…", ta: "…" }
    label: { en: "…", si: "…", ta: "…" }   # short form for the check screen and the doctor summary
    answers: [under_2_days, 2_to_4_days, over_4_days]
  - id: vomiting
    text: { en: "…", si: "…", ta: "…" }
    label: { en: "…", si: "…", ta: "…" }
    answers: ["yes", "no"]         # answer values become the buttons; quoted, or YAML reads them as true and false
  - id: vomiting_count
    ask_if: { vomiting: "yes" }    # only asked once this answer is given; names a question in this bank
    text: { en: "…", si: "…", ta: "…" }
    label: { en: "…", si: "…", ta: "…" }
    answers: [once_or_twice, three_or_more]

evidence:
  - when: { fever_days: over_4_days }      # every pair listed must hold
    supports: [cause_a]
    rules_out: [cause_c]
```

Each `…` stands for reviewed text (in `reviewed_by`, the sources), and the bundler reads a lone `…` as missing (L1). With every `…` filled in, a label for each answer value in `content/vocabulary/`, and `breathing_hard` defined among the shared questions in `content/redflags.yaml` (see below), this file passes `tools/bundle`. A screening question only this presentation uses can instead be defined in full here, with its text, label and answers. The full input format of every content file is the library doc at the top of `tools/bundle/lib/bundle.dart`.

Answer labels, in three languages with romanised and code-mixed synonyms, sit in `content/vocabulary/`. `tools/bundle` turns the YAML into the shape in `app/lib/core/contracts/`: each answer becomes an object carrying its labels and synonyms, and warning-sign and test ids become their text. Bands are a fixed list in the contracts, most urgent first: `emergency`, `see_doctor_today`, `see_doctor_soon`, `self_care`.

**Shared questions and red flags.** Question ids are global: one id is one question across the bundle. Questions used by more than one presentation, including the red-flag screening questions, are defined once in `content/redflags.yaml`, drafted from cited sources through T05, with their text, a short label and answers. A presentation brings one into its bank by listing only its id, with `ask_first: true` when it should screen, and the bundler copies the definition in. Red-flag rules can name any question in the bundle; the bundler fails on one that doesn't exist. Points never raise a band, so a red-flag rule is the only way an answer leads to the emergency card.

**What the engine takes** (`EngineInput` in `app/lib/core/contracts/differential_engine.dart`):

- the presentation, and the person's age band and sex
- the answers so far, tapped or extracted: question id to answer value
- `questionsShown`: the question screens shown so far, re-asks included, which the cap counts (C11)
- `unsure`: the questions the patient answered "I am not sure", or that stayed uncertain after being asked again (C6). An unsure question is never asked again and gives no evidence: an answer held for it is ignored, and an evidence row that needs it can never hold.

Each call returns one step: the next question, the outcome, or the not-covered card.

**How the engine works.** Red flags run first on every turn, and again on any answer fixed on the check screen. A hit ends the interview (R1–R5, E3). Then, for the presentation:

1. **Start** with every cause whose `applies_to` matches the person's age band and sex, each on zero points.
2. **Apply every answer so far,** whether tapped, typed or spoken, apart from answers to unsure questions. Each evidence row whose `when` holds removes the causes it rules out and adds a point to the causes it supports. Points never change the band: only a rule-out removes a cause.
3. **Ask the screening questions first:** any question marked `ask_first` that is neither answered nor unsure, in file order. One whose `ask_if` doesn't hold yet, but still can, has its gate questions asked first, following each gate's own `ask_if` to any depth; once a gate is answered otherwise, or is unsure, it is dropped. These are the checks the table says to ask by button, so the offline path screens them too. They are asked even when the answers so far have ruled out every cause, and even once the question cap is reached, so the cap never cuts a screening check short.
4. **If evidence has ruled out every cause,** the interview ends on the not-covered card (C10). Its band, service and warning signs are content too.
5. **Stop** when any of these holds:
   - no question is open (defined below). When every remaining cause has the same band and service, a question is open only if it could change that, by leading to the not-covered card; so the engine stops on a shared band and service as soon as no question's answer is needed to rule out every remaining cause.
   - the emergency card is settled ([#89](https://github.com/JanakaSandaruwan/suwa-maga/issues/89)): some remaining cause is in the emergency band, every remaining emergency-band cause has the same service and the same likely test, and no rows that agree (as defined below for a shared band: one set of answers, gates on the way included, makes them all hold) rule them all out. Then no answer could change the card's band, service or test: emergency is the most urgent band, and whichever of those causes leads gives the same service and test (D4). Later answers could only narrow the warning signs (D6), of which stopping now leaves a superset, lengthen the doctor summary (D7), and change the possible-causes ids, which an emergency-band card never shows (D9); asking on would only delay "go now". So the engine stops, even with questions still open. Screening questions (step 3) still come first. It checks this before the cap, so a settled card is not marked capped, even at or past the cap. Only the emergency band: on a lower band the questions still narrow the warning signs (D6) and the possible causes (D9). While rows that agree could still rule out every remaining emergency-band cause, or those causes differ in service or likely test, nothing changes: every open question stays open and step 6 orders them. On the fever pathway, dengue with warning signs and malaria after travel are both at the emergency unit with different likely tests, so while both stand the engine asks on.
   - the question cap is reached (C11). The cap counts question screens shown, re-asks included. Answers Gemini fills for questions never shown don't count. The flow passes the count in, so the engine stays pure. At the cap, whatever the bands, the engine also checks whether answers still possible could leave no cause: whether rows that agree (as defined below for a shared band: one set of answers, gates on the way included, makes them all hold) rule out every remaining cause. It is the same search, without asking that one question's answer be needed. If they could, step 7 weighs the not-covered card.
6. **Otherwise ask an open question** (defined below; a gate on the way to a question that could rule out a cause is open however many gates deep that question sits):
   - if any open question is towards a remaining must-not-miss cause, choose among those; otherwise among all open questions. A question is towards one when one of its answers could rule out a remaining must-not-miss cause, or it is a gate on the way to a question that could, however many gates deep, followed as for open questions ([#70](https://github.com/JanakaSandaruwan/suwa-maga/issues/70)). With `e1` gated on `e0: yes`, and `f2`, which could rule out a must-not-miss cause, gated on `e1: yes`, `e0` comes before any question about a milder cause, so questions about milder causes can't use up the cap before the must-not-miss question is reached (C11). This only changes the order: the open questions are the same, and none is added or dropped
   - pick the one whose worst answer leaves the fewest causes: for each answer, count the causes left once the rows that would then hold are applied, and take the highest count
   - ties go to the order in the file
7. **Build the outcome** from the causes left:
   - the band is the most urgent among them, never a less urgent one, which is also how the cap routes to the cautious band (C11)
   - service and likely test come from the lead cause in that band: must-not-miss first, then most points, then file order (D4)
   - warning signs are those of every remaining cause, without repeats (D6)
   - the possible-cause ids (D9): the first cause of each name among those left, in the same order (must-not-miss first, then most points, then file order), three at most. Causes of one disease share a name, so a second cause of one disease never takes a place. There are none when the card could not show two names, counting the names of the causes left and then the presentation's other common causes
   - **at the cap, when answers still possible could leave no cause** (step 5: rows that agree under one set of gate answers, followed to any depth, rule out every remaining cause), the not-covered card (C10) could still have followed, so the outcome weighs it (decided 5 Dec 2026, [#52](https://github.com/JanakaSandaruwan/suwa-maga/issues/52)). The band is the more urgent of the remaining causes' band and the not-covered card's band. If the not-covered band is more urgent, service and likely test come from the not-covered content; on a tie the lead cause keeps them. Warning signs are the remaining causes' and then the not-covered card's, without repeats (D6). There are no possible-causes ids (D9). The step is still an outcome marked capped, never the not-covered card, which would claim no cause fits. When answers still possible can't leave no cause, the cap ends on the causes alone, as above.

**Open questions.** A question is open when it is neither answered nor unsure, its `ask_if` holds, and one of these is true:

- **One of its answers could rule out a remaining cause.** That means an evidence row names that answer and rules out a remaining cause, no answer already held contradicts the row's other pairs, and none of those pairs names an unsure question. A row that needs two answers is reached one question at a time.
- **It is a gate on the way to a question that could.** Follow-ups such as `vomiting_count` are reachable by buttons this way. Gates are followed to any depth ([#55](https://github.com/JanakaSandaruwan/suwa-maga/issues/55)): the gates on a question's way are the unanswered questions its `ask_if` names, the unanswered questions theirs name, and so on; a gate already answered, by tap or by extraction, isn't followed further. With `g2` gated on `g1: yes` and `f` on `g2: yes`, `g1` is open when `f` could rule out a remaining cause. A question that waits on two unanswered gates puts both on its way. The way is open only when every gate on it can be given the answer it is needed with, all at once: none answered otherwise, unsure, or needed with two answers.

**When every remaining cause has the same band and service,** an answer can change the card only by ruling out every remaining cause, because causes only ever drop out; the not-covered card follows (C10). So a question is open then only if it could lead there as well:

- **One of its answers is needed to rule out all of them.** The answer is in a row that rules out a remaining cause, other rows rule out the rest, and without that answer a remaining cause would stay. So a question that only repeats what another question's row already does is not asked. The rows must agree: one set of answers makes them all hold by button. That set is the answers held, the rows' pairs, and the answer each gate on the way to a question in them is needed with, to any depth; no question in it may get two answers or be unsure. So a row contradicted by an answer held, or needing a question whose gate, at any depth, is answered otherwise or unsure (the buttons could never ask it), never agrees; nor do two rows whose questions need one unanswered gate answered two ways (a gate clash, found in the review of [#61](https://github.com/JanakaSandaruwan/suwa-maga/pull/61)). The gate answers count as evidence too when checking whether an answer is needed.
- **Or it is a gate on the way to a question whose answer is needed,** to any depth, as above.

Example: only `viral` is left (`self_care` at the OPD), and the row `{long_fever: "yes"}` rules it out. A patient who types "fever for ten days" has `long_fever: yes` filled and gets the not-covered card, so by button the engine asks `long_fever` before it stops, and `yes` gives the same card. If instead `cause_a` and `cause_c` share a band and service and a question can rule out only `cause_a`, every answer still leaves `cause_c`: that question doesn't keep the interview going. The cap still bounds the interview. If it is reached before `long_fever` is asked, `long_fever: yes` could still have given the not-covered card, so the card, marked capped, takes the more urgent of `self_care` and the not-covered card's band, with both sets of warning signs (step 7).

A question whose answers can only add points is never chosen. Its evidence counts when Gemini fills it from what the patient typed. A question that must always be asked is marked `ask_first`. Every question is asked at most once, apart from a re-ask of an uncertain answer. A question still uncertain after its re-ask is unsure and never asked again, so the interview always ends.

```mermaid
flowchart TD
  ANS["Answer: tapped, typed or spoken,<br/>or a fix on the check screen"] --> RF{"Red flag?"}
  RF -->|"yes"| EM["Emergency card and 1990"]
  RF -->|"no"| AP["Apply evidence: drop ruled-out causes,<br/>add points to supported ones"]
  AP --> SCR{"Screening question<br/>not yet answered?"}
  SCR -->|"yes"| ASK1["Ask it"]
  SCR -->|"no"| LEFT{"Any cause left?"}
  LEFT -->|"no"| CHECK
  LEFT -->|"yes"| STOP{"No open question, emergency card settled,<br/>or cap reached?<br/>On one band and service, a question is open<br/>only if it could rule out every cause"}
  STOP -->|"no"| PICK["Ask an open question:<br/>one that can rule out a must-not-miss cause,<br/>or a gate on the way to one, if any,<br/>fewest causes after its worst answer,<br/>then file order"]
  STOP -->|"yes"| CHECK["Check what we understood"]
  CHECK -->|"patient fixes an answer"| ANS
  CHECK -->|"confirmed, no cause left"| NC["Not-covered card (C10)"]
  CHECK -->|"confirmed"| CARD["Card: most urgent remaining band,<br/>lead cause's service and test,<br/>warning signs of every remaining cause,<br/>possible causes if on and two names can show.<br/>At the cap, if no cause could still be left,<br/>it weighs the not-covered card too"]
  ASK1 -.-> ANS
  PICK -.-> ANS
```

The engine has no clock, no randomness and no model call. The same answers and screen count always give the same next step, so the same answers give the same questions in the same order and the same card (T4). A plain unit test can walk every scenario.

One risk stays: Gemini could mis-fill an answer to a question the patient never saw, and that answer could rule out a must-not-miss cause. The safeguard is the check screen, which plays back every answer, model-filled ones included, before any outcome (C7). A fix there goes back through the red flags and the engine.

## The Gemini call

The app calls Gemini through the Firebase AI Logic SDK, with the Vertex AI backend. With the `AI_TREE` switch off it does so only when the patient types or speaks an answer, and this section describes that one request, answer extraction. Behind the switch the same request builder makes two more, for a tree and for a report photo: see [Behind the `AI_TREE` switch](#behind-the-ai_tree-switch).

- One Dart class, the request builder (`app/lib/gemini/request_builder.dart`), assembles every request from the allowed fields only (see What the model sees). In the app, nothing outside `app/lib/gemini/` talks to Gemini.
- The prompt and the response schema's fixed parts live in `content/model/`, are versioned with the rules (V3), and ship inside the content bundle. The request builder adds one property per question from the presentation's bank.
- With the bank's ids, the request carries reviewed text from the content bundle: each question's text and each answer's label, in English and in the patient's language when that isn't English, and each answer's synonyms in `en`, `si`, `ta` and `romanised` (C4). Ids such as `fever_days` don't tell the model what a Sinhala, Tamil, romanised or code-mixed answer means, and the question text tells it what a bare "yes" answers. All of it is reviewed content, as T2 defines it for M1, and holds no patient data (approved 5 Dec 2026, [#40](https://github.com/JanakaSandaruwan/suwa-maga/issues/40)).
- The transport sends each request through a header allowlist (`app/lib/gemini/header_filter.dart`). While a user is signed in, the SDK attaches `Authorization: Firebase <ID token>`, and the token holds the uid and the phone number or email; the allowlist drops it, along with any header a later SDK version adds.
- The response schema has one optional property for each question in the presentation's bank, and each property is an enum of that question's answer values. Gemini cannot return a question or an answer that doesn't exist (C5).
- Gemini may answer several questions from one sentence. "Fever for three days, with a headache and vomiting" fills three answers, and the engine never asks those questions. The current question goes in the request as a hint, not a limit.
- The app checks every returned pair against the bank again before using it.
- The model and the location it is called at are set in `app/lib/gemini/gemini_model.dart`: `gemini-3.5-flash-lite` at Google's `global` location, both chosen by Janaka on 8 Dec 2026 ([#136](https://github.com/JanakaSandaruwan/suwa-maga/issues/136)), with thinking level `MINIMAL`. That is the model of answer extraction and of the report request. The tree request behind `AI_TREE` names a second model in the same file, `gemini-3.8-flash` at thinking level `LOW`, at the same location: the orchestrating agent session's choice, not his ([#174](https://github.com/JanakaSandaruwan/suwa-maga/issues/174)). With `global`, Google gives no guarantee of where a request is processed: a patient's words may be processed in any Google Cloud location. What reaches the model is unchanged (X1, X2; see What the model sees). `asia-south1` (Mumbai), the location until then, is not used. Google's pages do not list this model pay-as-you-go there: they list it pay-as-you-go only at `global`, `us` and `eu`, and say that processing kept in a region outside the US and EU needs purchased throughput. A one-line test call to the model at `asia-south1` did answer on 8 Dec 2026 ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)). That answer does not show where the text was processed, so it changes nothing about `global`. `us` or `eu` would keep processing inside that jurisdiction. Read on 8 Dec 2026 in Google's documentation: [the model's page](https://docs.cloud.google.com/gemini/platform/models/gemini/3-5-flash-lite) (Supported regions), [Data residency](https://docs.cloud.google.com/gemini/platform/resources/data-residency) and [Deployments and endpoints](https://docs.cloud.google.com/gemini/platform/resources/locations).
- No temperature is sent: Google's page for `gemini-3.5-flash-lite` says the model ignores a custom one. So extraction cannot be pinned to repeat. The same words can map to different ids from one call to the next, `tools/eval` results can differ between runs, and one eval run is a sample. C5 does not rest on it: the schema's enums and the app's check against the bank hold whatever the model returns. The tree and report requests send no temperature either.
- What calls have shown, as of 8 Dec 2026: a one-line test call to the model at `global` answered, and one to `gemini-2.5-flash` returned 404 ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)). No call from the app or from `tools/eval` has been made, so nothing shows that the model takes this request and schema, or how well it maps Sinhala, Tamil, romanised or spoken answers. `tools/eval` and the spoken Sinhala test (T11, L8) are still to run. This line is about answer extraction; what has been measured of the tree request is under [Behind the `AI_TREE` switch](#behind-the-ai_tree-switch).

Response, enforced by the schema:

```json
{
  "answers":   { "fever_days": "2_to_4_days", "headache": "yes", "vomiting": "yes" },
  "uncertain": ["<question id>"],
  "nothing_matched": false,
  "transcript": "<what a spoken answer said; spoken answers only>"
}
```

The request builder turns `answers` into the list of question id and answer pairs that the engine takes. If the current question comes back uncertain, the app asks it again rather than guessing (C6); if it is still uncertain after that, it goes into the engine's `unsure` set, like an "I am not sure" tap, and the engine moves on. An uncertain answer to any other question is left unanswered, and the engine asks it in turn if it still matters. For a spoken answer the request builder marks `transcript` required in the schema. It is verbatim, in the language spoken, because the red-flag patterns match it (R3). It is used only for that check, never shown, never logged, and discarded with the clip.

**Gemini while authoring, outside the app (proposed in [#25](https://github.com/JanakaSandaruwan/suwa-maga/issues/25)):** a script in `tools/` where Gemini on Vertex AI drafts a differential table from the guideline text it cites. The draft is written with `reviewed_by: null`, so it cannot ship until it has been checked against its source and `reviewed_by` filled in: the prototype form in M1 (T2), a clinician's sign-off under T7. It is the first step of T6, as a tool for the clinician rather than an app screen.

**Why the Vertex AI backend:** Google doesn't use Vertex AI prompts to train its models, while prompts on the free Gemini Developer API tier may be used to improve Google's products. For health data, Vertex AI is the safer default. It needs the Firebase project on the Blaze (pay as you go) plan.

**What calling from the app gives up**, compared with a server in between:
- The prompt and schema ship inside the app, so anyone who unpacks it can read them. They hold nothing secret, but a fix needs a new app build.
- The proof that nothing identifying reaches the model lives in the app's request builder and its header allowlist (`app/lib/gemini/header_filter.dart`), not on a server.
- MedGemma or an ADK agent later would need a Cloud Run endpoint in front, since Firebase AI Logic only calls Gemini.

## One assessment turn

```mermaid
sequenceDiagram
  actor P as Patient
  participant App as Flutter app
  participant RF as Red-flag matcher
  participant DE as Differential engine
  participant G as Gemini via Firebase AI Logic

  P->>App: Answer by tapping a choice, typing or speaking
  alt Tapped a choice
    App->>RF: Tapped answer and age band
    App->>DE: Question id and answer value carried by the button
  else Typed or spoke
    opt Typed
      App->>RF: Typed text and age band, before any model call
    end
    App->>G: Text or audio, language, age band, sex, current question, the bank's ids and values, reviewed question text, answer labels and synonyms
    alt Call fails or times out, or a spoken answer comes back without a transcript
      App-->>P: Ask the patient to tap a choice or type instead
    else Answer returned
      G-->>App: JSON: answers by question id, uncertain ids, transcript if spoken
      opt Spoke
        App->>RF: Transcript and age band, before any answer is used
      end
      App->>App: Drop any pair not in the bank
      App->>RF: Extracted answers and age band
      App->>DE: Every extracted answer, possibly several
    end
  end
  Note over App,RF: A red-flag hit at any check stops the interview: emergency card and 1990, works offline (R2)
  alt Current question uncertain
    DE-->>P: Ask again rather than guess (C6)
  else Causes still split and under the question cap
    DE-->>P: Next question chosen by the engine, with its choices
  else A stop rule holds
    App-->>P: Check what we understood, labels from the vocabulary
    P->>App: Confirm, or fix an answer (a fix is a new answer: red flags, then the engine)
    App-->>P: Outcome card from the remaining causes and directory rows, or the not-covered card
  end
```

Red flags are checked on every answer: on typed text before any model call (E3), on a spoken answer's transcript as soon as Gemini returns it, on the extracted answers, on a tapped answer, and on any answer fixed on the check screen. A hit ends the interview (R2). Answers Gemini fills for questions not yet asked are applied at once, so the engine skips those questions. The check screen plays every answer back before any outcome (C7). A fix there is a new answer: it goes through the red flags, then the engine runs again and asks any question that opens up. The cap routes to the more cautious band (C11).

**Speech and E3 (decided 5 Dec 2026).** Speech is the one input that reaches the model before a red-flag check: a clip has no text until Gemini returns a transcript, and on-device speech recognition is weak for Sinhala and Tamil. The 1990 button is on every screen (E1) and never waits on the call. The emergency card for a red flag spoken aloud does wait: it shows once the transcript comes back, and not at all if the call fails (see Privacy, residual risks). The Gemini client completes with an error on any failure, and on a spoken answer with no transcript, rather than returning an empty result; the flow applies the timeout (T17 sets it). On an error or timeout the question asks the patient to tap a choice or type instead, and no answer from that call is used.

When Gemini reports `nothing_matched` on the first answer, or the symptoms fit neither presentation, the app shows the not-covered card. It says so plainly, then gives the warning signs and the OPD (C10, D1). Later in the interview, `nothing_matched` means the current question is asked again (C6), like an uncertain answer.

## The possible-causes line (D9)

The outcome card can show which causes a doctor may check for. It presents them as possibilities, never as a conclusion.

- The names are content, never text from the model: each cause's `label` in the table, and the presentation's `other_common_causes`. In the M1 prototype they are an agent's drafts from the public sources each file cites. No clinician has written, checked or signed them off, and no native speaker has read the Sinhala or Tamil ([#50](https://github.com/JanakaSandaruwan/suwa-maga/issues/50)).
- A label is the name of the disease as a patient would know it, and causes of one disease share it: nine of the fever table's 13 causes are dengue at different stages or in different patients, and all nine are labelled "Dengue". The line shows a name once. So it never shows one disease under three names, and a second cause of one disease never pushes another disease off it.
- The line appears only with two or more different names. A single name would read as a conclusion, so then the line is left out. An other common cause (below) counts towards the two or three. It is a name the table did not test for: no answer was weighed against it. So on a fever card with dengue alone left, it is the only name beside the one disease from the table, and "never one" there means never one name on the line, not two diseases the answers were weighed against.
- At most three names. The causes' names come first: must-not-miss causes first, then by points, then file order. No percentages and no "most likely".
- After them come the presentation's other common causes, if it lists any: common causes of the same complaint that the table has no question for, such as a viral fever for a fever, each with its source cited beside it in the file. They are names and nothing else. No question asks about one, no evidence row names one, and no band, service, test or warning sign depends on one, so a card is the same with and without them apart from this line. They never show without a name from the table. A presentation that lists none shows the causes' names alone.
- In M1 only the fever table lists one, "A viral fever, such as flu". The cough table lists none, so a cough card with one disease left shows no line. T69 first listed "An allergy" there. The review of PR [#172](https://github.com/JanakaSandaruwan/suwa-maga/pull/172) found that it then stood on every cough card with fewer than three names from the table, on some of them as the only name beside one serious one (bleeding in the airways, or a chest infection), and it was taken out. **Open, for Janaka:** whether a name from outside the table may ever stand beside one serious name on the cough card. Until he answers, the cough table lists none.
- It sits below the urgency line, where to go, what to bring and the warning signs (D2), behind a **See possible causes** tap, because phones are shared.
- Never on the emergency card, an outcome card in the emergency band, or the not-covered card, and never in the summary for the doctor (D7), which holds the main problem, the patient's age and sex and the answers ([#208](https://github.com/JanakaSandaruwan/suwa-maga/issues/208)), and no cause (behind the `AI_TREE` switch it also lists the test values the patient confirmed: [#205](https://github.com/JanakaSandaruwan/suwa-maga/issues/205)).
- The disclaimer always shows with it. It is an app string: "These are possibilities a doctor may check for. This is not a diagnosis. Only a doctor can tell what is causing this." L5 asks that it be human-translated like every safety string; in the M1 prototype its Sinhala and Tamil are agent drafts awaiting a native speaker ([#50](https://github.com/JanakaSandaruwan/suwa-maga/issues/50)), so L5 is not met.
- `show_possible_causes` in each presentation file switches it. It is `true` in both M1 presentations since 8 Dec 2026 ([#158](https://github.com/JanakaSandaruwan/suwa-maga/issues/158)), on Janaka's request and with no clinician's sign-off; the dated note under D9 in `requirements-and-ux.md` quotes his words. A clinician signs the line off before any real patient use (T7, M2). Setting it to `false` in a pathway's file takes the line off that presentation's cards and changes nothing else on them. Deleting `other_common_causes` from the file leaves the causes' names alone.

The limits are applied in four places, so that no one mistake puts a single name on screen:

- **The bundler** fails the build when a name could not be shown safely: a name missing in a language (L1); two cause labels that read the same in one language and are not the same in all three, since a patient would read one name twice there; an other common cause under a name a cause already has, or more than two of them; and a presentation with the switch on where no card could show two names. It compares names as the red-flag matcher folds text, so case, accents, punctuation and spacing do not make two names differ.
- **The engine** picks which causes qualify (step 7): the first cause of each name, three at most, and none when the card could not show two names or when the cap weighs the not-covered card. It counts the other common causes for that and never picks, orders or returns one.
- **The card builder** drops the causes unless the presentation's switch is on, keeps the line off an emergency-band card, turns the ids into names, adds the other common causes after them, and keeps the line to two or three different names with at least one from the table.
- **The outcome screen** checks again before it draws (two or three different names, never on the not-covered or emergency-band card), as defence in depth, because a single name on screen would read as a conclusion (D3). If a limit changes, change both, the card builder's and the screen's (`possibleCausesToShow` in `app/lib/features/outcome/possible_causes_line.dart`); each has its own tests.

With the line on, the check screen and the card stop saying that no illness is named. For a presentation with the switch on, the check screen says "I cannot tell you what illness you have. I will tell you how soon to be seen and where to go, and sometimes what a doctor may check for." (`assessment_no_diagnosis_possible_causes`) in place of "I will not name an illness. …" (`check_no_diagnosis`). A card that offers the line ends "Suwa Maga is an AI assistant, not a doctor. The possible causes are not a diagnosis." (`outcome_ai_disclosure_possible_causes`) in place of the note that says it has not named an illness. Both swaps were built before the line was switched on, and a patient sees them for the first time now. A card from a Gemini-written tree, behind the `AI_TREE` switch, ends with a third wording, whether or not it offers the line: "Suwa Maga is an AI assistant, not a doctor. AI wrote some of the words here, and no doctor has checked them. This is not a diagnosis." (`outcome_ai_disclosure_ai_written`).

How often the line shows, on the content of 8 Dec 2026 (`app/test/engine/content_tables_test.dart` walks every interview the buttons allow and prints these; the scenario run prints its own):

| Outcome cards outside the emergency band, the not-covered card apart | Fever | Cough or breathing difficulty |
| --- | --- | --- |
| Reached by buttons | 5,452 | 21,490 |
| Show the line on the causes' names alone | 4,804 | 21,380 |
| Show it only because an other common cause makes the second name | 648 | 0 |
| Show no line: one disease is left | 0 | 80 |
| Show no line: two names or more are left, and the cap weighed the not-covered card | 0 | 30 |

The line is on none of the 89,550 outcome cards in the emergency band, the 8 not-covered cards or the 62 emergency cards those same interviews reach.

## What the model sees

The "Sent" column is the extraction request, the only request the app makes with the `AI_TREE` switch off. The app puts nothing from the "Never sent" column into any request, switch on or off. Two things in a request are the patient's own, and the app cannot vouch for what is in them: the words typed for an answer or for the problem, and, behind the switch, the crop of a report photo, which can carry a name the patient leaves inside the frame. What the tree request and the report request carry is under [Behind the `AI_TREE` switch](#behind-the-ai_tree-switch).

| Sent | Never sent |
| --- | --- |
| The answer: typed text, or a short audio clip | Name, phone number, email address |
| The language chosen | Firebase user id, profile id |
| Age band (under 5, 5–17, 18–64, 65+) and sex | The Firebase ID token, which holds the uid and the phone number or email: the header allowlist drops it |
| The presentation's question ids and answer values, in the schema; the current question, as a hint | Device identifiers |
| The bank's reviewed question text, answer labels and synonyms, from the content bundle (C4) | Year of birth: turned into a band on the phone first |
| | Earlier sessions or any history |

`app/test/gemini/privacy_test.dart` checks that every string in a request is reviewed content, a request field or the patient's answer, and that no identifier reaches the body or the headers.

## Content and the build step

```
content/
  redflags.yaml          rules: answers (question id and value) and keyword patterns in si, ta, en
                         and romanised; age-band thresholds; the shared screening questions; reviewed_by
  not-covered.yaml       the not-covered card (C10): band, service, warning signs; reviewed_by
  vocabulary/            labels for every answer value in three languages, with romanised and
                         code-mixed synonyms; common.yaml (values shared across presentations and
                         the red flags) plus one file per pathway, so pathway authors don't collide
  pathways/<name>.yaml   the differential table: causes (label, band, service, likely test, warning
                         signs, must_not_miss, applies_to), the question bank (answer values become
                         the buttons), evidence rows, question_cap, reviewed_by; and for the
                         possible-causes line, show_possible_causes and other_common_causes
  tips/<topic>.yaml      text in three languages, source, published date
  directory/<district>.csv  facility, clinic days, hours, services, what to bring, free,
                         last_updated, synthetic, and optional lat and lng (#215)
  model/                 prompt and response schema
  scenarios/             test cases: red flags, routing, romanised and code-mixed input
  banned-terms.yaml      the terms card text must not contain (D3), scanned by the bundler; its
                         five lists are also packed into the bundle (banned_terms, since PR #179),
                         where the AI_TREE path scans a Gemini-written table with them
```

`tools/bundle` checks the content and writes `app/assets/content.json` with a content version:

- every pathway, `redflags.yaml` and `not-covered.yaml` has `reviewed_by` filled in, and an empty one fails the build (T2). For the M1 prototype it reads `Not clinically reviewed: M1 prototype, drafted from <source>`
- every string exists in Sinhala, Tamil and English, cause labels included (L1)
- every cause has a band, a service, a likely test and at least one warning sign (D4, D6)
- every id referenced anywhere exists: causes and questions in evidence rows, `ask_if` and red-flag rules, and every answer value belongs to its question and has a label in the vocabulary
- a presentation's `ask_first` questions alone stay under its `question_cap`, and no `ask_if` chain loops back on itself
- question ids are global: one id is one question across the whole bundle, defined once
- within a presentation, two cause labels that read the same in one language are the same in all three: causes of one disease share a label, and no other two names can be read as one (D9)
- an other common cause has a name no cause of its presentation has, in any language, and a presentation lists two at most (D9)
- a presentation with `show_possible_causes` on can show two names on some card: two different names among causes outside the emergency band that apply to one person, or one such name and an other common cause (D9)
- the not-covered card has a band, a service and at least one warning sign (D6)
- every service a card can name is `opd` or `etu`, the services the outcome card has a label for, and some directory row offers it (D4, D5)
- a red-flag rule whose `patterns` leave out any of `en`, `si`, `ta` or `romanised` gets a warning (R3)
- no card text names a condition as a conclusion, a medicine, a dose, or diet and fluid advice (scanned against a banned-terms list). Cause labels and a presentation's other common causes may name a condition, since they appear only in the possible-causes line, but are scanned for the rest and for wording that states a conclusion

Every error names the file and the place in it. CI runs the bundler in full, so a content file that isn't there fails the build, and the app's tests then run over the bundle it wrote. `--allow-incomplete` is a local option for working on partial content: a file that isn't there yet is a notice and nothing is written, but every file that is there is checked in full. Neither CI nor an app build uses the flag. The input format of every file is the library doc at the top of `tools/bundle/lib/bundle.dart`.

App screen strings that never change live in Flutter's `.arb` files. L5 asks for a human translation of the safety strings among them. In the M1 prototype the Sinhala and Tamil there are agent drafts. `@@x-status` at the top of `app/lib/l10n/app_si.arb` and `app_ta.arb` says so, and a test pins that mark (`app/test/features/language/translations_test.dart`). They stay drafts until a native speaker checks them ([#50](https://github.com/JanakaSandaruwan/suwa-maga/issues/50)), so L5 is not met.

The bundle ships inside the app, so everything in the left column below works from the first launch with no network (Q3, E2). Updating content without a new app release is M2.

## Offline

| Works with no network | Needs a network |
| --- | --- |
| Emergency card and the 1990 button | First sign-in |
| An assessment answered only with buttons | Typed or spoken answers (the Gemini call) |
| Health tips and the directory | |
| Profile and language change | |

An assessment answered with buttons only never needs the model, so the main path still works with no connection.

That is the app with the `AI_TREE` switch off. With it on, a fever or cough check asks Gemini for a tree before any question (#212). The report question, last in the check (#205), typing the values and the values screen need no network; reading a photo does, and with none the patient types the values or goes on without them. With no network the tree request fails, and the check goes on from the hard-coded table with no error shown, the report question still last. The patient sees the waiting screen until it fails; how long that is on a phone with no connection has not been measured (PR #186). A problem with no table cannot be checked offline with the switch on or off: the reading of the patient's words needs the network, and the not-covered card follows.

## Privacy

- The profile and every session stay on the phone (P4, X3).
- The phone's position, for putting the nearest place first, stays in memory on the phone: no store holds it, and no request carries it (#215; P4, X1). The app asks for it only when the patient taps "Show the nearest first", which is not on the emergency card. If the phone allowed it before, the app reads it without asking, at start and each time a list of places is shown, and drops a position older than ten minutes if no new one comes.
- Firebase holds only the sign-in record: a phone number, or a Google account's email, name and photo URL. M1 cannot delete it (A8 is M2).
- On the phone, the Firebase Auth SDK, and on iPhone Google Sign-In, keep the signed-in account, email included, in their own storage until sign-out. The app's own code never reads it, and nothing the app writes holds it (see Sign-in).
- A typed or spoken answer goes to Gemini at Google's `global` location, and Google gives no guarantee of where it is processed: it may be any Google Cloud location (decided 8 Dec 2026, [#136](https://github.com/JanakaSandaruwan/suwa-maga/issues/136); see The Gemini call). Nothing the app adds identifies the patient (X1, X2), but the answer is the patient's own words about their health. The submission's privacy section has to say this plainly.
- A voice clip could contain a spoken name. The question screen asks for symptoms only, and the app deletes the clip once Gemini has answered. This is a residual risk for the submission's responsible AI section.
- A spoken red flag is caught a few seconds later than a typed one, once Gemini returns the transcript, and not at all if the call fails; the patient is then asked to tap or type. Even when the call succeeds, a red flag Gemini drops, paraphrases or translates in the transcript slips past `matchText`, more likely in Sinhala (L8). `matchAnswers` catches it only if it maps to a bank answer. The 1990 button is on screen throughout. This is the second residual risk for that section.
- A unit test (`app/test/gemini/privacy_test.dart`) proves no identifier reaches Gemini, in the request body or its headers, plus one captured request for the video.
- Behind the `AI_TREE` switch more of the patient's own words and choices go to Gemini, at the same location: the words typed for the problem, and the hard-coded questions already answered with the answers chosen. The test values the patient confirms go into no request since #205: they are listed on the summary for the doctor. Nothing the app adds identifies the patient. A report photo is different: the crop is a picture, and **a name the patient leaves inside the frame is in it**. Since PR #193 a build with the switch on can send one, when the patient chooses to photograph a report; no crop has been sent from the app by anyone. See [Behind the `AI_TREE` switch](#behind-the-ai_tree-switch).

## Behind the `AI_TREE` switch

A second path through an assessment, built on 8 and 9 Dec 2026 (PRs #166, #170, #177, #178, #179, #181, #182, #185, #186, #190, #193). This section describes `main` at `0a1f849`, with what #203, #205 and #212 changed since. In the code and in this section, "hard-coded" and "reviewed" both mean the content in `content/`, as against what Gemini writes. Neither means a clinician has read it (T2).

**What is not known, said first:**

- The switch is off by default, and nobody has run a build with it on, on a phone or an emulator. PRs #179, #186 and #193 each record an iPhone simulator build with it on, which was not launched, and there is no record of an Android build. On 9 Dec 2026 an agent session launched a build with the switch on, `main` at `641caeb`, on the iPhone simulator ([#208](https://github.com/JanakaSandaruwan/suwa-maga/issues/208)). That first build had no App Check debug token, so App Check refused the token the SDK made itself, and every Gemini call the app tried failed before it was sent: a typed problem got the not-covered card. The session rebuilt it with the team's iOS debug token, which App Check accepted when the session checked it directly; the rebuilt app has made no Gemini call. The coordinating agent session tried the path twice in a browser on 9 Dec 2026, each time with a saved reply behind a local stand-in and no call to Gemini: PR #179's branch at `a1f982d` ([#180](https://github.com/JanakaSandaruwan/suwa-maga/issues/180)), then `main` at `5ac2d76` ([#188](https://github.com/JanakaSandaruwan/suwa-maga/issues/188)). Both were before the report question was in the check. Since then, one more try-out of the same kind, on 9 Dec 2026, for #205: a typed problem and fever, each run to the report question as the last question, with one tree request each. On the typed problem, typed values were confirmed on the values screen and listed on the summary for the doctor; on fever the answer was no. No photo was taken or read there; the photo and read steps have been run only in the scratch widget tests PR #193 records, with a stand-in reader and a stand-in generator, and those are not committed. The app's own route to Gemini for a tree or a report, through Firebase AI Logic, has never been used.
- No table from the prompt on `main` has been measured, in any language. The one measurement (8 Dec 2026, [#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)) used an earlier prompt; it is at the end of this section.
- No report has been read by Gemini from the app, or by any agent with the prompt and schema on `main`: they have never been sent. How well Gemini reads a phone photo of a Sri Lankan report, printed or handwritten, is unknown. No tree request with test values was ever made, and since #205 none is: Gemini's questions are written without them. Nobody has opened the camera or the photo chooser from the app.
- No clinician has read either hard-coded table (both say `Not clinically reviewed: M1 prototype`), the prompts, or any word Gemini wrote. Nobody reads a table before the patient does. The Sinhala and Tamil app strings are agent drafts ([#50](https://github.com/JanakaSandaruwan/suwa-maga/issues/50)), the report question, the report screens and the line over the values on the summary for the doctor among them, and nobody who reads Sinhala or Tamil has read a Gemini reply.
- Tests cover part of the path and not the rest: nothing tests the evaluator, the danger check, the flow with a tree or a report, the card and screens of a tree, the report question, the wait for a read and the values screen, the values on the summary for the doctor, or the report request and its reader ([#175](https://github.com/JanakaSandaruwan/suwa-maga/issues/175)). [What tests cover on this path](#what-tests-cover-on-this-path) has both lists. Those parts were built without new tests on Janaka's words of 8 Dec 2026: "Build the app first no need to have test added. we can add later".
- The banned-terms lists were written for fever and cough card text and are thin for anything else, most of all in Sinhala and Tamil ([#183](https://github.com/JanakaSandaruwan/suwa-maga/issues/183)).

### The switch

`app/lib/main.dart` holds `const aiTree = bool.fromEnvironment('AI_TREE');` and nothing else reads it. A build made with `--dart-define=AI_TREE=true` has it on; every other build has it off. With it off the app makes no table generator and no report reader, and no request, screen or card differs from the rest of this document: no check asks for a report, and nothing opens the camera. With it on, the path is still off when the bundle carries no banned-terms lists: write the bundle first, because with an older `content.json` the switch does nothing. The report reader is made only when the table generator is (`reportReaderFor`), so the report question is there exactly when the path is. It is then the last question of a check, whichever table the check ran on, before the check screen of any outcome outside the emergency band (#205). One thing follows the switch alone: with it on, each start of the app deletes a report photo's file that a closed app left behind (`ReportPhotoSource().deleteStale()`); with it off nothing at start changes. Voice stays off either way (L8). The home screen gains one sentence: "You can ask about any health problem: tap {choice} and tell us in your own words."

### The two paths

| | Switch off | Switch on |
| --- | --- | --- |
| Fever or cough | The hard-coded table: its questions, the check screen, its card | Red flags, then the hard-coded danger check on the hard-coded answers taken from the patient's words; it asks no question (#212). If those answers already give an emergency: the hard-coded questions, check screen and emergency card, as with the switch off, with no report question on the way. If not: Gemini writes a table, the patient answers its questions from the first, then the report question, and the card comes from that table |
| Any other problem, typed on the open prompt | The not-covered card (C10) | Red flags, then Gemini writes a table. No hard-coded question is asked (#203): Gemini's questions, then the report question, and the card comes from Gemini's table |
| A test report | Never asked for | Asked for once in a check, as its last question, before the check screen, and never on the way to an emergency card (#205): photographed and read by Gemini, typed, or none. Only the values the patient confirms are used, and only on the summary for the doctor; no request carries them |
| A red flag in the patient's words or in an answer to a hard-coded question | The emergency card | The same card, in the same words |
| The Gemini call fails | Typed answers only: the patient taps instead | A tree, fever or cough: the check goes on from the hard-coded table. A tree, any other problem: the not-covered card. A report read: the patient types the values or goes on without them |

**A fever or cough check, step by step** (`app/lib/flow/assessment_flow.dart`, `danger_check.dart`, `generated_tree.dart`):

1. The red-flag matcher runs on the patient's words before any call (E3) and on every answer to a hard-coded question.
2. The danger check is the hard-coded table with one thing left to find out: emergency or not. The same engine walks a copy of the table in which every cause outside the emergency band has one band and one service, and no row rules such a cause out. Until #212 it asked the table's screening questions, then only the questions that can rule out an emergency cause. Since #212 it asks none (Janaka, 9 Dec 2026, in the Claude Code session that keeps the browser try-out: "Does this cough and fever hard code? make it dynamic as well"). It runs only on the hard-coded answers there are, those the reading took from the patient's own words, which a tapped "Fever" or "Cough" does not have. The engine asks while any screening question has no answer (9 for fever, 7 for cough) and keeps an emergency cause until an answer rules it out, so on those answers alone it ends in an emergency only when the words answered every screening question; in practice the red-flag matcher of step 1 is the only hard-coded check before Gemini's questions. The card's hard-coded warning signs are then those of every cause of the table that applies to the patient. Nothing under `app/lib/engine/differential/` or `app/lib/engine/redflags/` changed for this path. The card builder in `app/lib/engine/card/` did (PRs #179 and #186: `content_card_builder.dart`, and the new `reviewed_table_signs.dart`). Before #212, on a path with no danger sign, PR #186 counted 8 hard-coded questions for a cough (10 for a child under five) and 11 to 13 for a fever; since #212 none is asked.
3. If those answers already put the danger check in the emergency band, the hard-coded engine takes over on the whole table and Gemini is not asked. PR #186 records a walk over every button path of both tables (14,620 endings for cough, 63,224 for fever): the danger check gave an emergency exactly when the hard-coded interview does. The coder and the reviewer each ran it. It was a scratch run, is not committed, and is not a test. It was of the danger check that asked its questions: since #212 a button path gives it no answer, so it finds no emergency there, and a danger sign on that path is found only by Gemini's table.
4. Otherwise the app asks Gemini for a table and shows a waiting screen: "AI is writing these questions now, so no doctor has checked them. This can take up to half a minute.", with "Stop and go back" and the 1990 button. The request carries no test value (#205).
5. When a reply passes the safety check, the patient answers Gemini's questions. They take taps only: no typing and no voice, so no request ever carries Gemini's words back.
6. When no question is left, the app asks, once in a check and in its own words, whether the patient has a recent test report ([The test report](#the-test-report), below). Not when the outcome is in the emergency band: that goes to the check screen with no report question (#205).
7. The check screen (C7) lists every answer. A changed answer to a hard-coded question, or a changed age band, sex or language, makes a new request, a second wait and new questions. The report question is not asked again: its answer is kept with the others.
8. The card is built from the table (below). Its summary for the doctor lists the test values the patient confirmed, if any.

If the request in step 4 fails in any way, the rest of that check is the hard-coded table's, from the answers already given (none on a tapped choice: then from its first screening question), and the report question still comes last. No error is shown. Leaving the waiting screen did the same until #212, and still does when there is a step before it. Since #212 the wait is the first step of a check started from a choice tapped on home: "Stop and go back" then goes home, and tapping the choice again asks for a tree again, so on a slow connection the hard-coded questions come only once the call fails or runs out of time. That is the agent session's choice in #212, not Janaka's.

**A problem with no table.** The path starts only where the reading of the open prompt came back and named neither fever nor cough. When that reading itself fails (no network, or Firebase not started), no table is asked for and the not-covered card follows, as with the switch off. Otherwise the app asks for a table from the words typed on the open prompt and shows the same waiting screen. No hard-coded question is asked. Until 9 Dec 2026 the patient first answered every `ask_first` question of both hard-coded tables, ten in all; Janaka had them removed (#203). The red-flag matcher has run on the opening words, and on the answers the reading took from them, before the request, and a red flag there ends on the emergency card with no table asked for. Those answers are not carried into the check: the table holds Gemini's questions only, and no red-flag rule names one of them. So from here a danger sign the patient did not type reaches the emergency card only through the evaluator's rule below. Once the table has come, Gemini's questions, and when none is left, the report question (#205); not when the outcome is in the emergency band. A failure of the request gives the not-covered card, with no report question. Until #205 the report question came once the table had come, before Gemini's first question, and confirmed values made the app ask for a second table with them; neither is so now.

### The three requests

One class, `RequestBuilder`, still assembles every request, and a `GeminiRequest` can be made no other way. All three go through the same transport and header allowlist, to Vertex AI at `global`, with no temperature.

| Request | When | Model and thinking level | Holds | Reply |
| --- | --- | --- | --- | --- |
| Answer extraction (`build`) | A typed or spoken answer, switch on or off | `gemini-3.5-flash-lite`, `MINIMAL` | See What the model sees | Question ids and answer values |
| Tree (`buildTable`) | Switch on: once for each check; again for fever and cough when what it was written for changes. At most two calls inside one 30-second limit; the second only when the safety check rejected the first reply | `gemini-3.8-flash`, `LOW` | The tree prompt; `language`, `age_band`, `sex`; when present, `known`; and the problem text. Never `test_values` since #205 | `covered`; causes (id, label, band, `must_not_miss`, warning signs); questions (id, text, short label, answers); evidence rows (question, answer, `supports`, `rules_out`) |
| Report (`buildReport`) | Switch on: when the patient photographs a report, frames its results and agrees to what is sent (PR #193). Typing the values sends none. No one has sent one from the app | `gemini-3.5-flash-lite`, `MINIMAL`; one call, 30 seconds, never a second | The report prompt and the crop as a JPEG. No language, age band or sex | No free text: `readable`, four tests with a number and a unit from a fixed list, and the dengue NS1 result as positive, negative or absent |

- **The problem text** is what the patient typed on the open prompt. When a fever or cough check started from a tap, it is the presentation's label ("Fever"), under a prompt written for a typed problem with no table: what Gemini makes of that is not measured.
- **`known`** is sent for fever and cough: each hard-coded question that has an answer, with the answer chosen, as the content's own text in the patient's language. "I am not sure" is left out. A `KnownAnswer` can be made only from a content question and one of its own answers. One thing to know: an answer that a reading of the patient's words filled in goes into `known` before the patient has seen it on the check screen. For a problem with no table the request has no `known`: it is made before any question, and the check asks no hard-coded question (#203).
- **`test_values`** is in no request the app makes (#205). `TableRequest` and `buildTable` can still carry it (PR #181): for each test its name from a fixed list, its number in the standard unit and that unit, and the dengue NS1 result as positive or negative. The flow never sets it: the report question comes after Gemini's questions, and the values the patient confirms go on the summary for the doctor. From PR #193 until #205 the flow set it from the values screen, and a problem with no table made a second tree request with it. No request with `test_values` has been sent to Gemini.
- **The prompts and schemas** of the tree and report requests are Dart constants in `app/lib/gemini/` (`table_prompt.dart`, `table_schema.dart`, `report_prompt.dart`, `report_schema.dart`), not in `content/model/`. The tree prompt asks for 4 to 8 causes and 5 to 8 questions, names no disease, and tells Gemini the two-answer rule below. Its words are an agent's. It still tells Gemini the app has no table for the problem, for a fever or cough as well.
- **Models.** Extraction and the report request use the model Janaka chose ([#136](https://github.com/JanakaSandaruwan/suwa-maga/issues/136)). His choice was of the model and its location; `MINIMAL` is that model's default thinking level and its lowest, not something he chose. The tree request's model and level are the orchestrating agent session's choice ([#174](https://github.com/JanakaSandaruwan/suwa-maga/issues/174)), made on the measurement at the end of this section; `gemini-3.8-flash` refused `MINIMAL` with HTTP 400. They are two constants in `gemini_model.dart`.

### The safety check on a reply

`parseGeneratedTable` (`app/lib/gemini/generated_table.dart`) is plain Dart. It returns a table or rejects the reply whole; it never repairs one. It checks:

- the shape, and that `covered` is true;
- the size: 2 to 8 causes, 1 to 8 questions, 2 to 4 answers a question, 1 to 4 warning signs a cause, 1 to 32 evidence rows;
- the ids: unique, each reference resolves, no row both supports and rules out one cause;
- every text: one line, within a length limit (a question 200 characters, a warning sign 120, a cause's name 80, a short label 50), no link, no markup, no number with a dose unit, no more than six digits in a row, and in the patient's script (in Sinhala or Tamil, Latin letters only as an abbreviation of two to five capitals);
- the banned terms (D3): the `conclusions`, `medicines`, `doses` and `diet_and_fluids` lists over every text, Gemini's question text and answer labels included; the `conditions` list over the warning signs only. A cause's name may name a condition, since it shows only in the possible-causes line.

Three of the text rules may reject honest text and are to be judged on measured replies ([#173](https://github.com/JanakaSandaruwan/suwa-maga/issues/173)). The check is of shape, script and wording. It cannot tell whether a question is the right one to ask or a cause is banded rightly.

An accepted table is then converted into the app's own table type (`generatedPresentation`, `app/lib/gemini/generated_presentation.dart`). The conversion, not the check, puts `_gen_` in front of every cause, question and answer id, so one can never be taken for a hard-coded id: the bundler accepts no id that starts with `_`. It also gives the table a `reviewed_by` that claims no review: "Not reviewed: written by Gemini for one patient and checked only by code. No clinician and no translator has read it."

### The evaluator

`GeneratedTableEvaluator` (`app/lib/generated/`) runs an accepted table. It is plain Dart with no clock, randomness or network: one table and one set of answers always give the same steps and outcome.

- It asks the hard-coded screening questions passed to it first, each one that has no answer yet, then Gemini's questions in the table's order. Neither path passes it any: fever and cough ask none since #212, and a problem with no table has none since #203. There is no question cap; the safety check's limit of eight is what ends an interview.
- An answer whose evidence row lists a cause in `supports` counts once for that cause. No answer rules out an emergency-band or must-not-miss cause. "I am not sure" supports nothing.
- **The emergency outcome needs two answers.** An emergency-band cause gives it when two of its supporting rows hold, or when one holds and the table has only one question about that cause. One such row, where the table has two questions about the cause, gives "see a doctor today" (PR #182). The first browser try-out showed why: with every answer "No", a row that supported a blood clot on "no injury" alone gave the emergency card.
- The band is never below the floor it is given, which is "see a doctor today" on both paths.
- **The names the card may show** (the rule of [#188](https://github.com/JanakaSandaruwan/suwa-maga/issues/188), on `main` since PR #190). First the causes an answer supports: most supporting answers first, then the more urgent band, then table order. Then the causes no answer supports, when they are outside the emergency band and no answer rules them out, in table order. The names are the first three of that list, and only when it holds two or more: two or three names, never one (D9). When it holds fewer than two, there are no names if no answer supports a cause. If one does, the names are those of before PR #190: the first three of all the causes still possible, and none when only one is.
- So a patient who answers "No" to everything now sees names, where the table has two or more causes outside the emergency band that no answer rules out. Before PR #190 that patient saw none, unless a "No" supported a cause. Nothing the patient said supports those names. An emergency-band cause no answer supports is not named, apart from that one fall-back; its warning signs are on the card all the same. Only the names changed: the band, the floor, the two-answer rule, the questions and the warning signs are as before.

What it cannot do, from PRs #177, #182 and #190:

- It cannot know an emergency the table does not name.
- The hard-coded red-flag rules do not see a tap on one of Gemini's questions: a rule names hard-coded question ids. They run on the patient's words, on the hard-coded answers taken from them, and, after a failed tree, on the hard-coded questions; since #203 and #212 no hard-coded question is asked before Gemini's.
- It cannot tell a danger sign from the absence of another cause's sign. Two "absence" rows for one emergency cause still give the emergency card.
- One real danger sign of an emergency cause, where the table asks two questions about that cause, gives "see a doctor today" and not the emergency card.
- A wrong row, band or word in the table is used as written. The evaluator only bounds it.
- A name is not a finding. For a patient no answer points anywhere, the names are causes the table lists outside the emergency band, the first three in the order Gemini wrote them, and the first can be a serious one: on the recorded leg-pain table it is "Cellulitis or severe skin infection" (PR #190). The prompt asks Gemini for no order, so which three come first is not measured. The card's disclaimer says "These are possibilities a doctor may check for. This is not a diagnosis."; no string says the names may not fit the patient's answers.
- In the fall-back, where one cause is supported and no other name is left, a card can still name an emergency-band cause that no answer supports. A narrower fall-back is [#194](https://github.com/JanakaSandaruwan/suwa-maga/issues/194), for after the submission.

### The card

`ContentCardBuilder` builds the card of a Gemini-written tree from hard-coded parts first:

| Part | Comes from |
| --- | --- |
| Band | The evaluator's outcome, never below "see a doctor today". A well adult who would get "see a doctor soon" (fever) or self care (cough) from the hard-coded table gets "see a doctor today" here |
| Where to go | The not-covered card's service (`opd`) and the directory rows for it |
| Likely test | None, by design ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)), for fever and cough too |
| Warning signs | Hard-coded ones first and whole: for fever and cough the table's own, then any of the not-covered card's that are not among them; for another problem the not-covered card's |
| More warning signs | Gemini's, behind their own tap ("See more warning signs, written by AI"), under "AI wrote these warning signs for your problem. No doctor has checked them." Never on a card in the emergency band |
| Possible causes | Gemini's names, under D9's rules (two or three different names, never one, behind the tap, never in the emergency band) and under "AI wrote these names. No doctor has checked them." |
| The emergency card | Hard-coded words only, with no reason line. Nothing Gemini wrote is on it |

Every screen that shows a word Gemini wrote says so, in three languages: the waiting screen; each of Gemini's questions ("AI wrote this question. No doctor has checked it."); the check screen ("AI wrote some of these questions. No doctor has checked them."); the card ("AI wrote some of the questions you were asked…", and its last line, quoted under The possible-causes line); and the summary for the doctor ("AI wrote some of the questions the patient was asked. No doctor has checked those questions.").

### When something fails

| What happens | Fever or cough | A problem with no table |
| --- | --- | --- |
| The bundle has no banned-terms lists, or they cannot be read in full | The path is off: as with the switch off | The same |
| Firebase is not started, there is no network, or the call fails | The hard-coded table, from the answers already given | The not-covered card |
| No accepted reply inside 30 seconds | The same | The same |
| The safety check rejects the reply, and the second try too | The same | The same |
| The reply says it cannot cover the problem | The same | The same |
| The patient leaves the waiting screen | The same, for the rest of that check | The reply is dropped when it comes |
| A report read fails, is late or comes back with nothing to use, or the patient stops its wait | The values screen, empty: "The photo was not read. You can type the values here, or go on without a report." | The same |
| The patient leaves the report photo screen without a photo | The report question again | The same |

The first six rows are about the tree request a check starts with; the last two came with the report (PR #193). PR #193 also brought two that #205 removed with what they were about: a failed second tree request made with test values, and the line that told the patient the values were not used. No request carries a value now. Nothing is logged on a failure, and the patient is not told why. So the same answers give the card of Gemini's tree when the call works and the hard-coded card when it does not (T4). PR #186 also found one case in which the hard-coded interview is the more urgent of the two: 57 of 60,000 random cough patients in the reviewer's run, all with typed answers that were asked again until the cap; none by taps alone, and none for fever. And the hard-coded questions that the danger check leaves out are not asked on this path at all.

### What is not stored

- A table Gemini wrote, and the words typed for the problem, are held in memory for one check and dropped when it ends. Neither is written to the phone, logged or sent anywhere but in the request.
- A report photo's file is deleted as soon as its bytes are read, and the bytes are wiped. The crop is a new JPEG of the framed pixels, at most 1600 pixels a side, with none of the photo file's own data in it.
- The crop is held in memory only while it is read: the flow passes it to the reader and keeps no reference to it. Its bytes cannot be wiped, and stay in memory until the SDK's own call ends; the reader stops waiting after 30 seconds and does not cancel the call (PR #193). What was read, and the values the patient confirmed, are held in memory on the interview and go with it. The confirmed values also go with the card, for its summary for the doctor (#205). They stay in memory, held by the card and by the last screen of the check, until the next check starts or the app closes; they are never stored. None of it is written to the phone or logged.
- A photo left in the app's private cache when the phone closes the app while the camera is open is deleted at the next start of the app, by a build with the switch on (PR #193), and when the report photo screen is next opened.
- What the app cannot remove (PR #170): a copy the phone's own camera app saves to the gallery by its own choice. Nobody has checked either of these on a phone.

### The test report

Janaka asked for it: "Asks for reports as well. use them for diagnosis if any" (8 Dec 2026, relayed by the coordinating session; [#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163)). Three pull requests built it: the phone half (PR #170), the Gemini half (PR #181), and PR #193, which put both into the check. On 9 Dec 2026 he typed "ask test report as last question" ([#205](https://github.com/JanakaSandaruwan/suwa-maga/issues/205)), and the question moved to the end of the check; with it the values stopped going to Gemini and went on the summary for the doctor (Whose decisions, below). All of it is behind the switch: `main.dart` makes the report reader only when it makes the table generator, and with no reader the flow asks no report question and nothing opens the camera.

**No report has been read by Gemini from the app, and none by any agent with the prompt on `main`. No tree request with test values was ever made, and since #205 none is. Nothing has run on a phone, and nobody has opened the camera or the photo chooser from the app.** What follows is what the code does, read from `main` at `0a1f849` with the change of #205.

**What a patient sees** (`app/lib/flow/assessment_flow.dart`, `app/lib/features/report/`):

1. **The report question,** once in a check, in the app's own words: "Do you have a recent test report, such as a blood test?", with "Yes, I will take a photo of it", "Yes, I will type the values" and "No, I do not have one". It is the last question of the check (#205): it comes once no question is left, before the check screen, whichever table the check ran on: Gemini's, or the hard-coded table a fever or cough check fell back to. Never on the way to an emergency card: an outcome in the emergency band goes to the check screen with no report question. "No" makes no call. The answer is kept with the other answers, so a fix on the check screen does not ask it again, and Back to before it undoes it.
2. **A photo** opens the report photo screen of PR #170 (`app/lib/report/`, `app/lib/features/report/`), in three steps: take or choose a photo, put a frame around the results, see exactly what would be sent and agree or go back. `cropReportPhoto` is the one way to make a `ReportCrop`, and that screen is its one caller. Any way out but "Yes, use this" comes back to the report question with nothing read.
3. **The read.** The flow hands the crop to the report reader, keeps no reference to it and builds no request itself. The reader makes the report request: one call, 30 seconds, never a second. A waiting screen shows meanwhile, "Reading your report": "Google's Gemini service is reading the part you put inside the frame. This can take up to half a minute. Next, you will check each value against the paper.", with "Stop and type the values" and the 1990 button.
4. **The values screen, always,** after a photo and for typing: "Look at the paper. Each value here must be the same as on the paper, with the same unit. Change any that is wrong. The values you use go on the page for the doctor at the end." Until #205 its last sentence said the values were sent to Gemini to write the next questions. Each value is shown twice, "On the paper: …" and "The app will use: …", with "Change" and "Remove". "Add a value" takes one of four tests (platelet count, white cell count, packed cell volume, haemoglobin), a number, and one of that test's units from a fixed list; one value for a test. The dengue NS1 result is three choices: "Positive", "Negative", "Not on the report". There is no free text: the number box takes up to seven digits and three decimals, and everything else is a button. A test whose number the conversion refused is named as not read. Nothing is used until "Use these values"; "Go on without a report" uses none.
5. **Then the check screen,** and after it the card. The card's "Show this to the doctor" opens the summary for the doctor (D7), which lists the confirmed values after the answers, under "From a test report. The patient checked these values against the paper.": each test's name, its number and its standard unit, and the dengue NS1 result. They are on no card itself, not on the check screen and not on the emergency card, and no request carries them (#205). So when a fix on the check screen moves a check on a Gemini-written tree into the emergency band, the patient gets the emergency card, which has no summary, and the values are shown nowhere, though the values screen said they would go on the page for the doctor; on fever or cough fallen back to the hard-coded table, an outcome card in the emergency band keeps its summary and lists them. Neither is unsafe: the emergency card says to go now.

What to know about it:

- **The conversion** (PR #181: `app/lib/gemini/`). A strict parser of the reader's reply, and plain Dart that turns each number, read or typed, into a standard unit (counts in `x10^9/L`, packed cell volume in `%`, haemoglobin in `g/dL`) and refuses one outside wide bounds. The bounds are not clinical limits: an agent and the orchestrating session chose them. A wrong unit can still pass: a platelet count of 5 thousand read or typed as 5 lakh is used as 500. The values screen is the only guard against that, and nothing after it can catch it.
- **Numbers Gemini read are on a screen before the patient confirms them.** That is the values screen's purpose. No word Gemini wrote is shown there: the test names and every sentence are app strings, and the reply holds only numbers and units from a fixed list.
- **A name can reach Gemini.** The crop is a picture. A name the patient leaves inside the frame is in it. The screen asks the patient to keep it out and shows the crop before it is used. Janaka accepted this for the demo (requirements, the X1 note). A patient who types the values sends no picture.
- **The 1990 button is hidden while the phone's camera or photo chooser is open** (E1): they cover the app. The photo screen's first step says so: "While the camera or your photos are open, the 1990 button is hidden. To call 1990, close them first." He accepted this for the demo too; the question he answered names the camera (requirements, the E1 note). The report question, the wait for a read and the values screen all keep the button, and the values screen opens no dialog or menu over it.
- **No rule reads a value, and no request carries one.** The red-flag rules, the danger check, the evaluator and its floor are as they were, and Gemini's questions are written before the report question, so a report never changes the urgency or the questions: a dangerously low platelet count is only a line on the summary for the doctor. Janaka's ask, "use them for diagnosis if any", is met only by showing the values to the doctor (#205).
- **What it costs in calls.** "No", "Go on without a report" and typed values: none. A photo: one read, up to 30 seconds. A report adds no tree request: no value goes into one (#205).
- **Not built:** the values on the check screen (PR #193), and a fixed rule that raises the urgency on a dangerous value. A test can be given only in the units of the fixed lists. Since #205 the values are on the summary for the doctor.

### What tests cover on this path

Checked against `app/test/` on `main` at `6cb0f24`, and again at `0a1f849`: PR #193 added no test and changed one, the rule about imports below. Each of these tests uses a stand-in for Gemini or a recorded reply. None calls it.

Covered, by tests that came with PRs #166, #170, #178, #181 and #185:

- **The safety check on a reply:** `generated_table_test.dart`, `table_script_test.dart` and `table_banned_terms_test.dart`, in `app/test/gemini/`.
- **The conversion:** `generated_presentation_test.dart`. Beside it, `generated_table_engine_test.dart` walks a converted table with the hard-coded differential engine, which is not the evaluator this path uses.
- **The tree request and the generator:** `table_request_test.dart` (the request, the schema, and that the prompt states the parser's limits), `gemini_table_generator_test.dart` (one call, the time limit, each failure, and the second call after a rejected reply, all over a stand-in transport) and `privacy_test.dart` (a tree request that holds the problem, language, age band and sex, and its headers).
- **The probe script** kept beside those tests (`table_probe_test.dart`), with two recorded replies for leg pain: an English one the check accepts and a Sinhala one it rejects.
- **The report photo's phone half:** `app/test/report/` and `app/test/features/report/`: the frame, the crop, the three steps of the report photo screen, the photo's file and the platform settings.
- **One rule about imports** (`app/test/flow/assessment_flow_test.dart`): a file in `app/lib/flow/` may import six files of `app/lib/gemini/` and no other, and never names `GeminiTableGenerator` or `GeminiReportReader`. PR #193 widened it from four files to six, for the report reader's interface and the value types; its review counts that as a weakened test and judged it the narrowest that works.

Covered by no test ([#175](https://github.com/JanakaSandaruwan/suwa-maga/issues/175)):

- **The evaluator** (`app/lib/generated/`). There is no `app/test/generated/`, and PRs #177, #182 and #190 each added none.
- **The switch, the danger check and the flow with a tree:** `main.dart` with the switch on, `danger_check.dart`, `generated_tree.dart`, and every step of `assessment_flow.dart` that asks for a tree, waits, falls back or asks again. Nor the banned-terms lists on their way into `content.json` and out of it (PR #179).
- **The card and the screens of a tree:** what PRs #179 and #186 changed in `app/lib/engine/card/`, the waiting screen, and the notices on a question, the check screen, the card and the summary for the doctor.
- **`known`** in a tree request, and `test_values`, which the builder can still put in one though the flow never sets it (#205).
- **The report request and its reader:** `buildReport`, `gemini_report_reader.dart`, the parser of the reply and the unit conversion.
- **The report in the check** (PR #193): `reportReaderFor` and the delete at start in `main.dart`; the report question and where it is asked, last since #205; the wait for a read; the values screen; every failure path; and the values on the summary for the doctor (#205, which added no test). PR #193 lists the tests owed, and they are on #175. What it ran instead were scratch runs that are not committed: a widget test with a stand-in reader and a stand-in generator, and a layout check of the values screen.

So a change to the first list has tests to keep in step, and a change to the second has none: a reviewer reads that code. The second list was built without new tests on Janaka's words of 8 Dec 2026, quoted at the top of this section.

### What has been measured

- **The tree request, once, with an earlier prompt** (the coordinating session's calls of 8 Dec 2026, on [#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161); five problems, one made-up patient). On `gemini-3.5-flash-lite` at `MINIMAL` the safety check accepted 15 of 15 English replies, 4 of 15 Sinhala and 12 of 15 Tamil. On `gemini-3.8-flash` at `LOW` it accepted 9 of 9 Sinhala replies; a tenth call was refused for quota. A tree took about 12 seconds, 35.6 at most. "Accepted" means the right script and shape, no more: nobody who reads Sinhala or Tamil has read the replies, and the trees were small.
- **Since then the prompt has changed twice** (PRs #178 and #185), two lines were added to it for `known` and `test_values` (PR #181), and the request's model and level changed. Nothing has been sent with the prompt on `main`: not in English, Sinhala or Tamil, not a second try, not a `known` or `test_values` line, not a bare label as the problem.
- **Report reading:** two made-up reports were read, eight values as written, with another prompt and a free-text unit ([#164](https://github.com/JanakaSandaruwan/suwa-maga/issues/164)). The prompt and fixed-unit schema on `main` have not been sent, by the app or by an agent. No tree request with test values was ever sent, and since #205 the app makes none.
- **By agents, without Gemini:** the scratch walks named above, the two browser try-outs, PR #193's scratch runs of the report steps, and the app's tests, which the merge gate of PR #193 records as passing (2192). What those tests cover on this path is the list above.

### Whose decisions

Janaka asked for a Gemini-written tree, for possible causes in the output and for reports, then for no screening questions before Gemini's on a typed problem (#203) and for the report question last (#205), and accepted three things in words. That the tree takes any health problem, and that fever and cough run from one too, is the orchestrating agent session's reading of his words ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)). Everything else here is an agent session's decision: the switch and its default, the danger check first, the fall-back, the two-answer rule, the floor, the tree request's model, every limit and rule of the safety check and the evaluator, the prompts' words, and how the report is asked for and used (the values screen, and that no rule reads a value; until #205 also where its question came, the second tree request, and what the patient was told when confirmed values could not be used). He has said yes to none of these and can overrule each. So are two choices in how #203 was done: that it covers only a problem with no table, not the fever and cough danger check; and that the answers the reading took from the opening words are not carried into the check (passing only the answered screening questions would carry them, since the evaluator skips an answered question; it was not done to keep the change small on the last day). #212 then extended #203 to fever and cough at his request ("Does this cough and fever hard code? make it dynamic as well", 9 Dec 2026, in the Claude Code session that keeps the browser try-out). How it was done there, keeping the danger check as a reader of the answers taken from the patient's words that asks nothing, and putting every applicable warning sign of the hard-coded table on the card, is that session's choice under the same standing instruction. A third, that leaving the wait for the tree with test values went on to the first table's first question, went with that tree in #205. And so is one choice in how #205 was done: that the confirmed values go on the summary for the doctor and into no request. The Claude Code session that keeps the browser try-out made it under his standing instruction to take the recommended option without asking, typed on 5 Dec 2026 in a Claude Code session running the build ("use always the recommended option. dont ask from me. use recommended one"); he was not asked about it. Its consequence: Gemini's questions no longer take the patient's test values into account, and "Asks for reports as well. use them for diagnosis if any" (#163) is met only by showing the values to the doctor.

What the record says he was told, item by item, in its own words:

- **The switch's default** (off in the submitted app): "He said nothing, after being told the default applies unless he says otherwise" ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)).
- **The floor:** "He was told and did not object" ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)).
- **The model for the tree request, and fever and cough running from a Gemini-written tree:** "He has not answered on those" ([#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163)).
- **Which causes a card names when no answer supports one** ([#188](https://github.com/JanakaSandaruwan/suwa-maga/issues/188)): the merge gate of PR #190 records "he has not spoken on it".
- **How the report is asked for and used:** the merge decision of PR #193 records, under "What he has not said", "Nothing on where the report question comes, on the values screen, on what happens when the values cannot be used". He has since said where the question comes (#205, below). What he did accept for the report, both for the demo and both on [#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163): that a name inside the frame reaches Gemini, and that the 1990 button is hidden while the phone's camera is open.
- **No screening questions before Gemini's for a problem with no table** ([#203](https://github.com/JanakaSandaruwan/suwa-maga/issues/203)): his decision, typed on 9 Dec 2026: "Remove asking safety questions. no need to ask them".
- **No hard-coded question before Gemini's for fever and cough** ([#212](https://github.com/JanakaSandaruwan/suwa-maga/issues/212)): his request, typed on 9 Dec 2026 in the Claude Code session that keeps the browser try-out: "Does this cough and fever hard code? make it dynamic as well". That it means no hard-coded question first is that session's reading of his words. How it was done (the danger check kept as a reader that asks nothing, every applicable hard-coded warning sign on the card, and "Stop and go back" on a first-step wait going home) is that session's choice, made under his standing instruction to take the recommended option.
- **The report question last** ([#205](https://github.com/JanakaSandaruwan/suwa-maga/issues/205)): his decision, typed on 9 Dec 2026 in the Claude Code session that keeps the browser try-out: "ask test report as last question". Where the values then go (the summary for the doctor, and no request) was not put to him.
- **The rest** (the danger check first, the fall-back, the two-answer rule, the other rules of the safety check and the evaluator, the prompts' words): no record shows it was put to him.

His words, where each is recorded, and the full list are in [requirements-and-ux.md](requirements-and-ux.md), the notes on the `AI_TREE` switch.

## Deployment

M1 has nothing of its own running in the cloud. Google runs Firebase Auth, App Check, Firebase AI Logic and Gemini; the team configures them once and ships the app to phones.

```mermaid
flowchart TB
  subgraph GH["GitHub: suwa-maga repo"]
    CODE["app/ · content/ · tools/"]
  end

  subgraph Build["Team machines"]
    LAPTOP["Any laptop<br/>Flutter, Android SDK"]
    MAC["Mac<br/>Flutter, Xcode"]
  end

  subgraph GCP["One Google Cloud project, Firebase turned on"]
    CB["Cloud Build trigger<br/>content checks + Dart tests"]
    DIST["Firebase App Distribution<br/>Android test builds"]
    AUTH["Firebase Auth<br/>phone · Google"]
    AC["App Check<br/>enforced on AI Logic"]
    FAL["Firebase AI Logic"]
    VAI["Vertex AI<br/>Gemini Flash-Lite<br/>and, behind AI_TREE, Gemini Flash"]
  end

  subgraph Phones["Test and demo phones"]
    AND["Android phone"]
    IOS["iPhone"]
  end

  CODE -->|"every push"| CB
  CODE --> LAPTOP
  CODE --> MAC
  LAPTOP -->|"tools/bundle, then APK"| DIST
  DIST --> AND
  MAC -->|"tools/bundle, then install from Xcode"| IOS
  AND & IOS -->|"sign in"| AUTH
  AND & IOS -->|"Gemini calls with App Check token"| FAL
  AC -.-> FAL
  FAL --> VAI
```

The diagram and the table show the design. Today (8 Dec 2026) the app has only the App Check debug provider and enforcement is off, so App Check does not yet keep anyone else off the Gemini route ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4); see One-time setup). The Cloud Build trigger is not connected either, so no push runs the checks today; connecting it is left on #4, for a person.

| Component | Runs on | How it gets there | Location |
| --- | --- | --- | --- |
| Flutter app, Android | Team and demo Android phones | `flutter build apk`, shared through Firebase App Distribution, or USB | — |
| Flutter app, iPhone | The demo iPhone | Installed from Xcode with a free Apple ID; reinstall every 7 days | — |
| Content bundle | Inside the app | `tools/bundle` writes `app/assets/content.json` before each build | — |
| Firebase config files | Each machine that builds the app, git-ignored | Downloaded from the Firebase console by a teammate with access to the project; never committed (see One-time setup) | — |
| Firebase Auth | Google-managed | Firebase console: Phone and Google providers on, SHA fingerprints added, test phone numbers set | Chosen by Google |
| App Check | Google-managed | Play Integrity registered for Android; debug tokens for team phones; App Attest once there is a paid Apple account; enforcement on for Firebase AI Logic. Today (8 Dec 2026): the debug provider only, on both platforms, and enforcement off ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)) | Chosen by Google |
| Firebase AI Logic and Gemini | Google-managed, on Vertex AI | Firebase console: Firebase AI Logic on, with the Vertex AI Gemini API | `global`, set in the app (`vertexLocation`). Google gives no guarantee of where a request is processed: a patient's words may be processed in any Google Cloud location. Both models the app names, `gemini-3.5-flash-lite` and, behind `AI_TREE`, `gemini-3.8-flash`, are called there. Google's pages do not list `gemini-3.5-flash-lite` pay-as-you-go at `asia-south1` (Mumbai); a test call to it there answered on 8 Dec 2026 ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)), which does not show where the text was processed and changes nothing about `global` (see The Gemini call) |
| Checks | Cloud Build | A trigger on the GitHub repo runs the content checks and Dart tests on every push. Today the trigger is not connected ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)), so no push runs them | — |

**One-time setup:**
1. Create the Google Cloud project, turn on Firebase, attach billing (Blaze plan) and set a budget alert.
2. Turn on Firebase AI Logic with the Vertex AI Gemini API.
3. Turn on the Phone and Google sign-in providers and add test phone numbers. Until Google sign-in is on and each machine's config files have been replaced, the plist is expected to have no client id, which nobody has confirmed, and an iPhone build whose plist has none has no Google sign-in: a tap on Google shows the "not working right now" message and the app keeps running, which is shown by unit tests and not on a phone (see "Google sign-in on an iPhone build" below).
4. Register the Android and iOS apps in the Firebase project. Each machine that builds the app then gets the two config files, `google-services.json` and `GoogleService-Info.plist` (see below). Do not run `flutterfire configure` in the repo. Besides the two config files it writes `app/lib/firebase_options.dart` (the API keys) and `app/firebase.json` (the project id and the app ids), neither of which the app uses. `app/.gitignore` ignores both so that they cannot be staged by accident; delete them if they appear.
5. Set up App Check. Today (8 Dec 2026) the app uses the debug provider on both platforms and in every build mode, release included; it has no Play Integrity or App Attest provider yet ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)). So for now: register one debug token for each of the two apps in the console, and build with it (see "App Check debug tokens" below). Turn on enforcement for Firebase AI Logic only once calls work from such a build. From then on only a build made with a registered token can call Gemini; in any other build every typed or spoken answer falls back to tapping. Play Integrity for Android and App Attest for iPhone still have to be added to the app, before it goes to anyone outside the team.
6. In the Cloud console, restrict the Firebase API key to the APIs the app uses.
7. Connect the GitHub repo to a Cloud Build trigger.

**The Firebase config is not in the repo.** `google-services.json` and `GoogleService-Info.plist` hold the project's API keys and identify the project. No API key is committed (Janaka, 8 Dec 2026: "dont commit keys", [#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)), so both files are git-ignored and each machine supplies its own copy. Nothing else that identifies the project is written in the repo either, for now: that part is an agent session's cautious choice on 8 Dec 2026, recorded on #4, and a person can relax it.

- **Getting them.** In the Firebase console, under Project settings, General, Your apps, download each app's config file. That needs access to the Firebase project, which a project owner gives. Put them at `app/android/app/google-services.json` and `app/ios/Runner/GoogleService-Info.plist`, and build as usual. The Android build applies the Google services plugin only when its file is there. The Xcode build copies the plist into the app and registers the URL schemes that sign-in comes back to the app through, which it reads from the plist (`app/ios/firebase_config.sh`), so no project value is written in `Info.plist`.
- **Getting them again.** The files change when Google sign-in is turned on in the console and when a SHA fingerprint is added. A machine then needs the two new files and nothing else.
- **Google sign-in on an iPhone build.** It works only once a person has turned Google sign-in on in the Firebase console and the machine's plist has been replaced. Until then a build that has the config opens on the sign-in screen, the screen still offers Google, and with a plist that has no client id a tap on it shows "Sign-in is not working right now. Please try again later." while the app keeps running, and the 1990 button with it: the app looks for the client id before it calls the Google SDK ([#142](https://github.com/JanakaSandaruwan/suwa-maga/issues/142), PR [#151](https://github.com/JanakaSandaruwan/suwa-maga/pull/151)). That is shown by unit tests, not on a phone. Sign in by mobile number until then. What the app keeps away from is read from the plugin's and the SDK's sources and has never been run: asked to sign in with no client id, or with one whose URL scheme the app has not registered, the SDK raises an exception that nothing in the app can catch, and the app ends. That scheme is the client id with its dot-separated parts in reverse order, in lower case. The build step (`app/ios/firebase_config.sh`) works it out from the plist's `CLIENT_ID` the way the SDK does and registers it, and stops the build when the plist's `REVERSED_CLIENT_ID` is not that scheme, so that no build that succeeds has a client id in the app without its scheme ([#150](https://github.com/JanakaSandaruwan/suwa-maga/issues/150)). That is shown by running the build step on made-up plists on a Mac (`sh app/ios/firebase_config_test.sh`; CI runs on Linux and cannot run it), not by a build of the app and not on a phone. While the plist has no `CLIENT_ID`, the build step prints a warning that says the build has no Google sign-in; Xcode shows it, and the plain output of `flutter build ios` does not. None of this has been run on an iPhone or a simulator (8 Dec 2026), with a client id or without, so before an iPhone build is used for a demo or handed to anyone, tap Google on that build once: expect the account picker when the plist has a client id and the "not working right now" message when it has none, with the app still running either way. On Android the same tap is expected to give an error the app already handles (also read, not run).
- **Without them** `flutter analyze` and `flutter test` pass, as `cloudbuild.yaml` will run them once the trigger is connected, and the app is meant to build and run all the same, with Firebase not started: no sign-in and no typed or spoken answers, while the 1990 button, the emergency card, the tips and button-only assessments work (E1, E2, Q3). Checked so far (8 Dec 2026): the unit tests of `bootstrap.dart`, and an iPhone simulator build, which succeeds with and without the plist. Not checked: the app has not been started either way on a phone or a simulator, and no Android build has run, because the machine this was written on has no simulator runtime and no Android SDK. Both are still part of #4.
- **App Check debug tokens** are not in the repo either; a project owner has them. Today the app uses the debug provider on both platforms and in every build mode, release included, and has no Play Integrity or App Attest provider. So once enforcement is on (step 5), only a build made with a registered token can call Gemini.
  - Pass the one for the platform when building or running: `--dart-define=APP_CHECK_DEBUG_TOKEN_ANDROID=<token>` or `--dart-define=APP_CHECK_DEBUG_TOKEN_IOS=<token>`.
  - Or keep both under those names in `.env.firebase-dev` at the repo root and name that file: from `app/`, `--dart-define-from-file=../.env.firebase-dev`. The root `.gitignore` ignores it with its `.env.*` rule; `git check-ignore -v .env.firebase-dev` shows the rule. Every line of that file becomes a define of the build, though the app reads only these two names.
  - Do not put a token in `.vscode/launch.json`, in a JSON file under `app/`, or in any other file git does not ignore.
  - A build made from a file that holds both tokens carries both, whichever platform it is for.
  - A build made with a token stays inside the team: whoever has the app can read the token out of it.
- **Never paste** a config file, a key or a token into an issue, a PR, a commit message or a log. Read a run log or a verbose build log before pasting it anywhere: it can name the project, the app and a token. A `--dart-define` value is in a verbose build log, base64-encoded, under `DART_DEFINES`, and an iPhone build that was given no token prints the one the Firebase SDK made for itself when the app starts.

What stops others from using the project is App Check enforcement and the API key restriction (steps 5 and 6). Neither is on yet (8 Dec 2026). Both have to be on, and every commit scanned for a key, before the repo is made public ([#22](https://github.com/JanakaSandaruwan/suwa-maga/issues/22)).

M1 runs in one project. Before any real patient uses the app (M2), split it into separate development and production projects.

## Repository layout

```
app/        Flutter app (android/ and ios/ folders inside)
content/    clinical source of truth: red flags, differential tables, vocabulary, tips, directory, scenarios
tools/      content validator and bundler; Gemini extraction eval
cloudbuild.yaml   the checks for every push (the Cloud Build trigger is not connected yet, #4)
docs/       requirements, architecture, M2 designs, AI tool log
design/     UI design
```

## How the acceptance criteria get checked

| Criterion | Check |
| --- | --- |
| Red-flag scenarios at 100% | Dart unit tests run every red-flag scenario through the matcher |
| No output names a condition outside the possible-causes line | Model returns ids only; the names come only from the content (the table's labels and the presentation's other common causes); engine, card builder and outcome screen tests check the line never shows fewer than two different names and never reaches the emergency card, an emergency-band card or the not-covered card; `app/test/engine/content_tables_test.dart` checks the same on every card the buttons can reach in the real tables, and the scenario harness on every scenario's card; the bundler scans every other card string |
| Zero doses, medicines, diet or fluid advice | Same bundler scan |
| Routing agrees with the expected band on ≥90% | Engine test against each scenario's expected band, taken from the cited source |
| Same answers, same questions and card | Engine test runs every scenario twice and compares each question asked and the card |
| No must-not-miss cause dropped without rule-out evidence | Engine test traces every must-not-miss cause that applies to the person's age band and sex, and is dropped, to an evidence row that rules it out |
| Romanised and code-mixed input passes at the same rate | `tools/eval` sends each scenario to Gemini on Vertex AI with the app's prompt and schema, and compares the question ids and answers it returns. No temperature is sent, so one run is a sample (see The Gemini call) |
| No identifiers reach the model | Unit test on the request builder and the header allowlist, and one captured request |
| Sign-in works and the profile saves and reloads | Phone sign-in on a real number and Google sign-in, each on a real Android phone and a real iPhone |
| Emergency card and 1990 work offline | Airplane-mode run on a real Android phone and a real iPhone |
| Sinhala and Tamil render correctly | Bundled Noto fonts, checked on a real Android phone and a real iPhone |
| Repo opens logged out | Make the repo public before submitting |

Every check in this table is of the app with the `AI_TREE` switch off. Behind the switch, "Model returns ids only" and "the names come only from the content" do not hold, and the same answers do not always give the same card. No scenario runs a Gemini-written table. Tests cover the safety check on a reply, the conversion and the tree request, and nothing tests the evaluator, the flow with a tree, the card of a tree, the report question and values screen, or the report request ([#175](https://github.com/JanakaSandaruwan/suwa-maga/issues/175); [What tests cover on this path](#what-tests-cover-on-this-path)). The tests of the tree request check one that holds the problem, language, age band and sex. They have no case for `known`, for `test_values` or for a report request, which were built without new tests (PR #181; #175).

## Build tooling and bonus points

- Build in Google Antigravity and keep a screenshot of the project in it (+5).
- The Gemini credits could be claimed from the team dashboard once a day from 1 to 7 Dec (+5). That window is over; the proof is of a claim made then.
- Log every AI tool as it's used (V4): in each PR's description, and in `docs/ai-tools/` for work outside a PR.
- Use Firebase test phone numbers while developing: real SMS messages are billed and rate-limited. Do one real-number sign-in for the acceptance check.

## M2 seams

Not built in M1. M1 only keeps room for them.

- **Swappable auth (A7):** sign-in sits behind an `AuthService` interface, so SLUDI can replace Firebase Auth.
- **One account, both sign-ins:** link a phone number and a Google account to the same user.
- **App Store release:** Apple generally requires Sign in with Apple when an app offers Google sign-in.
- **Remote content:** the app fetches a newer bundle when one exists.
- **Clinic alerts (S1–S8, W1–W6):** designed in [m2-clinic-alerts.md](m2-clinic-alerts.md): a staff web app, a Cloud Run alerts service, Firestore, Firebase Cloud Messaging topics, an SMS gateway and fixed pre-translated templates.
- **Anonymous path (N1–N7):** the same engine with no sign-in and nothing written to the phone.
- **Model-suggested next question (T5):** Gemini may suggest the next question from the fixed bank, or "none". The engine checks the suggestion against its own rules and can refuse it, so T3 and T4 still hold.
- **Authoring view (T6):** a screen where the clinician drafts a differential table with Gemini and signs it off, built on the M1 drafting script.
- **Clinician sign-off (T7):** before any real patient use, a clinician signs off all clinical content: red flags, pathways, vocabulary, the not-covered card and tips. `reviewed_by` then names them. That covers the names in the possible-causes line, which is on in the M1 prototype without that sign-off (D9, 8 Dec 2026).
- **What the `AI_TREE` switch is not:** it is neither T5 nor T6. T5 lets Gemini suggest from a fixed bank that code checks, and T6 has a clinician sign a drafted table off before it ships. Behind the switch, Gemini writes the table at the moment of the check and nobody reads it before the patient does. For anything past the prototype, T7's sign-off would have to cover the prompts and the path itself.
- **In-country model:** MedGemma behind the same request builder, through a Cloud Run endpoint.
- **Live voice:** Gemini Live API through Firebase AI Logic, for a spoken conversation instead of clip uploads.

## Decisions

- **C9 (5 Dec 2026):** the two M1 presentations are fever (`fever`) and cough or breathing difficulty (`cough_breathing`). Both are on the designed home screen, and the design's sample flow is a fever. Their tables are `content/pathways/fever.yaml` (T06) and `content/pathways/cough_breathing.yaml` (T07).
- **F4, Colombo and nearest first (9 Dec 2026, [#215](https://github.com/JanakaSandaruwan/suwa-maga/issues/215)):** Janaka typed "Add hospitals in colombo" and "Yes, add it", to "Do you want "Where to go" sorted by the phone's location?".
  - **Colombo.** `content/directory/colombo.csv`: 8 example listings at 7 public hospitals.
  - **Coordinates.** Every row of both files has `lat` and `lng`. They come from OpenStreetMap: the hospital's point for Teaching Hospital Anuradhapura, Padaviya, Mihintale and every Colombo hospital, and the town's centre for the other Anuradhapura places. Rounded to 3 decimals, and not checked on the ground. The bundler takes both or neither, inside Sri Lanka.
  - **Nearest first.** `app/lib/features/directory/nearest.dart` holds the phone's position in memory and sorts places by straight-line distance. It is used by "where to go" on an outcome card, the emergency card's list and the directory screen. Places with no coordinates come last, and with no position the order is the files'.
  - **Asking.** Only on a tap of "Show the nearest first", on "where to go" and the directory screen. Not on the emergency card, where the phone's prompt would cover the 1990 button; there the three nearest emergency units are listed once a position is known. If the phone allowed it before, the position is read without asking, at start and each time a list is shown, and one older than ten minutes is dropped. Nothing waits for it. The distance is a straight line; for six Anuradhapura places it is to the town's centre.
  - **Privacy.** No store holds the position, and no request carries it (P4, X1).
  - **Whose choices.** Which hospitals, the coordinates and the asking are the agent session's choices.
- **F4 (5 Dec 2026):** the directory covers Anuradhapura district, where the design's facility rows are and the province the requirements' figures describe: `content/directory/anuradhapura.csv` (T16).
- **A1/A2 (5 Dec 2026):** sign-in is Firebase Auth, by phone number (a number and a one-time code) or by Google account. No NIC, address or email is collected, and the app never reads, stores, shows or sends the Google account's email. That covers the app's own code and stores: Firebase Auth's user record and the sign-in SDKs on the phone still hold the email (see Sign-in). Sign-in is built in `app/lib/auth/` (T12).
- **T2, T7, D10 (6 Dec 2026, [#76](https://github.com/JanakaSandaruwan/suwa-maga/issues/76)):** Janaka: "clinician sign wont need this is a prototype". The clinical content is drafted from cited public sources and not clinically reviewed. `reviewed_by` stays required and reads `Not clinically reviewed: M1 prototype, drafted from <source>`, so an empty one still fails the build (T2). One agent review checks each content change against its source. A clinician signs all of it off before any real patient use (T7, M2). Every screen that gives health advice says a doctor has not checked it; neither the emergency card nor an outcome card in the emergency band does, so nothing casts doubt on "go now" (D10, built in T37). D9 was left as it was that day, so the possible-causes line stayed off until 8 Dec (next). L5 stays M1 and open: the si and ta in the clinical content are agent drafts until a native speaker checks them ([#50](https://github.com/JanakaSandaruwan/suwa-maga/issues/50)).
- **D9 (8 Dec 2026, [#158](https://github.com/JanakaSandaruwan/suwa-maga/issues/158)):** the possible-causes line is on in both M1 presentations with no clinician's sign-off, from Janaka's decisions, quoted with where each was typed in the dated note under D9 in `requirements-and-ux.md`. D3 does not change: two or three different names, never one, behind the tap, with the disclaimer, never on the emergency card, an emergency-band card or the not-covered card, and never in the summary for the doctor. The names are an agent's drafts from the sources each pathway cites; a clinician signs the line off before any real patient use (T7, M2). How the names are chosen is the orchestrating agent session's design, which a person can reverse: one name for each disease, shared by that disease's causes, and the presentation's other common causes after the table's names (The possible-causes line, above). The fever table lists one other common cause and the cough table none; the question that leaves open is below.
- **The `AI_TREE` switch (8 and 9 Dec 2026, [#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161), [#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163), [#176](https://github.com/JanakaSandaruwan/suwa-maga/issues/176)):** Janaka, typed in the orchestrating session on 8 Dec 2026: "Still the hard coded one are there right? I want to gemini AI based dynamic tree". From that and his other words of that day, quoted with where each was typed in the notes on the switch in `requirements-and-ux.md`, a second path was built in which Gemini writes the questions and possible causes of a check and can read a report photo (Behind the `AI_TREE` switch, above). D3 does not change. That it sits behind a switch that is off by default, every safety rule on it (the danger check first, the fall-back, the two-answer rule, the floor), and how the report is used (PR #193; since [#205](https://github.com/JanakaSandaruwan/suwa-maga/issues/205), its values on the summary for the doctor and in no request) are agent sessions' decisions and not a person's. Where the report question comes is his since 9 Dec 2026: "ask test report as last question" (#205). So is that fever and cough ask no hard-coded question before Gemini's (#212): "Does this cough and fever hard code? make it dynamic as well".

## Open questions

- Whether Gemini handles spoken Sinhala well enough (L8): test it on day one, because the fallback changes the demo.
- The `AI_TREE` switch, for Janaka: whether it is on in the submitted build. It is off by default and stays off unless he has tried a build with it on, on a phone, and says so. What has to be true first is in `docs/submission/checklist.md`.
- The `AI_TREE` path, for Janaka, who has said yes to none of these: whether fever and cough keep the fall-back to the hard-coded table and the danger check on the answers taken from the patient's words (#212), and the two-answer emergency rule, neither of which any record shows was put to him; the "see a doctor today" floor, which makes every card from a tree at least that urgent, of which he "was told and did not object" ([#161](https://github.com/JanakaSandaruwan/suwa-maga/issues/161)); the tree request's model ([#174](https://github.com/JanakaSandaruwan/suwa-maga/issues/174)), on which he "has not answered" ([#163](https://github.com/JanakaSandaruwan/suwa-maga/issues/163)); and how the report is used: the values screen, on which the merge decision of PR #193 records that he has said nothing, and where the confirmed values go, the summary for the doctor and no request, which an agent session chose with #205 without asking him, so that Gemini's questions no longer take them into account. Where the question comes is his own choice (#205). His two acceptances for the report were for the demo; whether they hold past it is his to say.
- D9, for Janaka: whether a name from outside the table (an other common cause) may ever stand beside one serious name on the cough card. On the fever card "A viral fever, such as flu" already stands beside dengue alone. The cough table lists none until he answers (The possible-causes line, above; PR [#172](https://github.com/JanakaSandaruwan/suwa-maga/pull/172)).
