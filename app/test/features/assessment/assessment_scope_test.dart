import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/placeholder_screen.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/tips/tips_screen.dart';

import 'assessment_test_support.dart';

/// Stands in for the flow (T17): holds a model per screen and notifies.
class _Driver extends ChangeNotifier implements AssessmentDriver {
  @override
  HomeModel? home;
  @override
  QuestionModel? question;
  @override
  CheckModel? check;

  void update(void Function() change) {
    change();
    notifyListeners();
  }
}

void main() {
  final presentation = samplePresentation();
  final typed = <String>[];

  QuestionModel questionModel(String id, int number) => QuestionModel(
    question: presentation.question(id),
    number: number,
    onAnswer: (_, _, _) {},
    onNotSure: (_, _) {},
    onTyped: (_, text) => typed.add(text),
    onWarningSign: (_, _) {},
  );

  _Driver driver() => _Driver()
    ..home = HomeModel(
      presentations: [presentation],
      onChoose: (_, _) {},
      onSomethingElse: (_) {},
    )
    ..question = questionModel('q_days', 1)
    ..check = CheckModel(
      presentation: presentation,
      answers: const {'q_days': 'under_3'},
      asked: const {'q_days'},
      onConfirm: (_) {},
      onFix: (_, _, _) {},
      onFixNotSure: (_, _) {},
    );

  Future<void> pumpApp(
    WidgetTester tester,
    String route, {
    AssessmentDriver? flow,
  }) async {
    final app = SuwaMagaApp(initialLocation: route);
    await tester.pumpWidget(
      flow == null ? app : AssessmentScope(driver: flow, child: app),
    );
    await tester.pumpAndSettle();
  }

  for (final (route, view) in [
    (Routes.home, HomeView),
    (Routes.question, QuestionView),
    (Routes.check, CheckView),
  ]) {
    testWidgets('$route shows $view when the flow is in scope, with the 1990 '
        'and language buttons', (tester) async {
      await pumpApp(tester, route, flow: driver());

      expect(find.byType(view), findsOneWidget);
      expect(find.byType(PlaceholderScreen), findsNothing);
      expect(find.byType(Call1990Button), findsOneWidget);
      expect(find.byType(LanguageButton), findsOneWidget);
    });

    testWidgets('$route keeps the T02 placeholder with no flow wired in', (
      tester,
    ) async {
      await pumpApp(tester, route);

      expect(find.byType(view), findsNothing);
      expect(find.byType(PlaceholderScreen), findsOneWidget);
    });
  }

  testWidgets('a route whose model is null keeps its placeholder', (
    tester,
  ) async {
    await pumpApp(tester, Routes.check, flow: driver()..check = null);

    expect(find.byType(PlaceholderScreen), findsOneWidget);
  });

  testWidgets('the question screen follows the flow: the next question is a '
      'fresh screen', (tester) async {
    final flow = driver();
    await pumpApp(tester, Routes.question, flow: flow);
    await tester.enterText(find.byType(TextField), 'half typed');

    flow.update(() => flow.question = questionModel('q_rash', 2));
    await tester.pumpAndSettle();

    expect(find.text('Sample rash question?'), findsOneWidget);
    expect(find.text('How many days, sample?'), findsNothing);
    expect(
      find.text('Question 2 \u00B7 how many more depends on your answers'),
      findsOneWidget,
    );
    expect(find.text('half typed'), findsNothing);
  });

  testWidgets('a re-ask of the same question is a fresh screen too (C6)', (
    tester,
  ) async {
    final flow = driver();
    await pumpApp(tester, Routes.question, flow: flow);
    await tester.enterText(find.byType(TextField), 'unclear words');

    flow.update(
      () => flow.question = QuestionModel(
        question: presentation.question('q_days'),
        number: 2,
        notice: AssessmentNotice.askAgain,
        onAnswer: (_, _, _) {},
        onNotSure: (_, _) {},
        onTyped: (_, text) => typed.add(text),
        onWarningSign: (_, _) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('unclear words'), findsNothing);
    expect(
      find.textContaining('I was not sure what you meant.'),
      findsOneWidget,
    );
  });

  testWidgets('busy and back again keeps what the patient typed', (
    tester,
  ) async {
    final flow = driver();
    await pumpApp(tester, Routes.question, flow: flow);
    await tester.enterText(find.byType(TextField), 'my words');

    flow.update(
      () => flow.question = QuestionModel(
        question: presentation.question('q_days'),
        number: 1,
        busy: true,
        onAnswer: (_, _, _) {},
        onNotSure: (_, _) {},
        onTyped: (_, text) => typed.add(text),
        onWarningSign: (_, _) {},
      ),
    );
    await tester.pump();
    flow.update(
      () => flow.question = QuestionModel(
        question: presentation.question('q_days'),
        number: 1,
        notice: AssessmentNotice.tapOrType,
        onAnswer: (_, _, _) {},
        onNotSure: (_, _) {},
        onTyped: (_, text) => typed.add(text),
        onWarningSign: (_, _) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('my words'), findsOneWidget);
  });

  testWidgets('the home screen links to the tips route', (tester) async {
    await pumpApp(tester, Routes.home, flow: driver());

    expect(find.text('Call 1990 now'), findsOneWidget);
    await tester.tap(find.text('Health tips'));
    await tester.pumpAndSettle();

    // TipsScreen shows its placeholder with no content bundle and the tips
    // with one; either way it is the tips route.
    expect(find.byType(TipsScreen), findsOneWidget);
  });
}
