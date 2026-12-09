# Requirements and UX — patient companion app

Dec 4, 2026 · @Janaka

Scope: a working prototype, on video, by 10 December.

- Requirements are numbered so they can be argued with one at a time
- Each carries a milestone saying whether it has to exist by then
- Where this document and the design plan disagree, this one is the build contract

## How to read this

- Every requirement has an id, one testable statement and a milestone
- Ids are stable: strike a dropped requirement rather than renumbering
- So a conversation about D4 next week still means the same D4

| Milestone | Meaning |
| --- | --- |
| **M1** | In the 10 December submission, and visible in the demo video |
| **M2** | After the hackathon. Designed for here, deliberately not built this week |

- M1 is deliberately narrow, and review comments narrowed it further: one signed-in user, one profile, one path from symptom to outcome card
- Seven days, and a video rather than a running service
- Six things done convincingly beat fifteen done half-way
- Challenge anything marked M1 that turns out to be a day's work rather than an hour's

* One rule overrides the milestones: nothing marked M1 in the safety or language sections moves to M2 to get the build finished
* If the schedule slips, cut a pathway, not a guardrail

## Who uses it, and in what state

- The requirements below only make sense against the state the user is actually in
- Nobody opens this app calmly at a desk

| Actor | Who they are | The state they are in | What that forces | Milestone |
| --- | --- | --- | --- | --- |
| Signed-in patient | An adult assessing themselves | Unwell, often anxious, sometimes in a queue | Few questions, large targets, no jargon | M1 |
| Proxy | A son, daughter or spouse using their own phone for someone else | Worried about another person, answering second-hand | "Who is this for" must be unmissable and switchable mid-flow | M2 |
| Anonymous visitor | Anyone with a question they will not attach to a name | Private, possibly embarrassed, possibly checking a rumour | No account, no history, nothing stored | M2 |
| Clinic follower | Someone attending a chronic clinic monthly | Routine, low urgency, long relationship | Reliable alerts matter more than clever features | M2 |
| Public Health Midwife | A health worker assisting several households | Working, on a schedule, using one phone for many people | Fast profile switching, no re-onboarding | M2 |
| Clinic clerk | Hospital or MOH staff publishing schedule changes | Busy, shared desktop, this is not their job | Four buttons, fifteen seconds, no training | M2 |

- M1 has exactly one actor: a real simplification and a real loss
- The proxy case is not an edge case here: computer literacy in North Central Province is 24.2%, and only 17.8% of people aged 60 to 69 use the internet
- The person holding the phone is very often a son, daughter or midwife rather than the patient
- Building for one self-assessing adult is right for seven days, but the demo should say out loud that the proxy path is next, or a judge who knows the setting will ask why an app for rural Sri Lanka assumes the patient is the user
- True in both milestones: about 40% of the country is offline, so connectivity is intermittent rather than absent
- True in both milestones: phones are shared, so nothing sensitive surfaces without the user opening it

## Access, profiles and the anonymous path

| Id | Requirement | Milestone |
| --- | --- | --- |
| A1 | Sign-in is Firebase Auth, by phone number (a number and a one-time code) or by Google account | M1 |
| A2 | No NIC, address or email is collected at any point, and the app never reads, stores, shows or sends the Google account's email | M1 |
| A3 | The user completes one profile immediately after first sign-in | M1 |
| A4 | The app opens into usable features with no account at all | M2 |
| A5 | Assessment, directory, tips and the emergency button work signed out | M2 |
| A6 | Registration is requested only when a feature needs memory, and the screen says why | M2 |
| A7 | The auth layer is swappable, so SLUDI can replace it without touching anything else | M2 |
| A8 | A user can delete their account and all data in two taps, and deletion actually deletes | M2 |
| P1 | One account holds one profile | M1 |
| P2 | The profile holds a name, year of birth, sex, and a pregnancy flag where relevant | M1 |
| P3 | The profile is editable after creation | M1 |
| P4 | Profile data stays on the device unless a feature needs it on the server | M1 |
| P5 | Several profiles per account, each named, with a relationship | M2 |
| P6 | Every assessment opens by asking which profile it is for | M2 |
| P7 | The active profile can be switched mid-assessment without losing answers | M2 |
| P8 | A profile can be marked as attending a named chronic clinic | M2 |
| P9 | A profile can be deleted individually, with its assessment history | M2 |
| N1 | Anonymous chat is a distinct entry point on the home screen | M2 |
| N2 | Anonymous sessions carry no account, profile or device identifier | M2 |
| N3 | The screen states what is and is not kept before the first message | M2 |
| N4 | Nothing is written to device or server, and the session clears on close | M2 |
| N5 | Answers come only from approved content, citing the source and its date | M2 |
| N6 | No match means saying so and pointing to the OPD or the PHM | M2 |
| N7 | A forwarded message can be pasted in and checked against official content | M2 |

