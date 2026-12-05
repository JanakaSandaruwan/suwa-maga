# Suwa Maga app

The Flutter app for Android and iPhone. Read `AGENTS.md` and `docs/workflow.md` first: they say
which task owns which folder under `lib/`.

```bash
flutter pub get      # also generates lib/l10n/gen/ from the ARB files
flutter analyze
flutter test
```

- `lib/core/contracts/`: the shared interfaces and the `content.json` shape. Change only in a
  `contract-change` PR.
- `lib/features/*/`: each screen starts as a placeholder from T02. The owning task replaces it,
  keeping the class name and constructor so the router needs no change.
- `lib/storage/stores.dart`: `createLanguageStore()`, which `main.dart` calls. It keeps the
  language in memory until T12 returns the on-device store there.
- `test/fakes/`: in-memory fakes of every contract, and `sampleContent()` for the sample bundle
  in `test/fixtures/content_sample.json` (sample text, not clinical content).
- `assets/content.json` is written by `tools/bundle` and never committed.
- `assets/fonts/`: Noto Sans Sinhala and Noto Sans Tamil, SIL Open Font License.
