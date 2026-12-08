# Review checklist

What every PR review checks, by an agent or a person. Requirement ids refer to [requirements-and-ux.md](requirements-and-ux.md). Sections 1 to 3 block the merge.

## 1. Patient safety

- Red flags are checked on typed text before any model call, and again on the returned ids (E3). A spoken answer is the one exception: the matcher runs on the transcript Gemini returns before any answer is used, and a failed or timed-out call falls back to tapping or typing. Any other path that reaches the Gemini client first is a blocker.
- Plain Dart decides the red flags, the next question and the outcome: the red-flag matcher, then the differential engine over the presentation's table, then the card builder. The model never picks a question, a branch or a cause, and never judges a red flag (R4, T3).
- No model-written text reaches the screen; every patient-facing string comes from the content bundle or ARB files.
- Returned question ids and answer values are checked against the presentation's question bank, and any pair not in it is dropped (C5). An uncertain answer is asked again; a question still uncertain after that, or answered "I am not sure", goes in the engine's `unsure` set, is never asked again and gives no evidence (C6). The question cap routes to the more cautious band (C11).
- The possible-causes line (D9): names from the content only, each a cause's label or one of the pathway's `other_common_causes`; two or three different names, never one, behind a tap with the disclaimer, never on the emergency card, an emergency-band card or the not-covered card, never in the summary for the doctor, and off unless the presentation's `show_possible_causes` is true. It is true in both M1 presentations (8 Dec 2026, #158). Causes of one disease share one label, written the same in en, si and ta, and the engine keeps one cause of each label before it cuts to three. An other common cause is a name and nothing else: the engine never picks, orders or returns one, and no question, band, service, test or warning sign depends on one. Only the card builder applies the switch and adds the other common causes, after the table's names and never without one. The card builder and the outcome screen both apply the count (two or three distinct names) and keep the line off the emergency-band and not-covered cards; a change to one changes the other. The tap and the disclaimer are the outcome screen's alone. No string, comment or document calls the line a diagnosis in the project's own words (the dated note under D9 quotes the request as it was typed), and none says a clinician wrote, checked or signed off the names: they are an agent's drafts.
- Same inputs give the same questions and card (T4): no randomness, clock or network state in the engine.
- The emergency card and 1990 button work offline and never wait on a model call (E1–E3).
- Card text names no condition as a conclusion, and gives no medicine, dose, diet or fluid advice (D3).
- Facility details come only from directory rows (D5); synthetic rows are labelled in the UI (F3).
- Clinical content (`content/redflags.yaml`, `content/not-covered.yaml`, `content/pathways/`, `content/vocabulary/`, `content/scenarios/`, `content/tips/`) is an M1 prototype, not clinically reviewed. The list is the one in AGENTS.md (Writing content): a comment citing the source (document, year, section) sits beside each red-flag rule, each cause (its band, service, test and warning signs), each evidence row, each of a pathway's other common causes, the not-covered card and each scenario's `expect`, and each tip names its `source`. Compare each with what it cites. Anything on that list that is uncited, or goes beyond its source, is a blocker. A citation without document, year and section, or to a source the reviewer can't open, counts as uncited. Question text, answer labels, synonyms, match patterns and translations need no source. Nor does an `extraction:` scenario's `expect` (a scenario in the `extraction:` list of any file under `content/scenarios/`, the input of the extraction eval in `tools/eval`), the only `expect` that needs none (#135: an agent session's choice on 8 Dec 2026, which a person can reverse): it says which question ids and answer values the words give, from the question text, labels and synonyms, and gives no band, service, test, warning sign or advice. For such a scenario, check instead that `expect` holds only `answers`, `uncertain` and `nothing_matched`, that `answers`, and the other two where given, are what the sentence alone gives, no more and no less, given the question bank and the question on screen if the scenario names one, and that a typed sentence fires no red-flag rule for the scenario's age band (build the bundle, then run the app's `flutter test`: `app/test/scenarios/extraction_red_flags_test.dart` runs `ContentRedFlagMatcher.matchText` on each typed sentence with its `age_band` and fails on one that fires, naming the scenario, the rule and the file; it reads the rules from `app/assets/content.json`, so with no bundle the test is skipped, and it sees a new pattern only once the bundle is rebuilt): one that does never reaches the model (E3), so it is not a valid extraction scenario. Each pathway, `redflags.yaml` and `not-covered.yaml` has `reviewed_by` reading `Not clinically reviewed: M1 prototype, drafted from <source>`, naming its sources (T2); no other file carries it. `show_possible_causes` is true in both M1 presentations (D9; 8 Dec 2026, #158). A change to a cause's label or to `other_common_causes` changes a name a patient reads in the possible-causes line: the name is in plain words, the same in en, si and ta wherever two causes share it; an other common cause is one a doctor would consider for the complaint, according to the source its comment cites, is no more alarming than the table's names, and is not a cause the table already has under another name.
- Every screen that gives health advice (the outcome card, the not-covered card, the tips screen) says, in three languages, that this is a prototype and a doctor has not checked the advice. Neither the emergency card nor an outcome card in the emergency band does (D10).

## 2. Privacy

- In the app, only `app/lib/gemini/` calls Gemini, and its request builder assembles every request.
- A request carries only the answer, language, age band, sex, the current question as a hint, the bank's question ids and answer values, and the bank's reviewed question text, answer labels and synonyms (X1, X2, C4). Never name, phone, email, uid, the Firebase ID token, profile id, device id, year of birth or history. The header allowlist in `app/lib/gemini/header_filter.dart` drops the ID token the SDK attaches; a change that lets it through is a blocker.
- Profile and sessions stay on the phone (P4, X3); no new network calls, analytics or logs that could carry them. Voice clips are deleted after the call.
- No secrets committed, and the two Firebase config files count as secrets: no API key, token, `google-services.json`, `GoogleService-Info.plist`, or `firebase_options.dart` or `firebase.json` with values, in any commit of the branch (Janaka, 8 Dec 2026: "dont commit keys", [#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)). One in an earlier commit is a blocker even if a later commit removes it.

## 3. Scope

- The PR closes one `task` issue and changes only its Owned paths plus the shared-file exceptions in AGENTS.md (own dependency lines, own prefixed ARB keys), unless labelled `contract-change`. A task that replaces a placeholder screen may also make the edit in `app/test/app/` that the replacement forces, and says so in its PR.
- `app/assets/content.json` isn't committed. The PR description lists the AI tools used (V4).

## 4. Language and accessibility

- New strings exist in Sinhala, Tamil and English (L1). Layouts wrap for longer Sinhala and Tamil text.
- L5 (safety-critical strings are human-translated) and L6 (a native-speaker clinician reviews the translations) are M1 requirements, and neither is met: no native speaker and no clinician has read any Sinhala or Tamil in the repo. Both stay open until people do (#50, #21).
- Until then the si and ta are agent drafts, marked as such and served as written, never translated live. In clinical content the mark is at the top of the file. In the app strings it is `@@x-status` at the top of `app/lib/l10n/app_si.arb` and `app_ta.arb`, pinned by a test (`app/test/features/language/translations_test.dart`); since T57 (#124) every value there is a draft an AI tool wrote, apart from the five keys named in the next line. That an agent drafts the app strings, the safety strings among them, was an agent session's choice on 8 Dec 2026, made after a person was asked and had not answered; it is recorded on #50 and PR #126, no person has confirmed it, and a person can reverse it.
- A PR that adds an ARB key writes its si and ta drafts in the same change, and for a new safety string adds its key to the list on #50, in a comment there. No si or ta value may equal the English, apart from the five keys meant to read the same in every language (`sameInEveryLanguage` in `app/test/features/language/translations.dart`).
- For each new or changed si or ta safety string in the ARB files (a key whose description says "Safety string", `emergency_…`, `outcome_band_…`, the disclaimers and the prototype notices, and the seven keys #50 lists beside them: `common_call_1990_now`, `outcome_warning_signs`, `question_watch_for`, `question_not_sure`, `directory_synthetic`, `outcome_synthetic`, `profile_stays_on_phone`), the reviewer translates it back into English and compares it with the English: nothing added, dropped, softened or raised. This is an agent's check, not a native speaker's, and does not meet L5 or L6. #50 lists what a native speaker reads first.
- Tap targets at least 48dp (Q7); urgency shown by a word and a shape, not colour alone (Q8); one decision per screen.

## 5. Code

- Engine, request builder and bundler rules have tests. `flutter analyze` is clean.
- Simplest thing that meets the requirement; no M2 features. Skip formatting nits.

## Needs a person

An agent review alone can't merge a PR that does any of these. It gets the `needs-human-review` label and waits for a person.

- Changes the Gemini prompt, response schema or request builder: `content/model/`, `app/lib/gemini/`.
- Changes `app/lib/core/contracts/`, the router, or the router and shell tests in `app/test/app/` (`contract-change`), apart from the edit a placeholder-screen replacement forces there (docs/workflow.md, App layout).
- Adds a dependency.
- Weakens, skips or deletes a test.
- Changes the requirements, the architecture, or settles an open decision (L8).
- Changes Firebase sign-in, App Check, billing, or anything holding a secret.
- Does more than its task issue asks.

Clinical content isn't on this list for M1 (decided 6 Dec 2026, #76): the one agent review checks it against its cited source (section 1). A clinician signs it off in M2 (T7).