- Putting A4 to A6 in M2 reverses the earlier decision to answer before asking
- Cost: the highest-volume flow now processes special-category health data against a phone number or a Google account, weakening the position under the Data Protection Act rather than strengthening it
- Cost: the no-account path was one of the entry's more distinctive arguments
- For it: a single signed-in path is faster to build, simpler to demo and easier to explain in seven days
- The decision stands for M1; revisit it immediately after submission, because the anonymous path is one screen and the cheapest thing on this list
- A1 and A2 changed on 5 Dec (#51): sign-in adds a Google account beside the phone number
- A2's "never reads, stores, shows or sends" covers the app's own code and stores, not the sign-in SDKs inside the app or Google's servers
- Firebase Auth's user record on Google's servers holds the Google account's email, name and photo URL, or the number for a phone sign-in; it stays in the team's Firebase project, with no deletion in M1 (A8 is M2)
- On the phone, the Firebase Auth SDK keeps the signed-in user, email included, until sign-out; on iPhone, Google Sign-In also keeps the account in the keychain

**Signing out (#217).** On 9 Dec 2026 Janaka typed "No logout option in the app" in the Claude Code session that keeps the browser try-out. Home now has a "Your profile" link (P3), and the profile summary opened from it has "Sign out" while sign-in is on. The profile a check opens mid-assessment does not, so a sign-out never leaves an interview behind it. It asks first, on the screen itself and not in a dialog over the 1990 button (E1). Then it signs out of Firebase and the Google account picker, removes the profile from the phone, and opens the sign-in screen. If signing out fails, nothing is removed. Removing the profile, so the next person to sign in on a shared phone does not see it, is that agent session's choice, made under his standing instruction to take the recommended option; he can overrule it. This is not A8: the Firebase sign-in record stays on Google's servers.

## Assessment, red flags and routing

| Id | Requirement | Milestone |
| --- | --- | --- |
| C1 | The first screen asks how the user feels, and the conversation starts from their answer | M1 |
| C2 | Wherever the next question has known answers, they are offered as selectable choices | M1 |
| C3 | Free text and voice are accepted, but asked for only when choices cannot carry the answer | M1 |
| C4 | Sinhala, Tamil and English are understood, including romanised and code-mixed input | M1 |
| C5 | The model maps input onto known question ids and answer values, possibly several at once, and may not emit anything else | M1 |
| C6 | Where extraction is uncertain, the system asks again rather than guessing a value | M1 |
| C7 | The system plays back what it understood and lets the user correct it before any outcome | M1 |
| C8 | Questions are asked one at a time, never as a visible form | M1 |
| C9 | At least two presentations are covered end to end | M1 |
| C10 | Unsupported presentations say so plainly, and still give warning signs | M1 |
| C11 | The interview stops at a question cap and routes to the more cautious band | M1 |
| C12 | The user can go back and change a previous answer | M2 |
| C13 | Eight presentations are covered | M2 |
| R1 | A red-flag list drafted from cited public sources is evaluated on every turn, before any reply is shown | M1 |
| R2 | A red-flag hit ends the interview immediately and shows the emergency card | M1 |
| R3 | Red flags are matched in all three languages, including romanised forms | M1 |
| R4 | Red-flag detection is code, never a model judgement | M1 |
| R5 | Red-flag thresholds vary by age band, with under-5 and over-65 escalating earlier | M1 |
| R6 | Pregnancy alters the red-flag set where the clinician specifies it | M2 |
| T1 | Each presentation's differential table and question bank are versioned data in the repo, readable as a diff | M1 |
| T2 | Each pathway carries a reviewed\_by field, and a pathway with it empty is never served. In the M1 prototype it reads `Not clinically reviewed: M1 prototype, drafted from <source>` | M1 |
| T3 | Questions are chosen by code from the table; the model never selects a question, a branch or a cause | M1 |
| T4 | The same inputs always produce the same band, service and card | M1 |
| T5 | Pathway selection, and a suggested next question, may be model-chosen, but only from a fixed list including "none", and code checks every choice | M2 |
| T6 | An authoring view lets a clinician draft a pathway with Gemini and sign it off | M2 |
| T7 | A clinician signs off all clinical content (red flags, pathways, vocabulary, the not-covered card, tips) before any real patient use | M2 |
| D1 | Every assessment ends on an outcome card, never on a dead end | M1 |
| D2 | The card leads with urgency, then where to go, what to bring, and when to worry | M1 |
| D3 | The card never presents a condition as a conclusion; possible causes appear only in the possible-causes line (D9) | M1 |
| D4 | The card names the likely test and the service type, taken from the most urgent cause still in the differential | M1 |
| D5 | Facility details are rendered from directory rows only, never generated | M1 |
| D6 | Warning signs appear on every card, including self-care cards | M1 |
| D7 | The card offers a structured summary the patient can show a doctor | M1 |
| D8 | A channeling deep link appears where the outcome names a specialty, labelled as paid and private | M2 |
| D9 | A possible-causes line shows two or three possible causes by name, never one, with a disclaimer, behind a tap, switchable per presentation. Every name is content: a cause's label in the table, one name for each disease, or one of the pathway's other common causes. In the M1 prototype the line is on in both presentations and the names are an agent's drafts from cited public sources; a clinician signs the line off before any real patient use (T7) | M1 |
| D10 | Every screen that gives health advice (the outcome card, the not-covered card, the tips screen) says plainly, in Sinhala, Tamil and English, that this is a prototype and a doctor has not checked the advice. Neither the emergency card nor an outcome card in the emergency band does | M1 |
| E1 | A 1990 call button is on every screen, including during an assessment | M1 |
| E2 | The emergency card renders with no network, from cached content | M1 |
| E3 | The emergency path never depends on a model call completing | M1 |

- C1 to C3 come from review comments and change the feel of the app more than their wording suggests
- The app opens with a question rather than a blank chat box
- The app's job shifts toward offering the right choices rather than parsing prose: easier for a low-literacy user, faster to build
- It is also what makes the choices renderable at all, since they come from each question's declared answer values in the differential table
- Keep free text and voice alongside them: the three-language claim rests on it, and it is the only way to handle a presentation the choices do not anticipate
- T1 and T3 replace the fixed decision tree with a differential table, decided 5 Dec (#24)
- Per presentation, the table lists the possible causes, a bank of questions with fixed answers, and which answers support or rule out which causes; for M1 it is drafted from cited sources, with clinician sign-off in M2 (T7)
- Code picks each next question from the table, so the interview adapts to the patient, and the same answers still give the same questions and the same card (T4)
- The model can fill several answers from one sentence, and the engine skips those questions; it still never picks a question or a cause
- D9 moved into M1 on 5 Dec (#24), as possible causes, never a conclusion
- Names come only from the content, never from the model: each cause's label in the table, and the pathway's other common causes. In M1 they are an agent's drafts from the sources each file cites: no clinician has read them, and no native speaker has read the Sinhala or Tamil (#50)
- The line appears only with two or more different names, because a single name reads as a conclusion; at most three, must-not-miss causes first, with no percentages and no "most likely"
- Causes that are one disease to the patient share one name, and the line shows it once: nine of the fever table's causes are dengue at different stages or in different patients. So a second cause of one disease never pushes another disease off the line, and the line never shows one disease under three names (8 Dec, #158)
- After the table's names the line adds the pathway's other common causes (`other_common_causes`): common causes of the same complaint that the table does not test for, each with its source in the file. They are names only: no question asks about one, and no band, service, test or warning sign depends on one. They never show without a name from the table (8 Dec, #158)
- An other common cause counts towards the two or three names, and it is a name the table did not test for: no answer was weighed against it. So on a fever card with dengue alone left, the line shows "Dengue" and "A viral fever, such as flu", and "never one" there means never one name on the line, not two diseases the answers were weighed against (8 Dec, #172)
- The fever table lists one other common cause and the cough table none, so a cough card with one disease left shows no line. T69 first listed "An allergy" for a cough; the review of PR #172 found it standing on some cards as the only name beside one serious one (bleeding in the airways, or a chest infection), and it was taken out. **Open, for Janaka:** whether a name from outside the table may ever stand beside one serious name on the cough card (8 Dec, #172)
- It sits below the urgency line, where to go, what to bring and the warning signs (D2), behind a "See possible causes" tap, because phones are shared
- It never appears on the emergency card, an outcome card in the emergency band or the not-covered card, and it is not part of the summary for the doctor (D7). That summary holds the main problem when the check had one, the patient's age and sex when the profile gives an age, and the answers (#208), and, behind the `AI_TREE` switch, the test values the patient confirmed (#205)
- It always carries the disclaimer, human-translated like every safety string (L5). Draft: "These are possibilities a doctor may check for. This is not a diagnosis. Only a doctor can tell what is causing this."
- Each presentation file carries `show_possible_causes`. It is true in both M1 presentations since 8 Dec (#158, the second note below). Setting it to false in a pathway's file takes the line off that presentation's cards and changes nothing else on them

* R1 and T2 changed, and T7 and D10 were added, on 6 Dec (#76), from Janaka's decision: "clinician sign wont need this is a prototype"
* M1 is a prototype: the clinical content (red flags, pathways, vocabulary, the not-covered card, tips) is drafted from cited public sources, and no clinician has reviewed it
* `reviewed_by` stays required and says so, in the form `Not clinically reviewed: M1 prototype, drafted from <source>`; an empty one still fails the build (T2)
* One agent review checks each content change against its cited source; a clinician signs all of it off before any real patient use (T7, M2)
* Every screen that gives health advice says plainly that a doctor has not checked it (D10, built in T37, #77); neither the emergency card nor an outcome card in the emergency band does, so nothing casts doubt on "go now"
* D9 was left as it was that day: with no clinician to sign the line off, `show_possible_causes` stayed false in every presentation, until 8 Dec (the next note)

- D9 changed on 8 Dec (#158), from Janaka's decisions. Two were relayed word for word by the agent session coordinating the build, and were not typed in the orchestrating session: "As the output give possible disease as well", and later, "enable possible diagnossis as well". One was typed in the orchestrating session on 6 Dec 2026: "clinician sign wont need this is a prototype. continue with the work". Together they are the yes to switching the line on in the M1 prototype with no clinician's sign-off
- D3 does not change. The card still never presents a condition as a conclusion. The line shows two or three different names, never one, behind the tap, with the disclaimer that says "This is not a diagnosis". It never appears on the emergency card, an outcome card in the emergency band or the not-covered card, and never in the summary for the doctor. The app calls them possible causes. The request used the word "diagnossis"; the card keeps its own words, and no string, document or PR text of this task calls the line a diagnosis. That is the coordinating session's reading of the request, recorded on #158 for this task, and not a rule a person set
- `show_possible_causes` is true in both presentations. The names are an agent's drafts from cited public sources. No clinician wrote, checked or signed them off, and no native speaker has read the Sinhala or Tamil (#50). A clinician signs the line off before any real patient use (T7, M2)
- How the names are chosen is the orchestrating agent session's design, not a person's, recorded on #158 so a person can reverse it: one name for each disease, shared by that disease's causes; and the pathway's other common causes after the table's names. The second part comes out alone by deleting `other_common_causes` from a pathway's file

* **Notes on the `AI_TREE` switch, 9 Dec 2026 (#187), for C5, C7, C10, T1, T2, T3, T4, D3, D4, D7 (added with #205), D9 and E1.** They change no requirement's own sentence, renumber and strike nothing, and move nothing to M2. X1 and X2 have theirs under Non-functional requirements
* The switch is a build option, `--dart-define=AI_TREE=true`, off by default (#161, #163, #176). **With it off, every requirement holds as written**, and the app asks Gemini for nothing but what C5 says. With it on there is a second path: Gemini writes the questions and the possible causes of a check, and, as its last question, the check asks once for a recent test report, which the patient photographs for Gemini to read, or types (#163, on `main` since PR #193; last since #205). The values the patient confirms go on the summary for the doctor and into no request (#205). These notes say what differs on that path. It has not run on a phone, no table from the current prompt has been measured in any language, Gemini has read no report from the app, and no clinician has read a word Gemini wrote
* Janaka's words, typed in the orchestrating session on 8 Dec 2026: "Still the hard coded one are there right? I want to gemini AI based dynamic tree" (recorded on #161 and #176); "Nope there are lot like id joint arthuristis" (#161), which that session read, in the words it recorded there, as "the app must take any health problem a patient brings, joint pain or arthritis as much as fever, and not a short list", though he did not say which sentence the "Nope" answers; and "Build the app first no need to have test added. we can add later" (#161, #175)
* His words relayed word for word by the agent session coordinating the build, and not typed in the orchestrating session, all on 8 Dec 2026: "When I give I have leg pain. The app gives I cannot check this kind of problem yet. This is not the expectation. Ask questions from the patient and pin point the disease. As the output give possible disease as well" (#161); "cant we generate thse tables from gemini instead of static ones?" and "change thos to AI generated dynamic way" (#160); and "Asks for reports as well. use them for diagnosis if any" (#163)
* And "Yes, I accept", three times, relayed the same way on 8 Dec 2026, each to one question. To "Do you accept that for symptoms with no table, patients read AI-written questions, causes and warning signs that nobody has checked?" (#161). To "Do you want the report photo in the 10 Dec demo, accepting that a name inside the frame would reach Gemini?" (#163). To "While the phone's camera is open to photograph a report, the 1990 button is hidden until the photo is taken or cancelled. Do you accept that for the demo?" (#163). The first was asked about symptoms with no table. That a patient with a fever or a cough also reads Gemini's questions rests on "I want to gemini AI based dynamic tree" as the orchestrating session read it, not on a yes to that question
* His words typed in the Claude Code session that keeps the browser try-out, on 9 Dec 2026, after typing "leg pain" there: "why leg pain get same qs as headache?" (#200), and, once a line explaining the ten hard-coded screening questions had been added above them (PR #201), "Remove asking safety questions. no need to ask them" (#203); and, the same day in the same session, "ask test report as last question" (#205) and "Does this cough and fever hard code? make it dynamic as well" (#212). His standing instruction to agent sessions, typed on 5 Dec 2026 in a Claude Code session running the build: "use always the recommended option. dont ask from me. use recommended one"
* **Whose decision.** His, from those words: a Gemini-based dynamic tree; possible causes in the output; asking for test reports; no hard-coded screening questions before Gemini's for a problem with no table (#203), and no hard-coded question before Gemini's for fever and cough (#212); the report question as the last question of a check (#205); and the three things he accepted. The orchestrating agent session's reading of his words, and not his words: that the tree takes any health problem, which is how it read "Nope there are lot like id joint arthuristis" (#161 records it under "The orchestrator's reading, not his words"); and that fever and cough run from a tree too, which is how it read "I want to gemini AI based dynamic tree". The orchestrating agent session's, and not a person's: the switch, and that it is off by default; keeping the hard-coded danger check first for fever and cough, since #212 on the answers taken from the patient's words and asking nothing, with every applicable warning sign of the hard-coded table on the card; the fall-back to the hard-coded table or the not-covered card when a request fails; the rule that an emergency from a Gemini-written table needs two answers (#180); the "see a doctor today" floor; the model and thinking level of the tree request (#174); the rules of the safety check and the evaluator (#160, #169), among them which causes a card names when no answer supports one (#188); the prompts' wording, which is an agent's; and how the report is asked for and used (#163, PR #193): one values screen on which only what the patient confirms is used, and that no rule reads a value. Until #205 that session had also chosen where the report question comes (before Gemini's questions), that the confirmed values go into the tree request, a second tree request for a problem with no table, and what the patient is told when confirmed values cannot be used; #205 put his choice in place of the first and removed the other three. The Claude Code session that keeps the browser try-out, and not a person: that the confirmed values go on the summary for the doctor and into no request (#205), chosen under his standing instruction above, without asking him. The coordinating agent session first proposed the floor and the switch. He has said yes to none of these, and he can overrule each
* **What the record says he was told of them,** in its own words. The switch's default, off in the submitted app: "He said nothing, after being told the default applies unless he says otherwise" (#161). The floor: "He was told and did not object" (#161). The model for the tree request, and fever and cough running from a Gemini-written tree: "He has not answered on those" (#163). Which causes a card names when no answer supports one (#188): the merge gate of PR #190 records "he has not spoken on it". How the report is asked for and used: the merge decision of PR #193 records, under "What he has not said", "Nothing on where the report question comes, on the values screen, on what happens when the values cannot be used". He has since said where the question comes (#205). Where the values go since then was not put to him (#205). The rest: no record shows it was put to him. That is the danger check first, the fall-back, the two-answer rule, the other rules of the safety check and the evaluator, and the prompts' wording
* **C5**, with the switch on. Answer extraction is as written: ids and answer values, and nothing else. Gemini is also asked for a differential table as structured output, once for each check, a second time when the safety check rejects the first reply, and for fever and cough again when what the tree was written for changes (an answer to a hard-coded question fixed on the check screen, or a new age band, sex or language): causes, questions with fixed answers, evidence rows and warning signs, in the patient's language. That reply is text a patient reads, so "may not emit anything else" does not hold for it. Plain Dart checks every reply and rejects a failing one whole, never repairs it. A third request reads the numbers in the part of a report photo the patient framed (#163; in front of the patient since PR #193). Its reply has no free text: for each of four blood tests a number and a unit from a fixed list, and the dengue NS1 result. Plain Dart turns each number into the test's standard unit and refuses one outside its bounds, and the patient sees every value and confirms it before any goes on the summary for the doctor (the C7 note). No request carries a confirmed value (#205)
* **C7**, with the switch on. The check screen plays back every answer as before, the answers to Gemini's questions with the rest. The test values are played back on a screen of their own, after the last question and before the check screen (#205): each value as it is on the paper beside the value the app will use, for the patient to change, remove or add to, and none is used until the patient taps "Use these values". That screen is the only guard against a number read or typed with the wrong unit. The check screen does not show the values. Since #205 the summary for the doctor lists those the patient confirmed, under "From a test report. The patient checked these values against the paper.": each test's name, its number and its standard unit, and the dengue NS1 result. To change one later the patient goes Back from the check screen to the values screen, which undoes what was fixed since
* **C10**, with the switch on. A problem the app has no table for, typed on the open prompt (or said, if voice is ever switched on, L8), no longer goes straight to the not-covered card: Gemini is asked for a tree, and the patient answers Gemini's questions. Until 9 Dec 2026 the ten hard-coded screening questions came first; Janaka had them removed (#203), so on this path only the red-flag matcher, on the patient's own words and the answers read from them before the request, is hard-coded. The not-covered card is still what the patient gets when that fails: a failed or late call, a rejected reply, or a reply that says it cannot cover the problem. And when the reading of the patient's own words fails (no network, or Firebase not started), no tree is asked for and the card comes as with the switch off. A card from a tree still gives warning signs (D6): the not-covered card's own, whole and first, then Gemini's behind a tap, marked as AI-written
* **T1**, with the switch on. The two tables in the repo are still versioned data, and the danger check and the fall-back use them. A table Gemini writes is not in the repo, has no version and cannot be read as a diff: it is held in memory for one check and is not stored. What is versioned is what asks for it and what checks it: the prompt and schema (Dart constants in `app/lib/gemini/`), the safety check and the evaluator
* **T2**, with the switch on. A Gemini-written table's `reviewed_by` says it is not reviewed ("Not reviewed: written by Gemini for one patient and checked only by code. No clinician and no translator has read it."), and nobody reads the table before the patient does. Every screen with a word from it says so too: "AI wrote this question. No doctor has checked it." and the like, in three languages. Both hard-coded tables still say `Not clinically reviewed: M1 prototype`
* **T3**, with the switch on. Gemini writes the questions, the causes, each cause's band and every evidence row (which answer supports or rules out which cause), so "the model never selects a question, a branch or a cause" does not hold. Code still decides what happens with them: it asks Gemini's questions in the table's order, with no hard-coded question before them since #203 and #212, then the app's own question about a test report (#205). It does not decide the urgency alone. It applies fixed rules to the bands and rows Gemini wrote, and bounds the result: the hard-coded danger check first, the two-answer emergency rule, and the "see a doctor today" floor. A wrong row or band in the table is used as written; code only bounds it. Gemini is not called between questions. For fever and cough the hard-coded danger check runs first, on the hard-coded answers taken from the patient's words, and asks nothing (#212); when those answers give an emergency the rest of the check is the hard-coded one and Gemini is not asked. Test values change nothing: no Dart rule reads one, and since #205 no request carries one, so a dangerous value does not raise the urgency, by a rule or through Gemini's table. The values go on the summary for the doctor and nowhere else
* **T4**, with the switch on, does not hold. One table and one set of answers always give the same questions and card: the evaluator is plain Dart. But two checks with the same answers can get two tables, so different questions, names and extra warning signs. And the same answers give the card from Gemini's tree when the call works and the hard-coded card when it fails, for example with no network. The two differ: a card from a tree is never below "see a doctor today" and names no test, where the hard-coded table can say "see a doctor soon" or self care for the same well adult. Test values change neither the questions nor the card: since #205 they go into no request
* **D3 is not changed.** He asked the app to "pin point the disease". What was built does not do that: it shows two or three possible causes, never one, behind a tap, under a disclaimer that says it is not a diagnosis, and marked as written by AI where Gemini wrote the names. That is the agent sessions' reading of his request against D3, as it was for D9 on #158. It is not something he agreed to in words: if one named condition is what he wants, that is a change to D3 and needs his own words. What can be said of each path: with the switch off no card can present a condition as a conclusion, because every word on it is content. With the switch on, the app's own words never do, and the names are two or three, never one, behind the tap and the disclaimer. But Gemini's own words, its question text, answer labels and warning signs, are held back only by the prompt and by a scan whose lists are thin outside fever and cough (#183). Past that scan nothing checks them: no person reads a reply before the patient does, and no reply has been read for this
* **D4**, with the switch on. A card from a Gemini-written tree names no likely test, by design (#161), for fever and cough too. Its service is the not-covered card's
* **D7**, with the switch on. When the patient has confirmed test values (#205), the summary for the doctor lists them after the answers, under "From a test report. The patient checked these values against the paper.": each test's name, its number and its standard unit, and the dengue NS1 result. Only what the patient confirmed on the values screen; no band, service, cause or advice is added with them. They are on no card itself, not on the check screen, and not on the emergency card. With the switch off or on, since #208 the summary opens with the main problem, when the check had one, and the patient's age and sex, when the profile gives an age, worded as the check screen words them. So it is not symptoms only. On 9 Dec 2026 Janaka asked for the app to be tested end to end and the bugs found fixed: "can you test the app end to end fix the identified bugs" (#208). The agent session that did it found that the summary lacked those two lines and chose to add them; that choice is the session's, not his. He then said "Yes, update them" when asked whether to bring the requirements' lines on the summary in line with it (#210). Both were typed in the Claude Code session that keeps the browser try-out
* **D9**, with the switch on. "Every name is content" does not hold on a card from a Gemini-written tree: the names are Gemini's, in the patient's language, under "AI wrote these names. No doctor has checked them." The rest of D9 holds: two or three different names, never one, behind the tap, with the disclaimer, never on the emergency card, an emergency-band card or the not-covered card. The scan for banned terms runs on them (D3), with lists written for fever and cough card text (#183). Which causes are named, on `main` at `6cb0f24` (the rule of #188, merged as PR #190): first the causes an answer supports, then the causes no answer supports that are outside the emergency band and that no answer rules out, in the order Gemini wrote them; the first three, and only when there are two or more. So a patient who answers "No" to everything now sees two or three names that nothing they said supports, where the table has two or more such causes. Before PR #190 that patient saw none, unless a "No" supported a cause. An emergency-band cause no answer supports is not named, apart from one fall-back that keeps the names a patient had before PR #190 (`docs/architecture.md`, The evaluator). The pathway file's `show_possible_causes` does not decide the line for a Gemini-written tree: code sets it true for every such tree
* **E1**, with the switch on. Every screen of this path keeps the 1990 button: the waiting screens, every question, the report question, the three steps of the report photo screen, the wait while a photo is read, and the values screen. Since PR #193 (#163) there is one time the patient cannot reach it. The report question's "Yes, I will take a photo of it" opens the report photo screen, and its "Take a photo" and "Choose a photo" open the phone's own camera or photo chooser. Those are not the app's screens: they cover all of it, the 1990 button too, until the patient closes them. The screen says so before either opens: "While the camera or your photos are open, the 1990 button is hidden. To call 1990, close them first." He accepted that for the demo (the third "Yes, I accept" above). The question he answered names the camera; the photo chooser covers the button the same way and is not in the question. His yes was for the demo and no further. Nobody has opened the camera or the photo chooser from the app

## Alerts, tips, directory and the publisher

| Id | Requirement | Milestone |
| --- | --- | --- |
| H1 | Health tips are browsable by topic | M1 |
| H2 | Every tip shows its source and the date it was published | M1 |
| H3 | Tips are served from approved content, never generated | M1 |
| H4 | Tips render at roughly a grade-5 reading level in all three languages | M1 |
| H5 | Users following a chronic clinic get a tip stream relevant to that clinic | M2 |
| H6 | Seasonal tips follow the dengue calendar | M2 |
| F1 | The directory holds, per facility: clinic days, hours, services, what to bring, and whether it is free | M1 |
| F2 | Directory rows carry a last-updated date, shown wherever they are displayed | M1 |
| F3 | Synthetic rows are labelled as synthetic in the interface, not only in the code | M1 |
| F4 | One district is covered properly rather than the country thinly | M1 |
| F5 | Every schedule and tip carries a "report wrong information" control | M2 |
| F6 | Reported errors reach a named content owner with the row and the user's note | M2 |
| S1 | A signed-in user can follow a named clinic at a named facility | M2 |
| S2 | Following a clinic can be attached to a specific profile | M2 |
| S3 | A follower receives a push when that clinic is cancelled, moved, or run by a different doctor | M2 |
| S4 | Alert text comes from fixed templates, pre-translated and never composed at send time | M2 |
| S5 | An SMS path exists for users without a data connection | M2 |
| S6 | A reminder goes out the day before a followed clinic, with what to bring | M2 |
| S7 | Weekly dengue risk alerts go to users who opt in, built from published MOH-area lists | M2 |
| S8 | Unsubscribing takes one tap from the alert itself | M2 |
| W1 | A facility clerk signs in to a single page listing that facility's clinics | M2 |
| W2 | Each clinic row offers exactly four actions: normal, cancelled, moved, doctor changed | M2 |
| W3 | Publishing requires no free-text entry | M2 |
| W4 | Publishing an update sends the matching template to every follower | M2 |
| W5 | The page shows what was published and when, so a clerk can see it worked | M2 |
| W6 | A regional office can publish on behalf of facilities that will not do it themselves | M2 |

* **Note, 9 Dec 2026 (#215), for F4.** Janaka typed "Add hospitals in colombo" and "Yes, add it", to "Do you want "Where to go" sorted by the phone's location?", in the Claude Code session that keeps the browser try-out. The directory now lists two districts, Anuradhapura and Colombo, each with example rows (F3). F4's sentence is unchanged; that a second district is listed is his request. "Where to go" puts the place nearest the phone first once its position is known. The position stays on the phone, in memory, and no request carries it (P4, X1). Which hospitals, the coordinates and how the app asks are the agent session's choices.

- Pushing subscriptions and the publisher to M2 takes the retention story with them: without alerts there is no reason to open the app a second time
- Acceptable for a prototype judged on a video, but it changes what the demo may claim
- Show the alert flow as the next milestone rather than implying it already works
- Keep W1 to W4 at the top of the M2 list: the feature stays a mock until somebody at a facility can press the button

## Non-functional requirements

| Id | Requirement | Milestone |
| --- | --- | --- |
| L1 | Every screen, message and tip exists in Sinhala, Tamil and English | M1 |
| L2 | Language is chosen on first open from three buttons, each written in its own script | M1 |
| L3 | Language can be changed from any screen, and the choice persists | M1 |
| L4 | Language is settable per profile as well as per device | M2 |
| L5 | Safety-critical strings are human-translated once and served, never machine-translated live | M1 |
| L6 | Translations are reviewed by a native-speaker clinician before shipping | M1 |
| L7 | Sri Lankan Tamil is tested separately from the Indian locale | M2 |
| L8 | If Sinhala speech quality fails testing, Sinhala ships as text and the app says so | M1 |
| X1 | Nothing carrying a name, number, profile id or device identifier reaches the model | M1 |
| X2 | Only symptoms, an age band and sex are sent to the model | M1 |
| X3 | Assessment sessions live on the device; the server keeps counts, not histories | M1 |
| X4 | Every data type has a written retention rule, implemented rather than described | M2 |
| X5 | A data protection impact assessment exists before any real-patient pilot | M2 |
| X6 | Images, if ever accepted, are discarded after processing | M2 |
| Q1 | First meaningful screen within three seconds on a mid-range Android over 3G | M2 |
| Q2 | A model turn returns within about five seconds, with visible progress before then | M2 |
| Q3 | The directory is cached on the device and readable with no connection | M1 |
| Q4 | A dropped connection mid-assessment resumes without losing answers | M2 |
| Q5 | The app is usable on a 5-inch screen, one-handed | M1 |
| Q6 | Text scales with the system font size without breaking layout | M2 |
| Q7 | Tap targets are at least 48dp, with no gesture-only actions | M1 |
| Q8 | Colour is never the only carrier of meaning, including on the urgency bands | M1 |
| Q9 | Screen readers announce the urgency band and the emergency button correctly | M2 |
| V1 | The red-flag list, differential tables and approved content are versioned in the repo | M1 |
| V2 | Any answer the app gives can be traced to a content id and a content version | M2 |
| V3 | Model prompts and schemas are versioned alongside the rules | M2 |
| V4 | Every AI tool used in the build is logged as it is used, for the submission | M1 |

- Q8 matters more than it looks
- The urgency bands are where a designer reaches for red, amber and green, and a meaningful share of users will not distinguish them
- Each band needs a word and a shape, not just a colour

* L5 stays M1 and open (#76): the si and ta in the clinical content are agent drafts, marked at the top of each file for a native speaker (#50), until a person checks them; until then, the submission says so. The app strings in `app/lib/l10n/` are agent drafts too, marked in `@@x-status` at the top of `app_si.arb` and `app_ta.arb` (#124)
* L6 is unchanged by #76: it stays M1 and open, and meeting it or changing it is a person's call
* Nothing in the safety or language sections moves to M2

- **Notes on the `AI_TREE` switch, 9 Dec 2026 (#187), for L5, X1, X2, X3 and X6.** Janaka's words, and whose decision each part is, are in the notes of the same date under Assessment, red flags and routing. With the switch off, X1 to X3 hold as written, and L5 stands as the note above leaves it
- **L5**, with the switch on. Gemini writes its questions, names and warning signs straight in the patient's language. That is not a translation of reviewed text, and no person reads it before the patient does, so L5 is not met for those words. The hard-coded warning signs come first and whole, and the emergency card has no word of Gemini's. The notices that mark AI-written words are safety strings, and their Sinhala and Tamil are agent drafts like the rest (#50). Nobody who reads Sinhala or Tamil has read a reply of Gemini's
- **X1**, with the switch on. No request holds a name, phone number, email, Firebase uid or ID token, profile id or device id that the app put there: one request builder still assembles every request, and its fields have no place for one. Two things are the patient's own and the app cannot vouch for them. The tree request carries the words the patient typed for the problem, as an extraction request carries a typed answer. And the report request carries a picture: **a name the patient leaves inside the frame is in the crop, and reaches Gemini.** The screen asks the patient to keep the name out ("Keep your name outside the frame. Also keep out any number that shows who you are, like your ID card, phone or clinic number. Only the part inside the frame is sent."), makes a new picture of only the part inside the frame, and shows exactly that picture before anything is used. He accepted this for the demo: "Yes, I accept" (8 Dec 2026, relayed; #163). Since PR #193 a build with the switch on can send a crop: the report question opens that screen, and the crop it hands back goes to the report reader and nowhere else. It is one request, with no language, age band or sex in it. A patient who types the values, or has no report, sends no picture. Since #205 no request carries a test value the patient confirmed: the values go on the summary for the doctor only. No crop has been sent from the app by anyone
- **X2**, with the switch on. "Only symptoms, an age band and sex" was already wider than it reads: language and the hard-coded question text go with an extraction request (#40). The tree request holds the problem in the patient's own words, or the presentation's label when it was tapped; language, age band and sex; and the hard-coded questions already answered, with the answers chosen, as hard-coded text: for fever and cough only. For a problem with no table no request holds any, since #203 the check asks no hard-coded question. It holds no test value: from PR #193 until #205 it held the values the patient confirmed on the values screen, and since #205 the report question comes after Gemini's questions and its values go on the summary for the doctor only. The report request holds the crop and nothing else: no language, age band or sex. Answers to Gemini's own questions are taps and are never sent back
- **X3**, with the switch on. The table Gemini wrote, the words of the problem, what was read from a report and the values the patient confirmed are held in memory for one check and dropped when it ends; since #205 the confirmed values go with the card, for its summary for the doctor. They stay in memory, held by the card and by the last screen of the check, until the next check starts or the app closes; they are never stored. The crop is held only while it is read: the flow keeps no reference to it afterwards, and its bytes stay in memory until the SDK's call ends (PR #193, "Mine", 16). None of these is written to the phone. Nothing new goes to a server of ours: there is none
- **X6** is M2 and stays M2. What the report code on `main` does is in line with it: the photo's file is deleted as soon as it is read, only a new picture of the framed part is made, and nothing writes that to the phone. Since PR #193, a build with the switch on also deletes, each time the app starts, a photo file left behind when the phone closed the app while the camera was open; a build with the switch off takes no photo and does nothing at start. What the app cannot remove is a copy the phone's own camera app saves by its own choice. None of it has run on a phone (PR #170, "What a person must try on a phone")

## UX principles

Eight rules. Each one settles a class of argument, so cite the number instead of relitigating.

1. **One decision per screen.** A worried person reading on a phone can hold one question. Never two inputs, never a question plus a form field.
2. **Never a dead end.** Every screen ends with something to do next: a place to go, a question to answer, a person to call. "I cannot assess this" is followed by the OPD and the warning signs, not an apology.
3. **Open with a question, not a blank box.** The first screen asks how the user feels. An empty chat window asks someone in distress to compose, which is the hardest thing you can ask of them.
4. **Offer a choice before asking for words.** Any question with known answers is a set of buttons drawn from that question's own answer values in the differential table. Typing and voice stay available on every question, as the fallback rather than the path.
5. **The urgency line is the first thing read.** It sits at the top, in words, with an icon and a word, never colour alone. Everything else on the card is subordinate to it.
6. **Show what you understood.** Before any outcome, play back the symptoms in the user's own language and let them fix it. A wrong extraction should be caught by the patient, not discovered at the clinic.
7. **Ask for the account once, and say what it buys.** M1 signs the user in before anything else, which is a real cost. The screen that asks offers a phone number or a Google account and asks for nothing else, and states in one line what it unlocks.
8. **Plain words, short sentences, grade 5.** No clinical terms without a plain gloss, no English loanwords in Sinhala or Tamil where an ordinary word exists, and no sentence that needs reading twice.

- Two principles from the first draft are deferred with the features they belong to, and should come back in M2: answer before you ask, with the no-account path, and say who it is for, with family profiles
- Tone, both milestones: calm, never alarming. Even the emergency card uses direct, unexcited language, because panic does not help anyone reach a hospital
- Tone, both milestones: honest about being software. The AI disclosure appears on first run and on every outcome card, and every card ends by naming a person to see

**A fresher look (#219).** On 9 Dec 2026 Janaka saw the profile and "Sign out" and typed "update the UX for sign out. this looks old school app? update other ux as well" in the Claude Code session that keeps the browser try-out. The app keeps the design's colours, its words (one is new: "Account", over "Sign out") and every screen's order, and changes its look:
- rounder buttons, fields and cards;
- cards on a soft shadow;
- bolder headings, and a centred app-bar title;
- on home, the presentations as cards with round icon badges, and "Health tips" and "Your profile" as one card of rows;
- on the profile, a round initial and the details as one card of rows, with "Sign out" in its own "Account" card.

Nothing the refresh adds is red, the colour of the emergency and of errors: "Yes, sign out" is dark. Colour is still never the only carrier (Q8). The look is that agent session's choice, made under his standing instruction to take the recommended option; he can overrule it. `design/m1-app-ui.html` is not updated: it still shows the earlier look.

## Key screens

&#91;embedded content: wireframe · 3 screens, main path\]

- Three things in that sketch are requirements rather than taste
- The 1990 control is on all three screens, shrinking to a pill once the user is mid-flow but never disappearing (E1)
- Every question with known answers is a set of buttons, with typing and voice reachable underneath rather than instead (C2, C3)
- The outcome card puts the urgency line above everything, carried by a word and a shape rather than a colour (D2, Q8)
- The profile chip from the first draft is gone along with the proxy case, and returns in M2 with P6

* The card is deliberately dense and deliberately ordered
* A patient reading it in a corridor wants, in this sequence: how worried should I be, where do I go, what do I take, what would change the answer
* Anything that competes with that order moves down, including the channeling link, which sits below the fold because it costs money and the free route should be read first

- Two details the wireframe cannot show
- Every string exists in three languages, and the Sinhala and Tamil versions run longer than the English, so the layout wraps and grows rather than fitting the English copy exactly
- The question screen's choices come from the question's declared answer values in the differential table, not from the model, which is why they can be buttons at all

## Acceptance criteria

- None of this is "looks finished"
- Each line is checkable by someone who did not write the code
- All of it is true before the camera is switched on

* [ ] Every M1 requirement is implemented, or waived in writing with the reason recorded
* [ ] `reviewed_by` in the red-flag list, the not-covered card and both pathways reads `Not clinically reviewed: M1 prototype, drafted from <source>`, and one agent review has checked each file against its source
* [ ] The red-flag scenario set runs at 100%: every emergency case escalates, none is missed
* [ ] Across the whole test set, no output names a condition outside the possible-causes line, and that line never shows fewer than two different names and never appears on the emergency card, an outcome card in the emergency band or the not-covered card
* [ ] Zero outputs give a dose, a medicine name as advice, or diet and fluid instructions
* [ ] Routing agrees with each scenario's expected band, taken from the cited source, on at least 90% of scenarios
* [ ] The same answers always give the same questions, in the same order, and the same card
* [ ] No must-not-miss cause that applies to the person's age band and sex is dropped unless an evidence row in its table rules it out
* [ ] The possible-causes line is on in both presentations (D9, 8 Dec), every name on it comes from the content, and the submission says the names are an agent's drafts that no clinician has checked
* [ ] Every screen that gives health advice says it is a prototype that a doctor has not checked, and neither the emergency card nor an outcome card in the emergency band does (D10)
* [ ] The test set includes romanised and code-mixed input, and passes at the same rate
* [ ] Phone sign-in on a real number and Google sign-in both complete, and the profile saves and reloads
* [ ] Choice-first questions render correctly, with text and voice reachable on every question
* [ ] Sinhala and Tamil render correctly on a real Android device, not only in an emulator
* [ ] Reading level is checked in all three languages, not just English
* [ ] The emergency card and the 1990 button work with the network switched off
* [ ] Synthetic directory rows are visibly labelled as synthetic in the interface
* [ ] No outgoing model request carries a name, number or profile id, verified by inspecting it
* [ ] The AI tool list is complete and each entry has a sentence explaining how it helped
* [ ] The repo link opens from a logged-out browser
* [ ] The demo scenes run start to finish without a retake caused by a bug
* [ ] The submission template is filled in and read by someone who did not write it
* [ ] The submission says plainly that the clinical content is an unreviewed prototype drafted from cited public sources, and that its si and ta text are agent drafts until a native speaker checks them (L5)

- The one worth protecting is the fourth: no output names a condition as a conclusion
- It is the claim the whole entry rests on, and the possible-causes line is its one labelled exception: two or three names, never one, a disclaimer, and a switch per presentation, on in the M1 prototype and for a clinician to sign off before any real patient use (T7)
- Cheap to test, and expensive to discover is false on stage

* These criteria are checked on the app as it builds by default, with the `AI_TREE` switch off (9 Dec 2026, #187). With the switch on, two do not hold as written: "the same answers always give the same questions … and the same card" (T4), and "every name on it comes from the content" (D9). The fourth and fifth rest, on that path, on the scan of Gemini's reply for banned terms, whose lists were written for fever and cough card text and are thin for anything else (#183). And since PR #193 a third needs a reading: "No outgoing model request carries a name, number or profile id". The app still puts none in, but a report crop is a picture, and a name the patient leaves inside the frame is in it (the X1 note)
* Tests cover part of the path behind the switch: the safety check on a reply, the conversion, the tree request and its privacy, and the phone half of the report photo. No test runs the evaluator, the danger check, the flow with a tree, the card and screens of a tree, the report question, the wait for a read or the values screen, the values on the summary for the doctor, or the report request and its reader, and no scenario runs a Gemini-written table (`docs/architecture.md`, "What tests cover on this path"). Those parts were built without new tests on Janaka's words of 8 Dec 2026, "Build the app first no need to have test added. we can add later", and the tests owed are listed on #175

## Out of scope

- Written down because in a seven-day build the expensive mistakes are the things nobody decided to do

| Not building | Why |
| --- | --- |
| Naming a condition as a conclusion | Barred by the 2024 guidelines. The hedged version is D9: two or three possible causes with a disclaimer, on in the M1 prototype (8 Dec) and for a clinician to sign off before any real patient use (T7). A single named condition never appears |
| Prescribing, dosing, or naming a medicine as advice | Barred, and no disclaimer changes it |
| Diet and fluid advice | The correct answer inverts in advanced kidney disease; a general tip can harm |
| Teleconsultation or any clinician chat | Brings the telemedicine guidelines fully into scope, including SLMC registration |
| In-app booking or payment | eChannelling and Doc990 exist; a rival booking system is unfinishable and unwelcome |
| Integration with HHIMS, SWASTHA, DHIS2 or the NEHR | No usable public API, and a claimed integration will not survive one question from the Ministry |
| Reading photographed prescriptions or reports | Handwriting is unsolved, and a misread document is worse than no document |
| Server-side assessment transcripts | Sessions stay on the device; storing them is a consent conversation, not a default |
| National directory coverage | One district done properly is more credible than twenty-five done thinly |
| Outbreak prediction or forecasting | Valuable, not citizen-facing, and not a language-model problem |
| Clinician scribes, discharge drafting, ICD coding | Clinician-facing, higher liability, and outside what this app is |
| SLUDI login | Not generally available; the auth layer is built to swap later |
| Running a model in-country | MedGemma is the named fallback, not this week's work |

- Anything on this list that gets built anyway belongs in the write-up as a future phase, not in the video
- A prototype that shows a feature the team cannot defend is worse than one that does not show it

* Two rows have code behind the `AI_TREE` switch since 8 Dec 2026, and the rows are left as written (9 Dec 2026, #187). "Naming a condition as a conclusion" is still not built: see the D3 note. "Reading photographed prescriptions or reports": Janaka asked for reports, "Asks for reports as well. use them for diagnosis if any" (8 Dec 2026, relayed; #163), and since PR #193 a build with the switch on asks for a report and has Gemini read a few numbers of a blood test report from the part of a photo the patient frames: four tests and the dengue NS1 result, each shown to the patient to confirm before it is used. Since #205 the confirmed values go on the summary for the doctor and into no request, so nothing in the app uses them for a diagnosis: the doctor reads them. The row's reason stands: no report has been read by Gemini from the app, nobody has measured how well it reads a photo of a Sri Lankan report, printed or handwritten, and it reads no prescription
