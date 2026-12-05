# Review checklist

What every PR review checks, by an agent or a person. Requirement ids refer to [requirements-and-ux.md](requirements-and-ux.md). Sections 1 to 3 block the merge.

## 1. Patient safety

- Red flags are checked on the raw answer before any model call, and again on the returned ids (E3). Any path that reaches the Gemini client first is a blocker.
- Red flags, tree branches and the urgency band are decided by plain Dart, never the model (R4, T3).
- No model-written text reaches the screen; every patient-facing string comes from the content bundle or ARB files.
- Returned ids are checked against the vocabulary; unknown ids are dropped (C5). Uncertain answers are asked again (C6); the question cap routes to the more cautious band (C11).
- Same inputs give the same card (T4): no randomness, clock or network state in the engine.
- The emergency card and 1990 button work offline and never wait on a model call (E1–E3).
- Card text names no condition as a conclusion, and gives no medicine, dose, diet or fluid advice (D3).
- Facility details come only from directory rows (D5); synthetic rows are labelled in the UI (F3).

## 2. Privacy

- Only the request builder in `app/lib/gemini/` calls Gemini.
- A request carries only the answer, language, age band, sex and allowed ids (X1, X2). Never name, phone, email, uid, profile id, device id, year of birth or history.
- Profile and sessions stay on the phone (P4, X3); no new network calls, analytics or logs that could carry them. Voice clips are deleted after the call.
- No secrets committed (the two Firebase config files are fine).

## 3. Scope

- The PR closes one `task` issue and changes only its Owned paths, unless labelled `contract-change`.
- Shared-file rules in AGENTS.md are followed; `app/assets/content.json` isn't committed.

## 4. Language and accessibility

- New strings exist in Sinhala, Tamil and English (L1), human-translated (L5). Layouts wrap for longer Sinhala and Tamil text.
- Tap targets at least 48dp (Q7); urgency shown by a word and a shape, not colour alone (Q8); one decision per screen.

## 5. Code

- Engine, request builder and bundler rules have tests. `flutter analyze` is clean.
- Simplest thing that meets the requirement; no M2 features. Skip formatting nits.
