import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_layout.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import 'assessment_test_support.dart';

void main() {
  final presentation = samplePresentation();
  final fixes = <(String, String)>[];
  final notSure = <String>[];
  var confirmed = 0;
  var changedProblem = 0;
  var backs = 0;

  /// Whether each context passed to onProfileClosed was still mounted.
  final profileClosed = <bool>[];

  setUp(() {
    fixes.clear();
    notSure.clear();
    confirmed = 0;
    changedProblem = 0;
    backs = 0;
    profileClosed.clear();
  });

  CheckModel model({
    Presentation? shown,
    Map<String, String> answers = const {'q_days': '3_plus', 'q_rash': 'yes'},
    Set<String> asked = const {'q_screen_bleeding', 'q_days'},
    Set<String> unsure = const {},
    bool canChangeProblem = true,
    bool canOpenProfile = true,
    bool back = false,
    void Function(BuildContext context)? onConfirm,
  }) => CheckModel(
    presentation: shown ?? presentation,
    answers: answers,
    asked: asked,
    unsure: unsure,
    age: 42,
    sex: Sex.female,
    onConfirm: onConfirm ?? (_) => confirmed++,
    onFix: (_, q, a) => fixes.add((q, a)),
    onFixNotSure: (_, q) => notSure.add(q),
    onChangeProblem: canChangeProblem ? (_) => changedProblem++ : null,
    onProfileClosed: canOpenProfile
        ? (context) => profileClosed.add(context.mounted)
        : null,
    onBack: back ? (_) => backs++ : null,
  );

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('plays back every answer, with each question\'s short label '
      'and the answer\'s label (C7)', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));

    expect(find.text('This is what I understood'), findsOneWidget);
    for (final text in [
      'Main problem',
      'Sample fever',
      'How long',
      '3 days or more',
      'Rash',
      'Yes',
      'From your profile',
      'Age 42, female',
      'I will not name an illness. I will tell you how soon to be seen and '
          'where to go.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // The question as asked is not shown; its short label is.
    expect(find.text('How many days, sample?'), findsNothing);
  });

  testWidgets('answers filled from free text, for questions never shown, '
      'are played back under "Also told us"', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));

    expect(top(tester, 'How long'), lessThan(top(tester, 'Also told us')));
    expect(top(tester, 'Also told us'), lessThan(top(tester, 'Rash')));
  });

  testWidgets('"I am not sure" is played back too, and pairs the table '
      'does not have are not', (tester) async {
    await pumpAssessment(
      tester,
      CheckView(
        model: model(
          answers: {'q_days': 'under_3', 'q_rash': 'maybe', 'q_gone': 'yes'},
          unsure: {'q_screen_bleeding'},
        ),
      ),
    );

    expect(find.text('Screening'), findsOneWidget);
    expect(find.text('I am not sure'), findsOneWidget);
    expect(find.text('Under 3 days'), findsOneWidget);
    expect(find.text('Rash'), findsNothing);
    expect(find.text('Also told us'), findsNothing);
  });

  testWidgets('tapping a line offers that question\'s declared answers and '
      'fixes it', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));

    await tester.tap(find.text('How long'));
    await tester.pumpAndSettle();

    expect(find.text('How many days, sample?'), findsOneWidget);
    final labels = [
      for (final b in tester.widgetList<ChoiceButton>(
        find.byType(ChoiceButton),
      ))
        (b.label, b.selected),
    ];
    expect(labels, [
      ('Under 3 days', false),
      ('3 days or more', true),
      ('I am not sure', false),
    ]);
    expect(find.text('Yes, that is right'), findsNothing);

    await tester.tap(find.text('Under 3 days'));
    await tester.pumpAndSettle();

    expect(fixes, [('q_days', 'under_3')]);
    expect(find.byType(ChoiceButton), findsNothing);
    expect(find.text('Yes, that is right'), findsOneWidget);
  });

  testWidgets('a fix to "I am not sure" is reported', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));

    await tester.tap(find.text('Rash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I am not sure'));
    await tester.pumpAndSettle();

    expect(notSure, ['q_rash']);
    expect(fixes, isEmpty);
  });

  testWidgets('picking the same answer, or cancelling, changes nothing', (
    tester,
  ) async {
    await pumpAssessment(tester, CheckView(model: model()));

    await tester.tap(find.text('How long'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 days or more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How long'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(fixes, isEmpty);
    expect(notSure, isEmpty);
    expect(find.byType(ChoiceButton), findsNothing);
  });

  testWidgets('confirming is reported', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));

    await tester.tap(find.text('Yes, that is right'));

    expect(confirmed, 1);
    expect(fixes, isEmpty);
  });

  testWidgets('"No, I want to change something" asks which line', (
    tester,
  ) async {
    await pumpAssessment(tester, CheckView(model: model()));

    await tester.tap(find.text('No, I want to change something'));
    await tester.pumpAndSettle();

    expect(find.text('Tap the line you want to change.'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsWidgets);

    await tester.tap(find.text('Rash'));
    await tester.pumpAndSettle();
    expect(find.text('Sample rash question?'), findsOneWidget);
    expect(find.text('Tap the line you want to change.'), findsNothing);
  });

  testWidgets('the main problem line reports a tap, or is fixed when the '
      'flow allows no change', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));
    await tester.tap(find.text('Sample fever'));
    expect(changedProblem, 1);

    await pumpAssessment(
      tester,
      CheckView(key: const ValueKey(2), model: model(canChangeProblem: false)),
    );
    expect(
      find.ancestor(
        of: find.text('Sample fever'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });

  testWidgets('with the possible-causes line on (D9), the footer no longer '
      'promises not to name an illness', (tester) async {
    const noName =
        'I will not name an illness. I will tell you how soon to be seen and '
        'where to go.';
    const withCauses =
        'I cannot tell you what illness you have. I will tell you how soon to '
        'be seen and where to go, and sometimes what a doctor may check for.';
    final withLine = Presentation(
      id: presentation.id,
      reviewedBy: presentation.reviewedBy,
      label: presentation.label,
      hint: presentation.hint,
      questionCap: presentation.questionCap,
      differentials: presentation.differentials,
      questions: presentation.questions,
      evidence: presentation.evidence,
      showPossibleCauses: true,
    );

    await pumpAssessment(tester, CheckView(model: model()));
    expect(find.text(noName), findsOneWidget);
    expect(find.text(withCauses), findsNothing);

    await pumpAssessment(
      tester,
      CheckView(
        key: const ValueKey(2),
        model: model(shown: withLine),
      ),
    );
    expect(find.text(withCauses), findsOneWidget);
    expect(find.text(noName), findsNothing);
  });

  group('the profile line (P3)', () {
    const label = 'From your profile\nAge 42, female';

    testWidgets('is a button for screen readers, labelled with what it '
        'shows', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAssessment(tester, CheckView(model: model()));

      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(
          label: label,
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('opens the saved profile over the check screen, which is '
        'as it was on the way back', (tester) async {
      await pumpAssessment(tester, CheckView(model: model()));
      await tester.tap(find.text('No, I want to change something'));
      await tester.pumpAndSettle();
      // A line that can change says so, this one included.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Age 42, female'),
            matching: find.byType(InkWell),
          ),
          matching: find.byIcon(Icons.edit),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Age 42, female'));
      await tester.pumpAndSettle();
      expect(find.text('Profile stub'), findsOneWidget);
      expect(find.byType(CheckView), findsNothing);
      expect(profileClosed, isEmpty, reason: 'not until it closes');

      GoRouter.of(tester.element(find.text('Profile stub'))).pop();
      await tester.pumpAndSettle();

      expect(find.byType(CheckView), findsOneWidget);
      // The flow is told, with a context it can navigate with, so it can
      // read the profile again.
      expect(profileClosed, [true]);
      for (final text in ['3 days or more', 'Yes', 'Age 42, female']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // The "which line" prompt was for a line on this screen; it is closed.
      expect(find.text('Tap the line you want to change.'), findsNothing);
      expect(find.text('Yes, that is right'), findsOneWidget);
      expect(fixes, isEmpty);
      expect(notSure, isEmpty);
      expect(confirmed, 0);
      expect(changedProblem, 0);
    });

    testWidgets('closes an answer open for changing first, changing '
        'nothing', (tester) async {
      await pumpAssessment(tester, CheckView(model: model()));
      await tester.tap(find.text('How long'));
      await tester.pumpAndSettle();
      expect(find.text('How many days, sample?'), findsOneWidget);
      expect(find.text('Yes, that is right'), findsNothing);

      await tester.ensureVisible(find.text('Age 42, female'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Age 42, female'));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.text('Profile stub'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('How many days, sample?'), findsNothing);
      expect(find.byType(ChoiceButton), findsNothing);
      expect(find.text('3 days or more'), findsOneWidget);
      expect(find.text('Yes, that is right'), findsOneWidget);
      expect(fixes, isEmpty);
      expect(notSure, isEmpty);
      expect(profileClosed, [true]);
    });

    testWidgets('is fixed when the flow would not read a changed profile', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        CheckView(model: model(canOpenProfile: false)),
      );
      await tester.tap(find.text('No, I want to change something'));
      await tester.pumpAndSettle();

      expect(find.text('Age 42, female'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Age 42, female'),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
      await tester.tap(find.text('Age 42, female'));
      await tester.pumpAndSettle();
      expect(find.text('Profile stub'), findsNothing);
    });

    testWidgets('is not there, so opens nothing, without an age and sex', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        CheckView(
          model: CheckModel(
            presentation: presentation,
            answers: const {'q_days': '3_plus'},
            onConfirm: (_) {},
            onFix: (_, _, _) {},
            onFixNotSure: (_, _) {},
          ),
        ),
      );

      expect(find.text('From your profile'), findsNothing);
    });
  });

  testWidgets('the callbacks carry a context the flow can navigate with '
      '(#18)', (tester) async {
    await pumpAssessment(
      tester,
      CheckView(
        model: model(onConfirm: (context) => context.push(Routes.tips)),
      ),
    );

    await tester.tap(find.text('Yes, that is right'));
    await tester.pumpAndSettle();

    expect(find.text('Tips stub'), findsOneWidget);
  });

  group('Back', () {
    testWidgets('the Back button and the phone\'s back go to the flow', (
      tester,
    ) async {
      await pumpAssessment(tester, CheckView(model: model(back: true)));

      await tester.tap(find.text('Back'));
      expect(backs, 1);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(backs, 2);
      expect(find.byType(CheckView), findsOneWidget, reason: 'not popped');
    });

    testWidgets('closes an answer being changed before it leaves', (
      tester,
    ) async {
      await pumpAssessment(tester, CheckView(model: model(back: true)));
      await tester.tap(find.text('How long'));
      await tester.pumpAndSettle();
      expect(find.text('How many days, sample?'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('How many days, sample?'), findsNothing);
      expect(backs, 0);
      expect(fixes, isEmpty);

      await tester.binding.handlePopRoute();
      expect(backs, 1);
    });

    testWidgets('with no onBack there is no Back button', (tester) async {
      await pumpAssessment(tester, CheckView(model: model()));

      expect(find.byType(BackLink), findsNothing);
    });
  });

  test('checkLines keeps the table order and splits asked from told', () {
    final lines = checkLines(
      model(
        answers: {'q_rash': 'no', 'q_days': 'under_3'},
        asked: {'q_rash'},
        unsure: {'q_screen_bleeding'},
      ),
    );

    expect(
      [for (final l in lines.asked) (l.question.id, l.answer?.id)],
      [('q_rash', 'no')],
    );
    expect(
      [for (final l in lines.alsoToldUs) (l.question.id, l.answer?.id)],
      [('q_screen_bleeding', null), ('q_days', 'under_3')],
    );
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpAssessment(tester, CheckView(model: model()));
    expectTapTargets(tester);

    await tester.tap(find.text('How long'));
    await tester.pumpAndSettle();
    expectTapTargets(tester);
  });

  for (final language in [AppLanguage.si, AppLanguage.ta]) {
    testWidgets('long ${language.name} lines wrap on a 5-inch phone', (
      tester,
    ) async {
      final long = longPresentation();
      final question = long.question('q_long')!;
      await pumpAssessment(
        tester,
        CheckView(
          model: model(
            shown: long,
            answers: {'q_long': 'a', 'q_other': 'y'},
            asked: {'q_long'},
          ),
        ),
        language: language,
        size: smallPhone,
      );

      expect(tester.takeException(), isNull);
      final value = find.text(question.answers.first.label.of(language));
      expect(tester.getSize(value).height, greaterThan(40), reason: 'wraps');

      await tester.ensureVisible(value);
      await tester.pumpAndSettle();
      await tester.tap(value);
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceButton), findsNWidgets(4));
      await tester.scrollUntilVisible(
        find.text(
          lookupAppLocalizations(Locale(language.code)).assessment_cancel,
        ),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expectTapTargets(tester);
      expectScriptFonts(tester);
    });
  }
}
