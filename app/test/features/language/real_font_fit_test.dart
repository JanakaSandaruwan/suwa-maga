// Every app-bar title, every one-line button label and every one-line label
// or hint of a text field, measured in the bundled Sinhala and Tamil fonts,
// in the place the app gives it on a phone 360dp wide (L1, Q5).
//
// The other layout tests draw text in Flutter's test font, where every
// character is a square one em wide, so a width there is not a phone's. And
// two ways of not fitting throw no error for them to catch: an app-bar title
// or a field's label or hint too long for its place is cut with an ellipsis,
// and a button label too long for one line wraps to a second, which in the
// recording row leaves Cancel taller than Done beside it. So this test loads
// the real fonts, opens each screen as the app draws it, and measures.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/assessment/voice_input.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';
import 'package:suwa_maga/features/directory/directory_screen.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';
import 'package:suwa_maga/features/outcome/doctor_summary_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/tips/tips_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import '../assessment/assessment_test_support.dart'
    show FakeMicrophone, pumpAssessment, samplePresentation, tempRoot;
import '../directory/harness.dart' show pumpScreen, sampleWith;
import '../emergency/harness.dart' show facility, text;
import '../onboarding/onboarding_test_support.dart'
    show fakeOnboarding, launch, phone, signedIn, thisYear, usePhone;
import '../outcome/cards.dart' show causeA, causeB, outcomeCard;
import 'bundled_fonts.dart';
import 'translations.dart' as translations;

/// The app strings an app bar shows as its title.
const titles = {'common_app_name', 'profile_title'};

/// The one-line button labels: every app string that labels a button, apart
/// from [wrappingChoices], [wrappingLabels] and [appBarActions]. Keys with
/// the same text in a language are measured together, wherever either is
/// drawn.
const labels = {
  'assessment_cancel',
  'assessment_done',
  'assessment_speak_instead',
  'auth_change_number',
  'auth_confirm',
  'auth_google',
  'auth_resend',
  'auth_send_code',
  'check_change',
  'check_confirm',
  'common_back',
  'common_call_1990_now',
  'directory_open_in_maps',
  'emergency_back_to_app',
  'home_health_tips',
  'home_profile',
  'language_english',
  'language_sinhala',
  'language_tamil',
  'outcome_back_to_start',
  'outcome_open_in_maps',
  'outcome_other_places',
  'outcome_show_doctor',
  'outcome_start_again',
  'profile_done',
  'profile_female',
  'profile_male',
  'profile_next',
  'profile_no',
  'profile_save',
  'profile_yes',
};

/// App strings in the assessment's choice buttons, which are written to wrap
/// as the content's own labels and answers do in the same buttons (C2): "I am
/// not sure" under a question's answers, and "Something else" with its hint
/// under the home screen's presentations. They are not one-line labels and
/// are not measured. The layout tests draw them, wrapped.
const wrappingChoices = {
  'home_something_else',
  'home_something_else_hint',
  'question_not_sure',
};

/// The labels of the button that opens and closes the possible-causes line
/// (D9), which are written to wrap. In Tamil each is wider than the button
/// at 360dp (#148): no shorter wording found keeps "see" or "hide",
/// "possible" and "causes" together, and the hedge must not be lost on this
/// line. So the label takes a second line and the button grows; nothing is
/// cut. They are not one-line labels and are not measured here. The walk
/// checks that each is drawn, on a button, with no line limit, and
/// `test/features/outcome/possible_causes_layout_test.dart` draws them in
/// the bundled fonts and expects every line whole. A wording that fits on
/// one line in every language belongs in [labels] again; that test says so
/// when the Tamil one does.
const wrappingLabels = {
  'outcome_possible_causes_hide',
  'outcome_possible_causes_show',
};

/// The one button label with no room of its own to compare with: the short
/// 1990 button in the app bar. An app bar lets its actions take the width
/// they ask for, so this label is allowed any width and a comparison with
/// that could never fail. What bounds the actions is the bar: if they
/// outgrew it, their row would overflow, and [Walk.measure] expects no such
/// error on any screen. So the walk checks that this label is drawn, in an
/// app bar, and compares nothing. Every label in [labels] must have a limit.
const appBarActions = {'common_call_1990'};

