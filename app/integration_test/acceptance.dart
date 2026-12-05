/// The acceptance list as checks on the running app (T18), tapping the real
/// buttons the patient taps.
///
/// - On a phone or emulator (T19): `app_test.dart` runs these with
///   `flutter test integration_test/app_test.dart -d <device>`, over the
///   app's own content bundle. A build without a readable
///   `assets/content.json` fails the run: write it with `tools/bundle`
///   first. To run on the fixture bundle instead, add
///   `--dart-define=ACCEPTANCE_CONTENT=fixture`; nothing else switches to it.
/// - On the host, as widget tests: `test/scenarios/acceptance_widget_test.dart`
///   runs the same tests over the fixture bundle with `flutter test`.
///
/// Every interview is written against the content rather than fixed answers:
/// it reads the question on screen and taps an answer that keeps clear of
/// the red flags, or, in the red-flag test, the first one that fires. So the
/// same tests run on the real content once it lands.
///
/// "No network" is the model call failing, which is all the network an
/// assessment uses (Q3): the model here fails every call, as on a phone in
/// airplane mode, and the tests check the button path never calls it. T19
/// repeats them on a real phone with the network off. The 1990 button goes
/// to a recording opener, so no test dials.
///
/// Sign-in and the profile are the app's own (T12), with the profile kept in
/// memory. The sign-in gate is on only once Firebase has started (T03), as
/// in the app: on the host it is off, and first open goes language, profile,
/// home. Where it is on, first open stops at a real sign-in, which T19
/// checks on a phone.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/core/content/content_loader.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/assessment/assessment_layout.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/card_parts.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/outcome/urgency_banner.dart';
import 'package:suwa_maga/flow/assessment_flow.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:suwa_maga/profile/age.dart';

import '../test/fakes/in_memory_stores.dart';
import '../test/scenarios/support/fixture_content.dart';

/// The content the tests run on, and where it came from.
typedef AcceptanceContent = ({ContentBundle bundle, String source});

/// The presentation the interview tests walk (C9).
const acceptancePresentation = 'fever';

/// The app's own content bundle, as the phone has it, or the fixture bundle
/// only when run with `--dart-define=ACCEPTANCE_CONTENT=fixture`. Without
/// the define, a missing or unreadable bundle fails the run rather than
/// passing on the fixture. [loader] reads the app's assets unless a test
/// passes its own.
Future<AcceptanceContent> appContentOrFixture({ContentLoader? loader}) async {
  if (const String.fromEnvironment('ACCEPTANCE_CONTENT') == 'fixture') {
    return fixtureOnly();
  }
  try {
    final bundle = await (loader ?? ContentLoader()).load();
    return (bundle: bundle, source: 'app bundle');
  } catch (error) {
    throw StateError(
      'The build has no readable ${ContentLoader.assetPath} ($error). Run '
      'tools/bundle before building, or add '
      '--dart-define=ACCEPTANCE_CONTENT=fixture to run on the fixture '
      'bundle.',
    );
  }
}

Future<AcceptanceContent> fixtureOnly() async =>
    (bundle: fixtureContent(), source: 'fixture bundle');

/// The name of the typed-answer test, for [acceptanceTests]' `knownBugs`.
const typedAnswerOffline =
    'with no network, a typed answer asks the patient to tap instead, and '
    'the buttons still work (Q3, E3)';

