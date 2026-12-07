# Demo video: shot list (draft)

> **A draft for a person to edit, not the final script.** Written on 8 Dec 2026 from `main` at commit `2863cdd`, and brought up to `main` at commit `fac76a6` the same day, after PR #125 and PR #126. The repo's notes give the limit as **3 minutes or less**; each of the two recordings below adds up to 3:00, so cut rather than add. A line that depends on work not finished on `fac76a6` ends with `[confirm before submitting]`. A shot that needs the Gemini call or sign-in is marked `[needs T03]`: it cannot be recorded until the Firebase setup in #4 is done.

## What the video has to say plainly

These three statements are in the write-up, and the video must say them too (#22). They are in shot 1 and shot 9.

1. **The clinical content is an unreviewed prototype.** An AI agent drafted it from cited public sources. No doctor has checked it (T36, D10).
2. **The Sinhala and Tamil are not checked by a native speaker.** All of it is an AI agent's draft: the questions, answers, tips and directory, and, since PR #126, the app's own buttons, headings and notices, the emergency card and the urgency lines among them. No native speaker and no clinician has read any of it, so L5 and L6 are not met (#50, #21). `[confirm before submitting]`
3. **The hospital listings are examples.** Every directory row is marked synthetic: the names are real, the clinic days, hours and services are not.

## Two recordings: make one of them

The app opens differently once Firebase is set up, so one script cannot serve both cases. Decide which recording you are making before anything else (checklist, "The decision that shapes the rest").

| | Recording A | Recording B |
| --- | --- | --- |
| When | Firebase is not set up. This is `main` at `fac76a6`. | #4 is done and merged, and sign-in and one typed answer have been tried on the recording phone. `[confirm before submitting]` |
| First open | Language, profile, home: shot 2A | Language, sign-in, profile, home: shot 2B |
| The Gemini call | Not connected. Shot 8A shows what the app does then. | Shot 8B shows one typed answer being read. |
| Shots | 1, 2A, 3, 4, 5, 6, 7, 8A, 9 | 1, 2B, 3, 4, 5, 6, 7, 8B, 9 |
| Needs | A build of `main` and a phone | `[needs T03]`, the network for shots 2B and 8B, and a Firebase test phone number |

**Do not cut shot 2A together with shot 8B.** Once Firebase is started, a first open asks for sign-in before the profile (`Onboarding.onPhone` in `app/lib/features/onboarding/onboarding.dart`; tests "a first open goes language, sign-in, profile, home; the next launch opens home" and "a first open before Firebase starts (T03) goes language, profile, home: never a sign-in that can only fail" in `app/test/features/onboarding/redirect_test.dart`). A video with a first open that has no sign-in and a Gemini call that works would show two different builds as one app.

## What the shots rest on

Shots 1 to 7, 8A and 9 follow paths that the automated tests run on `main` with no network and no Firebase (`app/test/scenarios/`, `app/test/flow/`). Shot 2B's path is tested with a stand-in for Firebase, and shot 8B's with a stand-in for Gemini; no record shows either tried against the real service. All of these tests run on a laptop. **No record shows the app running on a phone** (#20), so try each shot on the recording phone before the camera is on. `[confirm before submitting]`

## Before recording

1. Go through every `[confirm before submitting]` in this file first. Several decide what can be recorded.
2. Build the content, then the app: `cd tools/bundle && flutter pub get && dart run bin/bundle.dart`, then `cd app && flutter build apk`. No PR records an Android build yet (#4). `[confirm before submitting]`
3. Install it fresh, so the first open shows the language screen.
4. Record the nine shots in **English**: the shot list quotes the English strings, and the voice-over is English. The interface can now be shown in Sinhala or Tamil too, as a swap-in shot (below). With either chosen, the questions and the buttons, headings and notices around them all change language. Every word of that is an agent draft that no native speaker has read (#50). Nobody has seen it on a phone, and no test draws the profile screen, the recording row or sign-in in Sinhala or Tamil at phone width (PR #126). So look at each Sinhala or Tamil screen you mean to show, on the recording phone, before the camera is on: a title or a button may be cut off. `[confirm before submitting]`
5. Have a profile ready to type: any name, a year of birth that makes an adult (for example 1987), male. This matches the test scenario shot 3 follows.
6. Run every shot once, start to finish. The acceptance list asks that the scenes run "without a retake caused by a bug".
7. **Do not place a call to 1990.** It is the real ambulance line. Show the dialler with the number on it, then cancel.
8. Recording B only: set a Firebase test phone number in the console, in the form the sign-in screen accepts (a Sri Lankan mobile number; comment of 5 Dec on #4 from T12), and use it on camera. No real phone number should be on screen. `docs/architecture.md` says to use test numbers while developing, because real SMS messages are billed.
9. Recording B only: copy the sentence for shot 8B to the phone's clipboard, so it is pasted, not typed, on camera.

## Shot list

The voice-over pace is about 35 words for every 15 seconds. Where the two recordings give a shot different lengths, the "Say" cell fits the shorter one.

| # | Recording A | Recording B | Show | Say | Needs |
| --- | --- | --- | --- | --- | --- |
| 1 | 0:00 to 0:15 | 0:00 to 0:15 | A title card: "Suwa Maga. A prototype. A doctor has not checked its advice. Sinhala and Tamil are unchecked drafts. Hospital listings are examples." | "Suwa Maga helps someone who feels unwell decide how soon to be seen and where to go. This is a prototype. No doctor has checked its advice yet, and it is not for real patients." | Nothing |
| 2A | 0:15 to 0:35 | not used | First open. The language screen: "Choose your language" in Sinhala, Tamil and English, and three buttons, each in its own script. Tap English. The profile: name, year of birth, sex. Point at "Your name and year of birth stay on this phone." Then the first screen: "How do you feel today?", with "Call 1990 now" above it. | "You pick a language. You give a name, a year of birth and your sex once. The name and the year stay on the phone. Then the app asks a question. It never opens on an empty chat box." | Nothing. This is the first open only while Firebase is not set up. Do not say the sex stays on the phone: it goes with a typed answer, as an age band does (write-up, section 7). If the recording is on an iPhone, say "The app sends the name and the year nowhere": the phone's own backup can still copy them (#122). |
| 2B | not used | 0:15 to 0:45 | First open, with the network on. The language screen: "Choose your language" in Sinhala, Tamil and English, and three buttons, each in its own script. Tap English. The sign-in screen: "Sign in once. You will not be asked again on this phone." Type the test number, tap "Send code", type the test code, tap "Sign in". The profile: name, year of birth, sex. Point at "Your name and year of birth stay on this phone." Then the first screen: "How do you feel today?", with "Call 1990 now" above it. | "You pick a language. You sign in once, with a mobile number or a Google account. Then you give a name, a year of birth and your sex. The name and the year stay on the phone. Then the app asks a question." | `[needs T03]`. Sign-in is tested with a stand-in only; no record shows it tried against Firebase. Try it on the recording phone first, and show only what it did. The notes on shot 2A about the sex and about an iPhone apply here too. `[confirm before submitting]` |
| 3 | 0:35 to 1:15 | 0:45 to 1:20 | **Turn on airplane mode, in view.** Tap "Fever". Answer with buttons: "No" to the first eight questions, "Less than 4 hours ago", "More than 7 days", "No", "No". That is 12 screens. The 1990 button stays in the top bar on each one. Speed this part up in the edit and put the speed on screen, for example "2x". | "The network is off. Every question has buttons. The first ones look for danger signs. Then the app picks each next question from a table, by code. The same answers always give the same questions." | Nothing. Path: scenario `fever_buttons_over_7_days_today` in `content/scenarios/fever/buttons.yaml`. |
| 4 | 1:15 to 1:30 | 1:20 to 1:35 | "This is what I understood": every answer, played back. Tap one line: its answers open, with "Cancel". Tap "Cancel". Point at "I will not name an illness." Tap "Yes, that is right". | "Before any result, it shows what it understood, and you can fix a line. It says it will not name an illness." | Nothing |
| 5 | 1:30 to 1:55 | 1:35 to 1:55 | The outcome card. "Get seen today", as words with an icon. Where to go: stop on the label "Example listing: these details are not real". What to bring. The warning signs. The notice "This is a test version. A doctor has not checked this advice yet." Recording A only: tap "Show this to the doctor". | "The card says how soon, where, what to bring and when to go to the emergency unit instead. The hospital details are examples, and the card says so. It also says a doctor has not checked this advice." | Nothing |
| 6 | 1:55 to 2:20 | 1:55 to 2:20 | Still in airplane mode. Tap "Back to the first screen". Tap "Something else". Type: "I can't catch my breath even sitting down". Tap the send button. The emergency card shows with no question asked: "Go to hospital now", the reason ("You told us about breathing that is very hard or noisy."), "Call 1990 now", the emergency units, "This screen works without internet". Tap the 1990 button, show the dialler, cancel. | "Danger signs are checked by code, on the words you type, before any AI is called. So the emergency card and the 1990 button work with no network. The AI never decides what is an emergency." | Nothing. Sentence: scenario `redflag_breathing_very_hard_en_catch_breath` in `content/scenarios/redflags/redflags.yaml`. No record shows the dialler opened from the app on a real phone (#20). `[confirm before submitting]` |
| 7 | 2:20 to 2:35 | 2:20 to 2:30 | "Back to the app", then "Health tips". Stop on one tip. Point at "Source:" and "Published". Scroll down to "A doctor has not checked these tips yet." | "The tips are fixed content, drafted by an AI agent from Ministry of Health material. Gemini does not write them." Recording A has time to add: "Each shows its source and its date." | Nothing. Choose the tip knowing what it says. Five of the 11 tips name an illness in their own title, summary or body: `fever_warning_signs`, `fever_rest_under_net`, `fever_farm_work`, `mosquito_breeding_places` and `cough_two_weeks`. Most source lines carry the title of a fact sheet, which names one too. This is general information and a citation, not something the app says about the patient; the voice-over should not read an illness name out as if it were. |
| 8A | 2:35 to 2:50 | not used | Stay in airplane mode. Go back to the first screen and tap "Fever". In the answer box type "The fever has gone on for ten days now" and tap the send button. The app answers: "I could not catch that just now. Please tap a choice, or type your answer." Then show `app/lib/gemini/response_schema.dart` for a few seconds. | "The Gemini call is built and tested, and it is not connected yet. When it fails, the app asks you to tap instead, and nothing from the failed call is used." | Nothing. Sentence: scenario `fever_typed_en_ten_days` in `content/scenarios/fever/typed.yaml`, which expects `red_flag: none`. Do not fake the call, and do not cut the failure message out. `[confirm before submitting]` |
| 8B | not used | 2:30 to 2:50 | **Airplane mode off.** Go back to the first screen and tap "Fever". Paste into the answer box: "The fever started this morning. My breathing is fine, there is no bleeding, I am not throwing up, and I passed urine an hour ago." Tap the send button. "Reading your answer, please wait" shows, and then the app moves on to a question the sentence did not answer. If the time allows, speed through the remaining buttons to "This is what I understood", which lists the answers Gemini filled. | "This is Gemini's one job. It maps a sentence onto answers the app already knows, several at once. It returns only ids from a fixed list, never words you read. With the sentence go an age band and your sex, never your name or number." | `[needs T03]`. Sentence: scenario `fever_typed_en_several_answers_soon` in `content/scenarios/fever/typed.yaml`. In the tests a stand-in returns five answers for it; no record shows what Gemini returns. Try it, and say only what it did: if it fills fewer answers, say "several" only if that is still true. `[confirm before submitting]` |
| 9 | 2:50 to 3:00 | 2:50 to 3:00 | A closing card with the three statements above, and the repo link. | "It is a prototype: unreviewed content, draft Sinhala and Tamil, example listings. Next: a clinician's sign-off and human translation." | The repo link must open logged out (#22). `[confirm before submitting]` |

Recording B is 5 seconds shorter than A in each of shots 3, 5 and 7, to pay for the sign-in step and for the wait on the model. Shot 3 runs faster in the edit, shot 5 leaves out "Show this to the doctor", and shot 7 uses the short line.

## If the Firebase setup is not done in time

Make recording A. The video then shows no Google AI call, and says so in shot 8A. The hackathon asks for a Google AI product at the core of a working prototype, so a person must decide whether to submit on that footing (checklist, "The decision that shapes the rest"). `[confirm before submitting]`

## Shots to swap in, if one above is cut

| Show | Say | Needs |
| --- | --- | --- |
| **Age changes the threshold (R5).** Make the patient 65 or over: install fresh and type an earlier year of birth, or open the profile from the "From your profile" line on the "This is what I understood" screen. Tap "Fever", then "Yes, a bit harder than usual". The emergency card shows after one question. With an adult profile the same answer goes on to the next question. | "The danger rules are stricter for the very young and the old." | Nothing. Scenarios `fever_buttons_rf_breathing_bit_hard_65_plus` and `fever_buttons_adult_breathing_bit_hard_day1_today`. |
| **The app in Sinhala (or Tamil).** Tap the language button, choose සිංහල (or தமிழ்), and show the first screen and one question screen: the heading, the choices, the 1990 button and the question with its answers are all in that language. Keep a caption on screen for as long as a Sinhala or Tamil screen is in view: "Unchecked draft: not yet read by a native speaker." | "The whole screen changes language: the question, and the buttons around it. All of this Sinhala is an AI draft that no native speaker has checked yet." | Nothing, but look at these screens on the recording phone first: nobody has seen the drafts on a phone (#20). Say both sentences ("Tamil" for a Tamil screen), and keep the caption. It takes the place of a shot of the same length; it does not add time. `[confirm before submitting]` |
| **The directory.** On the outcome card tap "See other places". Show the rows, the "Example listing" label and "Last updated". | "One district, nine hospitals. The names are real; the details are examples until someone checks them." | Nothing. There are 10 listings: the teaching hospital has one for its OPD and one for its emergency unit. |
| **A red flag typed in Sinhala or Tamil.** Type a danger sign in your own words on the "Something else" screen. | "The same check runs in Sinhala, Tamil and romanised text." | Nothing, if it fires. The patterns are AI drafts (#50): try your wording first, and if it does not fire, do not use this shot. `[confirm before submitting]` |

## Do not show or claim

- **Sign-in,** except in recording B, after it has been tried on the recording phone.
- **A real phone number, a real name or a real Google account on screen.** Use the test number and a made-up name.
- **Voice.** It is off on `main`, it waits for #4, and no record shows spoken Sinhala tested (#12).
- **A Sinhala or Tamil screen as "translated", or without its caption.** An AI agent wrote the Sinhala and the Tamil, the app's own buttons and safety lines included, and no native speaker has checked any of it (#50, #21). Whenever such a screen is in view, the caption or the voice-over says it is an unchecked draft.
- **The possible-causes line.** It is off, because no clinician has signed it off (D9).
- **Clinic alerts, family profiles, the no-account path.** They are designed, not built. Say they are next; do not imply they work.
- **That the sex or the age stays on the phone.** The name and the year of birth do. The sex and an age band go with a typed answer.
- **Any accuracy figure for Gemini.** None exists (#117). If the test line `content/scenarios: routing 612 of 612 (100%)` is shown (the count at `fac76a6`; it moves as scenarios are added), say what it is: the app follows its drafted tables, with a stand-in for the AI, and no clinician set the expected results.
- **"A doctor reviewed", "clinically validated", "diagnoses".** None is true.
- **A named illness as what the patient has.** The app never does this, and the voice-over should not either.
- **A directory row without its "Example listing" label in view.**