/// The app strings a text field shows on one line, as its label or its hint.
/// Like a title, one too long for its field is cut with "…" and throws
/// nothing.
const fieldTexts = {
  'auth_code_label',
  'auth_number_hint',
  'auth_number_label',
  'profile_birth_year_hint',
  'profile_row_birth_year',
  'profile_row_name',
};

/// The hint of the question screen's answer field. The field grows to four
/// lines and its hint wraps with it, so it is not a one-line text and is
/// not measured.
const wrappingHints = {'question_type_answer'};

/// One-line labels that are wider than their place today and are reported
/// in an issue, not reworded, by language. None today: the two Tamil labels
/// #148 reported are in [wrappingLabels] since the possible-causes line was
/// switched on (T69, #158). A label listed here must still be too wide, so
/// the entry goes when the label fits.
const reportedTooWide = <AppLanguage, Set<String>>{};

/// An app string as a screen drew it.
class Measured {
  const Measured({
    required this.place,
    required this.keys,
    required this.text,
    required this.needs,
    required this.room,
  });

  /// The screen, and the step of it.
  final String place;

  /// The keys in [titles], [labels] or [fieldTexts] with this text.
  final Set<String> keys;
  final String text;

  /// The width the text takes on one line, in dp.
  final double needs;

  /// The width its place gives it, in dp.
  final double room;

  bool get tooWide => needs > room;

  String get line =>
      '${keys.join(' / ')} "$text" needs ${needs.toStringAsFixed(1)}dp on '
      'one line; $place gives it ${room.toStringAsFixed(1)}dp';
}

/// Opens every screen in one language and measures the titles, button labels
/// and field texts it finds on the way.
class Walk {
  Walk(this.tester, this.language)
    : strings = lookupAppLocalizations(Locale(language.code)) {
    final arb = translations.readArb(language.code);
    for (final MapEntry(:key, :value) in arb.entries) {
      if (!key.startsWith('@') && value is String) {
        (_keysOf[value] ??= {}).add(key);
      }
    }
  }

  final WidgetTester tester;
  final AppLanguage language;
  final AppLocalizations strings;

  /// The keys of each app string, by its text in [language].
  final _keysOf = <String, Set<String>>{};

  final titlesMeasured = <Measured>[];
  final labelsMeasured = <Measured>[];
  final fieldsMeasured = <Measured>[];

  /// The [appBarActions] found, each in an app bar.
  final appBarActionsSeen = <String>{};

  /// The [wrappingLabels] found, each on a button with no line limit.
  final wrappingLabelsSeen = <String>{};

  /// App strings found on a button or in a field that no list above names.
  final unlisted = <String>{};

  /// Measures the app-bar title, every one-line button label and every
  /// one-line field text on screen, and expects nothing to have overflowed
  /// in getting there.
  void measure(String place) {
    expect(tester.takeException(), isNull, reason: place);

    for (final bar in tester.widgetList<AppBar>(find.byType(AppBar))) {
      final title = bar.title;
      if (title == null) continue;
      final drawn = find.descendant(
        of: find.byWidget(title),
        matching: find.byType(RichText),
      );
      final element = drawn.evaluate().single;
      final keys = _keys(element).intersection(titles);
      expect(keys, isNotEmpty, reason: '$place: a title this test knows');
      titlesMeasured.add(_measured('$place, the app-bar title', keys, element));
    }

    final onButtons = find.descendant(
      of: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      matching: find.byType(RichText),
    );
    for (final element in onButtons.evaluate()) {
      // Not an app string: text from the content, a language code, an icon.
      final keys = _keys(element);
      if (keys.isEmpty) continue;
      if (keys.intersection(wrappingChoices).isNotEmpty) continue;
      final wrapping = keys.intersection(wrappingLabels);
      if (wrapping.isNotEmpty) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(
          paragraph.maxLines == null &&
              paragraph.softWrap &&
              paragraph.overflow != TextOverflow.ellipsis,
          isTrue,
          reason: '$place: $wrapping is held to one line or cut now',
        );
        wrappingLabelsSeen.addAll(wrapping);
        continue;
      }
      final inBar = keys.intersection(appBarActions);
      if (inBar.isNotEmpty) {
        final measured = _measured(place, inBar, element);
        expect(
          element.findAncestorWidgetOfExactType<AppBar>(),
          isNotNull,
          reason: '${measured.line}: outside an app bar, so one of labels',
        );
        expect(
          measured.room,
          double.infinity,
          reason: '${measured.line}: it has a limit now, so one of labels',
        );
        appBarActionsSeen.addAll(inBar);
        continue;
      }
      final known = keys.intersection(labels);
      if (known.isEmpty) {
        unlisted.addAll(keys);
        continue;
      }
      final measured = _measured(place, known, element);
      expect(
        measured.room.isFinite,
        isTrue,
        reason: '${measured.line}: no limit, so nothing to compare with',
      );
      labelsMeasured.add(measured);
    }

