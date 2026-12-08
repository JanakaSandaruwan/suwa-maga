# Suwa Maga app

The Flutter app for Android and iPhone. Read `AGENTS.md` and `docs/workflow.md` first: they say
which task owns which folder under `lib/`. The root `README.md`, "Run it", has the steps from a
fresh clone to a build.

```bash
flutter pub get      # also generates lib/l10n/gen/ from the ARB files
flutter analyze
flutter test
```

- `lib/core/contracts/`: the shared interfaces and the `content.json` shape. Change only in a
  `contract-change` PR.
- `lib/features/*/`: each screen started as a placeholder from T02, and its owning task replaced
  it, keeping the class name and constructor so the router needed no change. A screen that is
  opened without what it needs (no flow, no content) still shows `lib/app/placeholder_screen.dart`.
- `lib/storage/stores.dart`: `createLanguageStore()` and `createProfileStore()`, which `main.dart`
  calls, and `createSessionStore()`, which nothing in `lib/` calls yet. Each returns the on-device
  store.
- `test/fakes/`: in-memory fakes of every contract, and `sampleContent()` for the sample bundle
  in `test/fixtures/content_sample.json` (sample text, not clinical content).
- `assets/content.json` is written by `tools/bundle` and never committed.
- `assets/fonts/`: Noto Sans Sinhala and Noto Sans Tamil, SIL Open Font License.

## The `AI_TREE` build switch

Off by default. `lib/main.dart` reads it and nothing else does:

```bash
flutter run --dart-define=AI_TREE=true
```

With it on, Gemini writes the questions and the possible causes of a check: for fever and cough
after the hard-coded danger check, and for any other problem the patient types. Before Gemini's
questions the check asks once for a recent test report, which the patient photographs for Gemini
to read, or types (#163). With it off, none of the code below is reached. Write the content bundle
first: without its banned-terms lists the switch does nothing.

- `lib/main.dart`: makes the table generator, the danger check and the report reader, each only
  with the switch on, and with it on deletes a stale report photo file at start.
- `lib/flow/`: `assessment_flow.dart` runs both paths, and the report steps with them.
  `danger_check.dart` and `generated_tree.dart` are for the switch.
- `lib/gemini/`: besides answer extraction, the tree request (`table_*.dart`,
  `generated_table*.dart`, `gemini_table_generator.dart`) and the report request (`report_*.dart`,
  `gemini_report_reader.dart`).
- `lib/generated/`: the evaluator that runs a Gemini-written table. Plain Dart.
- `lib/report/` and `lib/features/report/`: the report photo, its frame and its crop
  (`report_photo_screen.dart` and what it uses), and the three report screens the flow shows on
  the question route: the report question and the wait for a read (`report_step_view.dart`) and
  the values screen (`report_values_view.dart`), from the models in `report_step.dart`. The report
  question opens the photo screen; no route was added (#163, PR #193).

Nobody has run a build with the switch on, on a phone, and nobody has opened the camera from the
app. Tests cover part of this code: `test/gemini/` has the safety check on a reply, the conversion
and the tree request, and `test/report/` and `test/features/report/` have the report photo's phone
half. Nothing tests `lib/generated/`, `danger_check.dart`, `generated_tree.dart`, the flow with a
tree or a report, the card of a tree, the report question, the wait and the values screen, or the
report request and its reader (#175). `docs/architecture.md`, "Behind the `AI_TREE`
switch", says what the path does, what tests cover and what is not known.
