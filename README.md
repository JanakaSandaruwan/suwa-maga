# Suwa Maga — patient companion app

A patient companion app for Sri Lanka, built for the [DevFest Sri Lanka hackathon](https://hack.devfest.lk). It asks someone who feels unwell how they feel, and says how soon to be seen and where to go.

The first milestone (M1) is a working prototype, shown on video, due **10 December 2026**.

**It is a prototype, and it must not be used by real patients.**

- No clinician has reviewed the clinical content. An AI coding agent drafted it from public sources, which each file cites.
- The Sinhala and Tamil are an AI agent's drafts. No native speaker has read them.
- Every hospital listing is an example. The clinic details in it are not real.

## Run it

Steps 1 to 3 take a fresh clone to passing checks. They need no Firebase project, no key and no phone. Steps 4 to 6 are for building the app for a phone. The last part says what has been run so far and what has not.

### 1. What you need

- Git, and Flutter 3.50.1 or newer. `app/pubspec.yaml` asks for Dart 3.14.0 or newer, which Flutter 3.50.1 brings. `cloudbuild.yaml` pins 3.50.1 for CI, and the results below are from it; no other version has been tried.
- For the Android build: the Android SDK and a JDK. The Gradle build targets Java 17 (`app/android/app/build.gradle.kts`). This line is untried: there is no record of an Android build.
- For the iPhone build: a Mac with Xcode. CocoaPods is not needed, because the plugins come in through Swift Package Manager, which Xcode has built in.

### 2. Write the content bundle

From the repo root:

```bash
cd tools/bundle && flutter pub get && dart run bin/bundle.dart
```

This checks everything under `content/` and writes `app/assets/content.json`, which the app and its tests read. The file is never committed.

The last line it prints should be `Wrote …/app/assets/content.json: content version …, 2 presentations (0 errors, 0 warnings, 0 notices).` On any error it exits with 1 and names the file and the place in it.

Run it again before every app build, and whenever `content/` changes.

### 3. Run the checks

From `app/`:

```bash
flutter pub get
flutter analyze
flutter test
```

`flutter pub get` also writes the generated strings in `app/lib/l10n/gen/`. `flutter analyze` should end `No issues found!`, and `flutter test` should end `All tests passed!`. The tests take a few minutes: most of that time goes on running the scenarios in `content/scenarios/` through the app.

The bundler has its own checks: the same three commands from `tools/bundle/`.

### 4. Build the app

From `app/`, after step 2.

- **Android:** `flutter build apk`. **There is no record of anyone running this build.** The Mac the builds so far were made on has no Android SDK and no Java ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)), so expect the first run to need fixes.
- **iPhone:** builds go through Xcode on a Mac. `flutter build ios --simulator --debug` builds for the iPhone simulator, which needs no signing identity. This is the one build there is a record of. For a real iPhone, install the app from Xcode with an Apple ID; a free one works for a week at a time. There is no record of anyone doing that.

Both builds are meant to work from a fresh clone, with none of the files in step 5. The simulator build does. For the Android build there is no record either way.

### 5. The Firebase config

Only sign-in, and reading a typed answer with Gemini, need it. Both go through the team's Firebase project, and **its config is not in this repo and is never committed.** The config is two files, which hold the project's API keys:

| File | Where it goes on your machine |
| --- | --- |
| `google-services.json` | `app/android/app/google-services.json` |
| `GoogleService-Info.plist` | `app/ios/Runner/GoogleService-Info.plist` |