    final inFields = find.descendant(
      of: find.byType(InputDecorator),
      matching: find.byType(RichText),
    );
    for (final element in inFields.evaluate()) {
      // Not an app string: an icon. What was typed is not drawn as a text.
      final keys = _keys(element);
      if (keys.isEmpty) continue;
      final paragraph = element.renderObject! as RenderParagraph;
      // A label has no line limit and is cut at its first line; a hint has
      // the field's own line limit.
      final oneLine =
          paragraph.maxLines == 1 ||
          (paragraph.maxLines == null &&
              paragraph.overflow == TextOverflow.ellipsis);
      if (keys.intersection(wrappingHints).isNotEmpty) {
        expect(oneLine, isFalse, reason: '$place: $keys is on one line now');
        continue;
      }
      final known = keys.intersection(fieldTexts);
      if (known.isEmpty) {
        unlisted.addAll(keys);
        continue;
      }
      expect(oneLine, isTrue, reason: '$place: $known wraps now');
      fieldsMeasured.add(_measured('$place, the field', known, element));
    }
  }

  Set<String> _keys(Element element) =>
      _keysOf[(element.widget as RichText).text.toPlainText()] ?? const {};

  /// What the text at [element] needs and has. The room is the most width
  /// its parent allows it: what is left of the app bar beside the back arrow
  /// and the buttons, of a button inside its padding and icon, or of a field
  /// inside its border. A field's label is laid out at full size and drawn
  /// at three quarters once it floats above the field, with a limit a third
  /// larger to match, so the comparison is the same either way.
  Measured _measured(String place, Set<String> keys, Element element) {
    final paragraph = element.renderObject! as RenderParagraph;
    return Measured(
      place: place,
      keys: keys,
      text: paragraph.text.toPlainText(),
      needs: paragraph.getMaxIntrinsicWidth(double.infinity),
      room: paragraph.constraints.maxWidth,
    );
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> type(String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  /// A recorder that records nothing real.
  VoiceClipRecorder _recorder() =>
      VoiceClipRecorder(microphone: FakeMicrophone(), tempRoot: tempRoot());

  /// The language screen, as on a first launch.
  Future<void> languageScreen() async {
    usePhone(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      SuwaMagaApp(initialLocation: Routes.language, initialLanguage: language),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LanguageScreen), findsOneWidget);
    measure('the language screen');
  }

  /// Sign-in: the number, then the code.
  Future<void> signIn() async {
    usePhone(tester);
    await launch(
      tester,
      onboarding: fakeOnboarding(),
      languages: InMemoryLanguageStore(language),
    );
    expect(find.byType(SignInScreen), findsOneWidget);
    measure('sign-in, the number');

    await type('0771234567');
    await tap(find.text(strings.auth_send_code));
    expect(find.text(strings.auth_code_title), findsOneWidget);
    measure('sign-in, the code');
  }

  /// The profile: a new one's four questions, then the saved one, opened
  /// over home beside a back arrow, and one answer being changed.
  Future<void> profile() async {
    usePhone(tester);
    await launch(
      tester,
      onboarding: fakeOnboarding(signedIn: signedIn),
      languages: InMemoryLanguageStore(language),
    );
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    measure('the profile, the name');

    await type('Kamala');
    await tap(find.text(strings.profile_next));
    measure('the profile, the year of birth');

    await type('${thisYear - 30}');
    await tap(find.text(strings.profile_next));
    measure('the profile, female or male');

    await tap(find.text(strings.profile_female));
    measure('the profile, pregnant');

    await tap(find.text(strings.profile_yes));
    GoRouter.of(tester.element(find.byType(HomeScreen))).push(Routes.profile);
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    measure('the saved profile, beside a back arrow');

    await tap(find.text(strings.profile_row_name));
    measure('the profile, an answer being changed');
  }

  /// Home, then the recording row on it.
  Future<void> home() async {
    await pumpAssessment(
      tester,
      HomeView(
        model: HomeModel(
          presentations: sampleContent().presentations,
          onChoose: (_, _) {},
          onSomethingElse: (_) {},
          onSpoken: (_, _) {},
        ),
        recorder: _recorder(),
      ),
      language: language,
      size: phone,
    );
    measure('home');

    await tap(find.text(strings.assessment_speak_instead));
    expect(find.byType(VoicePanel), findsOneWidget);
    measure('home, the recording row');
  }

  /// A question, then the recording row on it: Cancel beside Done.
  Future<void> question() async {
    await pumpAssessment(
      tester,
      QuestionView(
        model: QuestionModel(
          question: samplePresentation().question('q_days'),
          number: 1,
          onAnswer: (_, _, _) {},
          onNotSure: (_, _) {},
          onTyped: (_, _) {},
          onWarningSign: (_, _) {},
          onSpoken: (_, _) {},
          onBack: (_) {},
        ),
        recorder: _recorder(),
      ),
      language: language,
      size: phone,
    );
    measure('the question screen');

    await tap(find.byTooltip(strings.assessment_speak));
    expect(find.byType(VoicePanel), findsOneWidget);
    measure('the question screen, the recording row');
  }

  /// The check screen, then one answer being changed on it.
  Future<void> check() async {
    final presentation = samplePresentation();
    await pumpAssessment(
      tester,
      CheckView(
        model: CheckModel(
          presentation: presentation,
          answers: const {'q_days': '3_plus', 'q_rash': 'yes'},
          asked: const {'q_screen_bleeding', 'q_days'},
          unsure: const {},
          age: 42,
          sex: Sex.female,
          onConfirm: (_) {},
          onFix: (_, _, _) {},
          onFixNotSure: (_, _) {},
          onChangeProblem: (_) {},
          onProfileClosed: (_) {},
          onBack: (_) {},
        ),
      ),
      language: language,
      size: phone,
    );
    measure('the check screen');

    await tap(find.text(presentation.question('q_days')!.label.of(language)));
    expect(find.text(strings.assessment_cancel), findsOneWidget);
    measure('the check screen, an answer being changed');
  }

  /// The outcome card with its possible-causes line closed and open, the
  /// summary for the doctor, and the screen with no card.
  Future<void> outcome() async {
    await pumpScreen(
      tester,
      OutcomeScreen(
        card: outcomeCard(
          facilities: [
            facility('opd_1', mapsUrl: 'https://maps.example.invalid/opd_1'),
            facility('opd_2'),
          ],
          possibleCauses: [causeA, causeB],
        ),
      ),
      language: language,
      size: phone,
    );
    measure('the outcome card');

    await tap(find.text(strings.outcome_possible_causes_show));
    measure('the outcome card, possible causes open');

    await tap(find.text(strings.outcome_show_doctor));
    expect(find.byType(DoctorSummaryScreen), findsOneWidget);
    measure('the summary for the doctor');

    await pumpScreen(
      tester,
      const OutcomeScreen(),
      language: language,
      size: phone,
    );
    measure('the outcome screen with no card');
  }

  /// The emergency card, the directory and the tips.
  Future<void> emergencyDirectoryAndTips() async {
    final unit = facility(
      'etu_1',
      services: ['etu'],
      mapsUrl: 'https://maps.example.invalid/etu_1',
    );
    await pumpScreen(
      tester,
      EmergencyScreen(
        card: EmergencyCard(reason: text('a stiff neck'), facilities: [unit]),
      ),
      language: language,
      size: phone,
    );
    measure('the emergency card');

    await pumpScreen(
      tester,
      DirectoryScreen(content: sampleWith(directory: [unit])),
      language: language,
      size: phone,
    );
    measure('the directory');

    await pumpScreen(
      tester,
      TipsScreen(content: sampleContent()),
      language: language,
      size: phone,
    );
    measure('the tips');
  }
}