/// Declares the acceptance tests. [surface] sets the screen size for host
/// runs; on a phone the phone's own is used. [knownBugs] maps a test's name
/// to the issue of a bug it finds, and skips that test with the link until
/// the bug is fixed.
void acceptanceTests({
  required Future<AcceptanceContent> Function() content,
  Size? surface,
  Map<String, String> knownBugs = const {},
}) {
  late AcceptanceContent loaded;
  setUpAll(() async {
    loaded = await content();
    debugPrint('Acceptance tests on the ${loaded.source}');
  });

  void acceptanceTest(String name, WidgetTesterCallback body) {
    final bug = knownBugs[name];
    testWidgets(name, (tester) async {
      if (bug != null) {
        markTestSkipped('Skipped for a known bug: $bug');
        return;
      }
      await body(tester);
    });
  }

  /// Opens the app with [language] saved, or none, and [profile] saved, or
  /// none.
  Future<_App> launch(
    WidgetTester tester, {
    AppLanguage? language = AppLanguage.en,
    Profile? profile = _App.patient,
  }) async {
    if (surface != null) {
      tester.view.physicalSize = surface;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final app = _App(
      loaded.bundle,
      InMemoryLanguageStore(language),
      InMemoryProfileStore(profile),
    );
    await app.start(tester);
    return app;
  }

  group('acceptance', () {
    acceptanceTest('first open: language, then the profile one question per '
        'screen, then home, with 1990 on every screen; the next launch opens '
        'on home in that language with the profile kept (L2, A3, P1, E1)', (
      tester,
    ) async {
      final app = await launch(tester, language: null, profile: null);
      // Not English, so opening in the chosen language shows.
      const chosen = AppLanguage.si;
      final l10n = _l10n(chosen);

      expect(find.byType(LanguageScreen), findsOneWidget);
      expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
      await app.tapText(tester, languageName(l10n, chosen));
      expect(app.languages.language, chosen);

      if (app.onboarding.requireSignIn) {
        // Only the host harness sets a surface; there the gate must be off,
        // so this test runs rather than skips.
        if (surface != null) {
          fail(
            'Firebase has started on the host, so the sign-in gate is on and '
            'first open would skip. Host runs must drive first open through '
            'the profile: start Firebase only in a test file of its own.',
          );
        }
        markTestSkipped(
          'Firebase has started (T03), so first open goes on to a real '
          'sign-in: sign-in is checked on a phone in T19.',
        );
        return;
      }

      // No Firebase (the host, or a build before T03): no sign-in gate.
      expect(find.byType(SignInScreen), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(app.localeOf(ProfileScreen), Locale(chosen.code), reason: 'L2');

      // One question per screen (A3, P1), with 1990 on each (E1).
      final patient = _App.patient;
      app.expectProfileStep(l10n.profile_name_title);
      await tester.enterText(find.byType(TextField), patient.name);
      await app.tapText(tester, l10n.profile_next);

      app.expectProfileStep(l10n.profile_birth_year_title);
      await tester.enterText(find.byType(TextField), '${patient.birthYear}');
      await app.tapText(tester, l10n.profile_next);

      app.expectProfileStep(l10n.profile_sex_title);
      await app.tapText(tester, l10n.profile_female);

      // Pregnancy only where it is relevant (P2).
      final asksPregnancy = pregnancyRelevant(
        patient.sex,
        patient.birthYear,
        year: DateTime.now().year,
      );
      if (asksPregnancy) {
        app.expectProfileStep(l10n.profile_pregnant_title);
        await app.tapText(tester, l10n.profile_no);
      }

      void expectSaved() {
        final saved = app.profiles.profile;
        expect(saved, isNotNull, reason: 'P1');
        expect(saved!.name, patient.name);
        expect(saved.birthYear, patient.birthYear);
        expect(saved.sex, patient.sex);
        expect(saved.pregnant, asksPregnancy ? isFalse : isNull);
      }

      expect(find.byType(ProfileScreen), findsNothing);
      app.expectHome(chosen);
      expectSaved();

      // The next launch opens on home in that language, with no language or
      // profile screen (L2, A3), and the profile kept (P1).
      await app.restart(tester);
      app.expectHome(chosen);
      expect(app.localeOf(HomeView), Locale(chosen.code), reason: 'L2');
      expect(find.byType(LanguageScreen), findsNothing);
      expect(find.byType(ProfileScreen), findsNothing);
      expectSaved();
      // An assessment starts on its first question, not on the profile: the
      // app has the profile (A3).
      await app.choose(tester, acceptancePresentation);
    });

    acceptanceTest(
      'with no network, a fever interview by buttons alone reaches '
      'an outcome card, with 1990 on every screen (Q3, C2, C3, E1)',
      (tester) async {
        final app = await launch(tester);
        await app.choose(tester, acceptancePresentation);

        var questions = 0;
        while (app.onQuestion) {
          questions++;
          final question = app.question;
          // Every declared answer is a button (C2), "I am not sure" too (C6),
          // and typing is there underneath (C3).
          for (final answer in question.answers) {
            expect(
              find.widgetWithText(ChoiceButton, answer.label.of(app.language)),
              findsOneWidget,
            );
          }
          expect(
            find.widgetWithText(
              ChoiceButton,
              _l10n(app.language).question_not_sure,
            ),
            findsOneWidget,
          );
          expect(find.byType(TextField), findsOneWidget);
          expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
          await app.tapAnswer(tester, app.safeAnswer());
          expect(questions, lessThan(40), reason: 'the interview must end');
        }

        expect(find.byType(CheckView), findsOneWidget);
        expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
        await app.tapText(tester, _l10n(app.language).check_confirm);

        expect(find.byType(OutcomeScreen), findsOneWidget);
        final card = app.card!;
        expect(card.band, isNot(UrgencyBand.emergency));
        final (title, _) = UrgencyBanner.words(_l10n(app.language), card.band);
        expect(find.text(title), findsOneWidget, reason: 'the urgency line');
        expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
        expect(
          app.model.calls,
          0,
          reason: 'the button path never calls the model',
        );
        expect(questions, greaterThan(0));
      },
    );

    acceptanceTest(typedAnswerOffline, (tester) async {
      final app = await launch(tester);
      await app.choose(tester, acceptancePresentation);
      final first = app.question;

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(app.model.calls, 1);
      expect(
        find.text(_l10n(app.language).assessment_notice_tap_or_type),
        findsOneWidget,
      );
      expect(app.question.id, first.id, reason: 'still on the same question');
      await app.tapAnswer(tester, app.safeAnswer());
      expect(app.onQuestion || app.onCheck, isTrue);
      expect(app.model.calls, 1);
    });

    acceptanceTest(
      'with no network, a red-flag answer gives the emergency card '
      'at once, and its 1990 button dials (R2, E1, E2, E3)',
      (tester) async {
        final app = await launch(tester);
        await app.choose(tester, acceptancePresentation);

        RedFlagRule? rule;
        for (var i = 0; i < 40 && app.onQuestion; i++) {
          final hit = app.redFlagAnswer();
          if (hit != null) {
            rule = hit.rule;
            await app.tapAnswer(tester, hit.answer);
            break;
          }
          await app.tapAnswer(tester, app.safeAnswer());
        }
        expect(
          rule,
          isNotNull,
          reason:
              'no answer on the $acceptancePresentation questions fires a red '
              'flag for an adult',
        );

        expect(find.byType(EmergencyScreen), findsOneWidget);
        final l10n = _l10n(app.language);
        expect(find.text(l10n.emergency_title), findsOneWidget);
        expect(
          find.text(l10n.emergency_reason(rule!.reason.of(app.language))),
          findsOneWidget,
        );
        expect(find.text(l10n.emergency_works_offline), findsOneWidget);
        await app.tapText(tester, l10n.common_call_1990_now);
        expect(app.dialler.opened, [Call1990Button.number]);
        expect(app.model.calls, 0);
      },
    );

    acceptanceTest('Back mid-interview goes to the question before, then home, '
        'from the screen\'s Back and the phone\'s', (tester) async {
      final app = await launch(tester);
      await app.choose(tester, acceptancePresentation);
      final first = app.question;
      final firstText = first.text.of(app.language);
      await app.tapAnswer(tester, app.safeAnswer());
      expect(
        app.onQuestion,
        isTrue,
        reason: 'the interview needs a second question to test Back',
      );
      expect(app.number, 2);

      await app.tapText(tester, _l10n(app.language).common_back);
      expect(app.question.id, first.id);
      expect(app.number, 1);
      expect(find.text(firstText), findsOneWidget);

      await app.tapAnswer(tester, app.safeAnswer());
      expect(app.number, 2);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(app.question.id, first.id);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      app.expectHome(app.language);
    });

    acceptanceTest(
      'the language changes from home and mid-interview, keeps the '
      'question and its place, and is saved (L1, L3)',
      (tester) async {
        final app = await launch(tester);
        app.expectHome(AppLanguage.en);

        await app.changeLanguage(tester, AppLanguage.si);
        app.expectHome(AppLanguage.si);
        expect(app.languages.language, AppLanguage.si);

        await app.choose(tester, acceptancePresentation);
        await app.tapAnswer(tester, app.safeAnswer());
        expect(app.onQuestion, isTrue);
        final question = app.question;
        final number = app.number;
        expect(find.text(question.text.si), findsOneWidget);

        await app.changeLanguage(tester, AppLanguage.ta);
        expect(app.question.id, question.id);
        expect(app.number, number);
        expect(find.text(question.text.ta), findsOneWidget);
        for (final answer in question.answers) {
          expect(
            find.widgetWithText(ChoiceButton, answer.label.ta),
            findsOneWidget,
          );
        }
        expect(app.languages.language, AppLanguage.ta);
      },
    );
  });
}

AppLocalizations _l10n(AppLanguage language) =>
    lookupAppLocalizations(Locale(language.code));

/// The app as `main.dart` wires it, with the language and profile kept in
/// memory, a model that fails every call, and a 1990 button that records
/// instead of dialling.
class _App {
  _App(this.content, this.languages, this.profiles)
    : matcher = ContentRedFlagMatcher(content.redFlags.rules);

  final ContentBundle content;
  final InMemoryLanguageStore languages;
  final InMemoryProfileStore profiles;
  final ContentRedFlagMatcher matcher;
  final model = _NoNetwork();
  final dialler = _RecordingDialler();

  /// The patient: an adult woman, so no under-5 or 65+ red flags apply
  /// (R5). Saved before launch, except on first open, which fills it in.
  static const patient = Profile(
    name: 'Acceptance Patient',
    birthYear: 1990,
    sex: Sex.female,
  );
  static const ageBand = AgeBand.age18To64;
  static const _year = 2026;

  late AssessmentFlow _flow;

  /// Sign-in and the profile, as at this launch.
  late Onboarding onboarding;
  final _tapped = <String, String>{};

  Future<void> start(WidgetTester tester) async {
    _flow = AssessmentFlow(
      content: content,
      redFlags: matcher,
      engine: TableDifferentialEngine(content),
      cards: ContentCardBuilder(content),
      extractor: model,
      profiles: profiles,
      year: () => _year,
    );
    // The app's own onboarding (main.dart gets Onboarding.onPhone), so a
    // change there reaches these tests: its sign-in, its Google switch, and
    // its gate, on only once Firebase has started (T03). Only the profile
    // store is swapped, for the one the assessment reads.
    final phone = Onboarding.onPhone();
    onboarding = Onboarding(
      auth: phone.auth,
      profiles: profiles,
      google: phone.google,
      requireSignIn: phone.requireSignIn,
    );
    final app = await SuwaMagaApp.load(
      languageStore: languages,
      onboarding: onboarding,
    );
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: dialler,
        child: AssessmentScope(driver: _flow, child: app),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Closes the app and opens it again, as the patient would.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await start(tester);
  }

  /// The language the app is in: the one saved, or English before any.
  AppLanguage get language => languages.language ?? AppLanguage.en;

  bool get onQuestion => find.byType(QuestionView).evaluate().isNotEmpty;
  bool get onCheck => find.byType(CheckView).evaluate().isNotEmpty;

  Question get question => _flow.question!.question!;
  int get number => _flow.question!.number;

  /// The card the outcome screen shows, or null when it isn't showing.
  OutcomeCard? get card =>
      switch (find.byType(OutcomeScreen).evaluate().firstOrNull) {
        final element? => routeExtra<OutcomeCard>(element),
        null => null,
      };

  void expectHome(AppLanguage language) {
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
    final fever = content.presentation(acceptancePresentation);
    expect(
      fever,
      isNotNull,
      reason: 'C9: the bundle has $acceptancePresentation',
    );
    expect(find.text(fever!.label.of(language)), findsOneWidget);
  }

  /// The locale the screen of type [screen] is shown in.
  Locale localeOf(Type screen) =>
      Localizations.localeOf(find.byType(screen).evaluate().single);

  /// Checks the profile is on the step headed [title], with 1990 (E1).
  void expectProfileStep(String title) {
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String presentationId) async {
    _tapped.clear();
    final presentation = content.presentation(presentationId)!;
    await tapText(tester, presentation.label.of(language));
    expect(find.byType(QuestionView), findsOneWidget);
  }

  Future<void> tapAnswer(WidgetTester tester, AnswerOption answer) async {
    final id = question.id;
    final finder = find.widgetWithText(ChoiceButton, answer.label.of(language));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    _tapped[id] = answer.id;
  }

  /// The first answer to the question on screen that fires no red flag with
  /// the answers tapped so far.
  AnswerOption safeAnswer() {
    final q = question;
    for (final answer in q.answers) {
      final answers = {..._tapped, q.id: answer.id};
      if (matcher.matchAnswers(answers, ageBand: ageBand) == null) {
        return answer;
      }
    }
    throw StateError('Every answer to ${q.id} is a red flag');
  }

  /// The first answer to the question on screen that fires a red flag with
  /// the answers tapped so far, and the rule, or null.
  ({AnswerOption answer, RedFlagRule rule})? redFlagAnswer() {
    final q = question;
    for (final answer in q.answers) {
      final rule = matcher.matchAnswers({
        ..._tapped,
        q.id: answer.id,
      }, ageBand: ageBand);
      if (rule != null) return (answer: answer, rule: rule);
    }
    return null;
  }

  Future<void> changeLanguage(WidgetTester tester, AppLanguage to) async {
    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageScreen), findsOneWidget);
    await tapText(tester, languageName(_l10n(to), to));
    expect(find.byType(LanguageScreen), findsNothing);
  }
}

/// A phone with no network: every model call fails (Q3, E3).
class _NoNetwork implements AnswerExtractor {
  int calls = 0;

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) {
    calls++;
    return Future.error(const _Offline());
  }
}

class _Offline implements Exception {
  const _Offline();

  @override
  String toString() => 'No network';
}

/// Records what the 1990 button hands to the dialler, and never dials.
class _RecordingDialler implements UrlOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}