- **Getting them.** In the Firebase console, under Project settings, General, Your apps, download each app's config file. That needs access to the Firebase project, which a project owner gives. Put them at the two paths above, and build as usual. Git ignores both paths.
- **Getting them again.** The files change when Google sign-in is turned on in the console and when a SHA fingerprint is added. A machine then needs the two new files and nothing else.
- **Do not run `flutterfire configure` in the repo.** It writes two more files that hold the keys and the project's ids, and the app uses neither.
- **Never paste** a config file, a key or a token into an issue, a pull request, a commit message or a log.
- **Sign in by phone number for now.** On 8 Dec 2026 Google sign-in was not turned on in the team's Firebase project. Until it is, and the two files are replaced, the Google button cannot sign anyone in. What tapping it does on an iPhone build depends on the commit:
  - Before commit `8663a17`, the tap was expected to end the app ([#142](https://github.com/JanakaSandaruwan/suwa-maga/issues/142)). That was read from the plugin's sources, and not run.
  - Since `8663a17` (PR #151), when the plist has no client id, the tap is meant to show "Sign-in is not working right now" and leave the app running. Unit tests show that. There is no record of it tried on an iPhone or a simulator.
  - One case is still expected to end the app: a plist that has a client id but not the URL scheme that goes with it ([#150](https://github.com/JanakaSandaruwan/suwa-maga/issues/150)).

Someone outside the team would need a Firebase project of their own. `docs/architecture.md`, One-time setup, lists what the team's project has. There is no record of the app tried with another project.

### 6. The App Check debug token

The App Check debug tokens are not in the repo either. A project owner has them. Pass the one for the platform when building or running, by name:

- `--dart-define=APP_CHECK_DEBUG_TOKEN_ANDROID=<token>` or `--dart-define=APP_CHECK_DEBUG_TOKEN_IOS=<token>`.
- Or keep both under those names in `.env.firebase-dev` at the repo root and name that file: from `app/`, `--dart-define-from-file=../.env.firebase-dev`. The root `.gitignore` ignores it with its `.env.*` rule; `git check-ignore -v .env.firebase-dev` shows the rule.

Do not put a token in `.vscode/launch.json`, in a JSON file under `app/`, or in any other file git does not ignore. A build made with a token stays inside the team: whoever has the app can read the token out of it.

Steps 5 and 6 leave some cautions out. The full list is in `docs/architecture.md`, One-time setup: among them, what a run log or a build log can carry, and what a build made from a file that holds both tokens carries.

Today (8 Dec 2026) the app uses the App Check debug provider only, and enforcement is off. So App Check does not protect the project yet.

### 7. Without the Firebase config

A fresh clone has no Firebase config. That is enough for steps 2 to 4.

- The checks pass, with the two files or without them.
- The app is meant to build and run with Firebase not started: no sign-in and no typed or spoken answers, while the 1990 button, the emergency card, the tips and button-only assessments work. The first open goes language, profile, home.

### What has been run, and what has not

This table describes `main` at commit `8663a17`, on 8 Dec 2026. It is a snapshot of that commit and goes out of date with later work. The record that is kept current is [docs/submission/write-up.md](docs/submission/write-up.md), under "What works today": read that for anything later.

| What | State at `8663a17` |
| --- | --- |
| Steps 2 and 3 | Run from a fresh checkout with no Firebase config. The bundle is written with 0 errors, `flutter analyze` finds no issues, and `flutter test` and the bundler's own tests each end `All tests passed!`. |
| The iPhone simulator build | Run without the Firebase config. One pull request (#145) records a build with it, at an earlier commit. Nothing was launched: the Mac the builds ran on has no simulator runtime. |
| The Android build | **No record of one.** |
| The app started on a phone, an emulator or a simulator | **No record of it**, with the Firebase config or without it. |
| Sign-in, by phone number or by Google account | **No record of one.** Google sign-in is not turned on in the Firebase project. |
| A call to Gemini from the app | **No record of one.** The call is built, and its tests use a stand-in for the model. |
| The checks on Cloud Build | **No record of a run.** `cloudbuild.yaml` is written, and the trigger is not connected yet ([#4](https://github.com/JanakaSandaruwan/suwa-maga/issues/4)). |

## What's here

| Path | What it is |
| --- | --- |
| [app/](app/) | The Flutter app, one codebase for Android and iPhone. |
| [content/](content/) | The clinical content, as data: red flags, the two symptom tables, vocabulary, health tips, the hospital directory, the Gemini prompt and the test scenarios. |
| [tools/bundle/](tools/bundle/) | The content bundler. It checks `content/` and writes the bundle the app ships with (step 2). |
| [tools/eval/](tools/eval/) | The Gemini extraction eval. It sends each extraction scenario to Gemini on Vertex AI, and every scenario is one paid call. It needs a Google Cloud project and is not part of the steps above. No record shows it run against Gemini. The command is in `AGENTS.md`, Commands. |
| [cloudbuild.yaml](cloudbuild.yaml) | The checks Cloud Build is meant to run on every push: steps 2 and 3, with the bundler's own checks. No push runs them yet. |
| [docs/requirements-and-ux.md](docs/requirements-and-ux.md) | Requirements and UX: numbered requirements with milestones, actors, UX principles, key screens, acceptance criteria. This is the build contract. |
| [docs/architecture.md](docs/architecture.md) | M1 architecture: Flutter app for Android and iPhone, Firebase sign-in by phone or Google account, Gemini on Vertex AI through Firebase AI Logic, and where the safety logic lives. Its Deployment section has the one-time Firebase setup. |
| [docs/m2-clinic-alerts.md](docs/m2-clinic-alerts.md) | M2 design for clinic alerts: the clerk's four-button page, push and SMS alerts, reminders, dengue alerts. Not built for the hackathon. |
| [design/m1-app-ui.html](design/m1-app-ui.html) | The M1 app UI design. Open it in a browser. |
| [docs/workflow.md](docs/workflow.md) | How the team and its agents work in parallel: the task list, who owns which files, agent review, merging. |
| [docs/review-checklist.md](docs/review-checklist.md) | What every pull request review checks. |
| [docs/submission/](docs/submission/) | Drafts for the hackathon submission, for a person to edit: the write-up, the demo script, the AI tool list and the checklist of what only a person can do. |
| [docs/ai-tools/](docs/ai-tools/) | The log of AI tools used outside a pull request. |
| [AGENTS.md](AGENTS.md) | Rules every coding agent follows (Claude Code, Antigravity). |

Where the requirements and the design disagree, the requirements document wins.