/// The width of [text] on one line, as the theme's text draws it at
/// [fontSize].
double _width(String text, {required double fontSize}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: buildTheme().textTheme.bodyMedium!.copyWith(fontSize: fontSize),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  // Without this, a font that failed to load would leave every width below
  // the test font's, and the test would measure squares.
  test('text is measured in the bundled fonts, not the test font', () {
    const em = 100.0;
    for (final sample in ['සිංහල', 'தமிழ்', 'Suwa Maga 1990']) {
      final squares = sample.runes.length * em;
      expect(
        _width(sample, fontSize: em),
        lessThan(squares * 0.8),
        reason: '"$sample" would be $squares wide in the test font',
      );
    }
    // Each script from its own font: neither font has the other's letters.
    expect(
      _width('ක', fontSize: em),
      isNot(moreOrLessEquals(_width('க', fontSize: em))),
    );
    // A letter no loaded font has is drawn as an empty box, 0.6em wide:
    // under the limit above, and the same for every letter. Real letters
    // differ, a narrow one from a wide one, in Sinhala, Tamil and Latin.
    // The Latin ones come from Noto Sans Sinhala (see loadBundledFonts).
    for (final (narrow, wide) in [('ර', 'ණ'), ('ர', 'ண'), ('i', 'W')]) {
      expect(
        _width(wide, fontSize: em),
        greaterThan(_width(narrow, fontSize: em)),
        reason: '"$narrow" and "$wide" are drawn as empty boxes',
      );
    }
  });

  for (final language in [AppLanguage.si, AppLanguage.ta]) {
    testWidgets('every app-bar title, one-line button label and field text '
        'fits its place at 360dp in the bundled fonts (${language.name})', (
      tester,
    ) async {
      final walk = Walk(tester, language);
      await walk.languageScreen();
      await walk.signIn();
      await walk.profile();
      await walk.home();
      await walk.question();
      await walk.check();
      await walk.outcome();
      await walk.emergencyDirectoryAndTips();

      // Every title, label and field text this test lists was drawn and
      // measured, and no button or field showed an app string it does not
      // list.
      expect({for (final m in walk.titlesMeasured) ...m.keys}, titles);
      expect({for (final m in walk.labelsMeasured) ...m.keys}, labels);
      expect({for (final m in walk.fieldsMeasured) ...m.keys}, fieldTexts);
      expect(walk.appBarActionsSeen, appBarActions);
      expect(walk.wrappingLabelsSeen, wrappingLabels);
      expect(walk.unlisted, isEmpty, reason: 'in none of this test\'s lists');

      final reported = reportedTooWide[language] ?? const <String>{};
      bool isReported(Measured m) => m.keys.any(reported.contains);

      expect(
        [
          for (final m in walk.titlesMeasured)
            if (m.tooWide) m.line,
        ],
        isEmpty,
        reason: 'an app-bar title wider than its place is cut with "…"',
      );
      expect(
        {
          for (final m in walk.fieldsMeasured)
            if (m.tooWide) m.line,
        },
        isEmpty,
        reason: 'a label or hint wider than its field is cut with "…"',
      );
      expect(
        {
          for (final m in walk.labelsMeasured)
            if (m.tooWide && !isReported(m)) m.line,
        },
        isEmpty,
        reason: 'a button label wider than its place wraps to a second line',
      );
      expect(
        {
          for (final m in walk.labelsMeasured)
            if (m.tooWide && isReported(m)) ...m.keys,
        },
        reported,
        reason: 'a label in reportedTooWide fits now: take it off the list',
      );
    });
  }
}
