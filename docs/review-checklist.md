# Review checklist

What every PR review checks, by an agent or a person. Requirement ids refer to [requirements-and-ux.md](requirements-and-ux.md). Sections 1 to 3 block the merge.

## 1. Patient safety

- Red flags are checked on typed text before any model call, and again on the returned ids (E3). A spoken answer is the one exception: the matcher runs on the transcript Gemini returns before any answer is used, and a failed or timed-out call falls back to tapping or typing. Any other path that reaches the Gemini client first is a blocker.
- Plain Dart decides the red flags, the next question and the outcome: the red-flag matcher, then the differential engine over the presentation's table, then the card builder. The model never picks a question, a branch or a cause, and never judges a red flag (R4, T3).
- No model-written text reaches the screen; every patient-facing string comes from the content bundle or ARB files.
- Returned question ids and answer values are checked against the presentation's question bank, and any pair not in it is dropped (C5). An uncertain answer is asked again; a question still uncertain after that, or answered "I am not sure", goes in the engine's `unsure` set, is never asked again and gives no evidence (C6). The question cap routes to the more cautious band (C11).
- The possible-causes line (D9): clinician labels only, two or three causes, never one, behind a tap with the disclaimer, never on the emergency card, an emergency-band card or the not-covered card, and off unless the presentation's `show_possible_causes` is true. Only the card builder applies the switch. The card builder and the outcome screen both apply the count (two or three distinct labels) and keep the line off the emergency-band and not-covered cards; a change to one changes the other. The tap and the disclaimer are the outcome screen's alone.
- Same inputs give the same questions and card (T4): no randomness, clock or network state in the engine.
- The emergency card and 1990 button work offline and never wait on a model call (E1–E3).
- Card text names no condition as a conclusion, and gives no medicine, dose, diet or fluid advice (D3).
- Facility details come only from directory rows (D5); synthetic rows are labelled in the UI (F3).
- Clinical content (`content/redflags.yaml`, `content/not-covered.yaml`, `content/pathways/`, `content/vocabulary/`, `content/scenarios/`, `content/tips/`) is an M1 prototype, not clinically reviewed. The list is the one in AGENTS.md (Writing content): a comment citing the source (document, year, section) sits beside each red-flag rule, each cause (its band, service, test and warning signs), each evidence row, the not-covered card and each scenario's `expect`, and each tip names its `source`. Compare each with what it cites. Anything on that list that is uncited, or goes beyond its source, is a blocker. A citation without document, year and section, or to a source the reviewer can't open, counts as uncited. Question text, answer labels, synonyms, match patterns and translations need no source. Each pathway, `redflags.yaml` and `not-covered.yaml` has `reviewed_by` reading `Not clinically reviewed: M1 prototype, drafted from <source>`, naming its sources (T2); no other file carries it. `show_possible_causes` stays false in every presentation (D9).
- Every screen that gives health advice (the outcome card, the not-covered card, the tips screen) says, in three languages, that this is a prototype and a doctor has not checked the advice. Neither the emergency card nor an outcome card in the emergency band does (D10).

## 2. Privacy

- In the app, only `app/lib/gemini/` calls Gemini, and its request builder assembles every request.
- A request carries only the answer, language, age band, sex, the current question as a hint, the bank's question ids and answer values, and the bank's reviewed question text, answer labels and synonyms (X1, X2, C4). Never name, phone, email, uid, the Firebase ID token, profile id, device id, year of birth or history. The header allowlist in `app/lib/gemini/header_filter.dart` drops the ID token the SDK attaches; a change that lets it through is a blocker.
- Profile and sessions stay on the phone (P4, X3); no new network calls, analytics or logs that could carry them. Voice clips are deleted after the call.
- No secrets committed (the two Firebase config files are fine).

## 3. Scope

- The PR closes one `task` issue and changes only its Owned paths plus the shared-file exceptions in AGENTS.md (own dependency lines, own prefixed ARB keys), unless labelled `contract-change`. A task that replaces a placeholder screen may also make the edit in `app/test/app/` that the replacement forces, and says so in its PR.
- `app/assets/content.json` isn't committed. The PR description lists the AI tools used (V4).

## 4. Language and accessibility

- New strings exist in Sinhala, Tamil and English (L1), human-translated (L5). Layouts wrap for longer Sinhala and Tamil text.
- In clinical content, si and ta may be agent drafts until a native speaker checks them (#50), marked as such at the top of the file; L5 stays open until then.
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
