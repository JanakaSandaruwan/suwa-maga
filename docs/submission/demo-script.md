# Demo video: shot list (draft)

> **A draft for a person to edit, not the final script.** Written on 8 Dec 2026 from `main` at commit `7fc891c`. The repo's notes give the limit as **3 minutes or less**; this list adds up to 3:00, so cut rather than add. A line that depends on work not finished on that commit ends with `[confirm before submitting]`. A shot that needs the Gemini call is marked `[needs T03]`: it cannot be recorded until the Firebase setup in #4 is done.

## What the video has to say plainly

These three statements are in the write-up, and the video must say them too (#22). They are in shot 1 and shot 9.

1. **The clinical content is an unreviewed prototype.** An AI agent drafted it from cited public sources. No doctor has checked it (T36, D10).
2. **The Sinhala and Tamil are not checked by a native speaker.** The Sinhala and Tamil in the questions, answers, tips and directory are AI drafts (#50, L6). The app's own buttons and headings have no Sinhala or Tamil yet: they are still in English. `[confirm before submitting]`
3. **The hospital listings are examples.** Every directory row is marked synthetic: the names are real, the clinic days, hours and services are not.

## What the shots rest on

Every shot except shot 8 follows a path that the automated tests run on `main` with no network and no Firebase (`app/test/scenarios/`, `app/test/flow/`). Those tests run on a laptop. **Nobody has recorded running the app on a phone yet** (#20), so try each shot on the recording phone before the camera is on. `[confirm before submitting]`

## Before recording

1. Build the content, then the app: `cd tools/bundle && flutter pub get && dart run bin/bundle.dart`, then `cd app && flutter build apk`. The first Android build has not been made yet (#4). `[confirm before submitting]`
2. Install it fresh, so the first open shows the language screen.
3. Record in **English**. With Sinhala or Tamil chosen, the questions change language and the buttons around them stay English, until #50 is done. `[confirm before submitting]`
4. Have a profile ready to type: any name, a year of birth that makes an adult (for example 1987), male. This matches the test scenario shot 3 follows.
5. Run every shot once, start to finish. The acceptance list asks that the scenes run "without a retake caused by a bug".
6. **Do not place a call to 1990.** It is the real ambulance line. Show the dialler with the number on it, then cancel.

## Shot list

| # | Time | Show | Say (about 35 words for every 15 seconds) | Needs |
| --- | --- | --- | --- | --- |
| 1 | 0:00 to 0:15 | A title card: "Suwa Maga. A prototype. A doctor has not checked its advice. Sinhala and Tamil are unchecked drafts. Hospital listings are examples." | "Suwa Maga helps someone who feels unwell decide how soon to be seen and where to go. This is a prototype. No doctor has checked its advice yet, and it is not for real patients." | Nothing |
| 2 | 0:15 to 0:35 | First open. The language screen: three buttons, each in its own script. Tap English. The profile: name, year of birth, sex. Point at "Your name and year of birth stay on this phone." Then the first screen: "How do you feel today?", with "Call 1990 now" above it. | "You pick a language. You give a name, a year of birth and your sex once, and they stay on the phone. Then the app asks a question. It never opens on an empty chat box." | Nothing. Sign-in does not appear until #4 is done; do not describe it as working. `[confirm before submitting]` |
| 3 | 0:35 to 1:15 | **Turn on airplane mode, in view.** Tap "Fever". Answer with buttons: "No" to the first eight questions, "Less than 4 hours ago", "More than 7 days", "No", "No". That is 12 screens. The 1990 button stays in the top bar on each one. Speed this part up in the edit and put "2x" on screen. | "The network is off. Every question has buttons. The first ones look for danger signs. Then the app picks each next question from a table, by code. The same answers always give the same questions." | Nothing. Path: scenario `fever_buttons_over_7_days_today` in `content/scenarios/fever/buttons.yaml`. |
| 4 | 1:15 to 1:30 | "This is what I understood": every answer, played back. Tap one line: its answers open, with "Cancel". Tap "Cancel". Point at "I will not name an illness." Tap "Yes, that is right". | "Before any result, it shows what it understood, and you can fix a line. It says it will not name an illness." | Nothing |
| 5 | 1:30 to 1:55 | The outcome card. "Get seen today", as words with an icon. Where to go: stop on the label "Example listing: these details are not real". What to bring. The warning signs. The notice "This is a test version. A doctor has not checked this advice yet." Tap "Show this to the doctor". | "The card says how soon, where, what to bring and when to go to the emergency unit instead. The hospital details are examples, and the card says so. It also says a doctor has not checked this advice." | Nothing |
| 6 | 1:55 to 2:20 | Still in airplane mode. Back to the first screen. Tap "Something else". Type: "I can't catch my breath even sitting down". Tap the send button. The emergency card shows with no question asked: "Go to hospital now", the reason ("You told us about breathing that is very hard or noisy."), "Call 1990 now", the emergency units, "This screen works without internet". Tap the 1990 button, show the dialler, cancel. | "Danger signs are checked by code, on the words you type, before any AI is called. So the emergency card and the 1990 button work with no network. The AI never decides what is an emergency." | Nothing. Sentence: scenario `redflag_breathing_very_hard_en_catch_breath` in `content/scenarios/redflags/redflags.yaml`. Dialling on a real phone is untried (#20). `[confirm before submitting]` |
| 7 | 2:20 to 2:35 | "Back to the app", then "Health tips". Stop on one tip. Point at "Source:" and "Published". Scroll down to "A doctor has not checked these tips yet." | "The tips are fixed content inside the app. Gemini does not write them. An AI agent drafted them from Ministry of Health fact sheets, and each shows its source and date." | Nothing. A source line carries the title of a fact sheet, which names an illness. That is a citation, not something the app says about the patient. |
| 8 | 2:35 to 2:50 | **Airplane mode off.** Tap "Fever". In the answer box type: "The fever started this morning. My breathing is fine, there is no bleeding, I am not throwing up, and I passed urine an hour ago." Tap the send button. The app skips the questions that sentence answered. | "This is Gemini's one job. It maps a sentence onto answers the app already knows, several at once. It can return only ids from a fixed list. It never picks a question or writes what you read." | `[needs T03]`. Sentence: scenario `fever_typed_en_several_answers_soon` in `content/scenarios/fever/typed.yaml`. In the tests a stand-in returns those five answers; what Gemini really returns has never been tried. Try it and say only what it did. `[confirm before submitting]` |
| 9 | 2:50 to 3:00 | A closing card with the three statements above, and the repo link. | "It is a prototype: unreviewed content, draft Sinhala and Tamil, example listings. Next come a clinician's sign-off, human translation, and a family member answering for a patient." | The repo link must open logged out (#22). `[confirm before submitting]` |

## If the Firebase setup is not done in time

Shot 8 cannot be recorded, and then the video shows no Google AI call at all. The hackathon asks for a Google AI product at the core of a working prototype, so a person must decide what to do about that. `[confirm before submitting]`

The honest replacement, which works on `main` today:

- **Show:** stay in airplane mode. Tap "Fever". In the answer box type "The fever has gone on for ten days now". The app answers: "I could not catch that just now. Please tap a choice, or type your answer." Then show `app/lib/gemini/response_schema.dart` for a few seconds.
- **Say:** "The Gemini call is built and tested, and it is not connected yet. When it fails, the app asks you to tap instead, and nothing from the failed call is used."

Do not fake the call, and do not cut the failure message out.

## Shots to swap in, if one above is cut

| Show | Say | Needs |
| --- | --- | --- |
| **Age changes the threshold (R5).** Make the patient 65 or over: install fresh and type an earlier year of birth, or open the profile from the "From your profile" line on the "This is what I understood" screen. Tap "Fever", then "Yes, a bit harder than usual". The emergency card shows after one question. With an adult profile the same answer goes on to the next question. | "The danger rules are stricter for the very young and the old." | Nothing. Scenarios `fever_buttons_rf_breathing_bit_hard_65_plus` and `fever_buttons_adult_breathing_bit_hard_day1_today`. |
| **A question in Sinhala.** Tap the language button, choose සිංහල, and show one question screen. | "The question and its answers are in Sinhala. This Sinhala is an AI draft, not yet checked by a native speaker, and the buttons around it are still in English." | Nothing. Say both halves. `[confirm before submitting]` |
| **The directory.** On the outcome card tap "See other places". Show the rows, the "Example listing" label and "Last updated". | "One district, ten hospitals. The names are real; the details are examples until someone checks them." | Nothing |
| **A red flag typed in Sinhala or Tamil.** Type a danger sign in your own words on the "Something else" screen. | "The same check runs in Sinhala, Tamil and romanised text." | Nothing, if it fires. The patterns are AI drafts (#50): try your wording first, and if it does not fire, do not use this shot. `[confirm before submitting]` |

## Do not show or claim

- **Sign-in,** unless #4 is done and it has been tried on the recording phone.
- **Voice.** It is off on `main`, the microphone is not declared (#112), and spoken Sinhala is untested (#12).
- **A Sinhala or Tamil screen as "translated".** Nothing in either language has been checked by a native speaker (#50, #21).
- **The possible-causes line.** It is off, because no clinician has signed it off (D9).
- **Clinic alerts, family profiles, the no-account path.** They are designed, not built. Say they are next; do not imply they work.
- **Any accuracy figure for Gemini.** None exists (#117). If the test line `content/scenarios: routing 481 of 481 (100%)` is shown, say what it is: the app follows its drafted tables, with a stand-in for the AI, and no clinician set the expected results.
- **"A doctor reviewed", "clinically validated", "diagnoses".** None is true.
- **A named illness as what the patient has.** The app never does this, and the voice-over should not either.
- **A directory row without its "Example listing" label in view.**
