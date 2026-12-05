// The check screen's profile line in the app, with the flow above it as
// main.dart wires it and the real profile screen (T12): the patient opens
// their saved profile mid-interview, changes an answer, and comes back to the
// check screen with the interview as they left it (P3). The 1990 button is on
// every screen on the way (E1).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/flow/assessment_flow.dart';

import '../../flow/flow_support.dart'
    show LoggingEngine, ScriptedExtractor, flowContent;
import '../onboarding/onboarding_test_support.dart'
    show FakeUrlOpener, english, fakeOnboarding, manOf40, signedIn, thisYear;

/// The app over the flow tests' content, for a man of 40 with his profile
/// saved: Fever, "Any bleeding?" no, "How many days?" under 3 days, then the
/// check screen.
class _App {
  _App() {
    flow = AssessmentFlow(
      content: content,
      redFlags: ContentRedFlagMatcher(content.redFlags.rules),
      engine: engine,
      cards: ContentCardBuilder(content),
      extractor: model,
      profiles: onboarding.profiles,
      year: () => thisYear,
    );
  }

  final Onboarding onboarding = fakeOnboarding(
    signedIn: signedIn,
    profile: manOf40(),
  );
  final content = flowContent();
  final log = <String>[];
  late final engine = LoggingEngine(TableDifferentialEngine(content), log);
  late final model = ScriptedExtractor(log);
  late final AssessmentFlow flow;

  /// The lines the check screen plays back for this interview.
  static const lines = [
    'Fever',
    'Label q_bleeding',
    'No',
    'Label q_days',
    'Under 3 days',
    'From your profile',
    'Age 40, male',
  ];

  Future<void> toCheck(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: FakeUrlOpener(),
        child: AssessmentScope(
          driver: flow,
          child: SuwaMagaApp(onboarding: onboarding),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tap(tester, 'Fever');
    expect(find.text('Any bleeding?'), findsOneWidget);
    await tap(tester, 'No');
    expect(find.text('How many days of fever?'), findsOneWidget);
    await tap(tester, 'Under 3 days');
    expect(find.byType(CheckView), findsOneWidget);
    expectLines();
  }

  void expectLines() {
    for (final text in lines) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  }
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void expect1990() =>
    expect(find.byType(Call1990Button), findsOneWidget, reason: 'E1');

void main() {
  testWidgets('a patient opens their profile from the check screen, changes '
      'an answer, and Done brings back the check screen with the interview '
      'as it was (P3, E1)', (tester) async {
    final app = _App();
    await app.toCheck(tester);
    final engineCalls = app.engine.inputs.length;
    expect1990();

    await tap(tester, 'Age 40, male');
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(CheckView), findsNothing);
    expect(find.text(english.profile_edit_hint), findsOneWidget);
    expect1990();

    await tap(tester, 'Sunil Perera');
    expect(find.text(english.profile_name_title), findsOneWidget);
    expect1990();
    await tester.enterText(find.byType(TextField), 'Sunil Silva');
    await tap(tester, english.profile_save);
    expect(find.text('Sunil Silva'), findsOneWidget, reason: 'the summary');
    expect((await app.onboarding.profiles.load())?.name, 'Sunil Silva');
    expect1990();

    await tap(tester, english.profile_done);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(find.byType(CheckView), findsOneWidget);
    app.expectLines();
    expect1990();
    expect(
      app.engine.inputs,
      hasLength(engineCalls),
      reason: 'the interview is kept, not run again',
    );

    // And it carries on from there.
    await tap(tester, english.check_confirm);
    expect(find.byType(OutcomeScreen), findsOneWidget);
    expect(app.model.requests, isEmpty, reason: 'buttons only');
  });

  testWidgets('the phone\'s back, or the app bar\'s, from the profile is the '
      'check screen as it was too', (tester) async {
    final app = _App();
    await app.toCheck(tester);

    await tap(tester, 'Age 40, male');
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CheckView), findsOneWidget);
    app.expectLines();

    await tap(tester, 'Age 40, male');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(CheckView), findsOneWidget);
    expect(find.byType(QuestionView), findsNothing);
    app.expectLines();
  });
}
