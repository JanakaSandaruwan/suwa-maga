import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_layout.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';

import 'assessment_test_support.dart';

/// What the screen reported back.
class _Calls {
  final answers = <(String, String)>[];
  final notSure = <String>[];
  final typed = <String>[];
  final signs = <LocalizedText>[];
  final spoken = <SpokenAnswer>[];

  QuestionModel model(
    Question? question, {
    int number = 1,
    bool busy = false,
    bool voice = true,
    AssessmentNotice? notice,
    void Function(SpokenAnswer)? onSpoken,
  }) => QuestionModel(
    question: question,
    number: number,
    busy: busy,
    notice: notice,
    onAnswer: (q, a) => answers.add((q, a)),
    onNotSure: notSure.add,
    onTyped: typed.add,
    onWarningSign: signs.add,
    onSpoken: voice ? (onSpoken ?? spoken.add) : null,
  );
}

void main() {
  final presentation = samplePresentation();
  final days = presentation.question('q_days')!;
  late _Calls calls;

  setUp(() => calls = _Calls());

  testWidgets('shows the question and its declared answers as buttons, '
      'then "I am not sure" (C2)', (tester) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(days)));

    expect(find.text('How many days, sample?'), findsOneWidget);
    final labels = [
      for (final b in tester.widgetList<ChoiceButton>(
        find.byType(ChoiceButton),
      ))
        b.label,
    ];
    expect(labels, ['Under 3 days', '3 days or more', 'I am not sure']);

    await tester.tap(find.text('3 days or more'));
    await tester.tap(find.text('I am not sure'));

    expect(calls.answers, [('q_days', '3_plus')]);
    expect(calls.notSure, ['q_days']);
  });

  testWidgets('one question per screen (C8)', (tester) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(days)));

    for (final other in presentation.questions.where((q) => q != days)) {
      expect(find.text(other.text.en), findsNothing);
    }
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('shows the question number', (tester) async {
    await pumpAssessment(
      tester,
      QuestionView(model: calls.model(days, number: 2)),
    );

    expect(
      find.text('Question 2 \u00B7 how many more depends on your answers'),
      findsOneWidget,
    );
  });

  testWidgets('a typed answer is sent trimmed (C3)', (tester) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(days)));

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(find.byTooltip('Send'), findsNothing, reason: 'blank: mic stays');

    await tester.enterText(find.byType(TextField), '  three days  ');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.testTextInput.receiveAction(TextInputAction.send);

    expect(calls.typed, ['three days', 'three days']);
  });

  testWidgets('without voice, typing is still there and blank text is not '
      'sent', (tester) async {
    await pumpAssessment(
      tester,
      QuestionView(model: calls.model(days, voice: false)),
    );

    expect(find.byTooltip('Speak your answer'), findsNothing);
    final send = find.ancestor(
      of: find.byTooltip('Send'),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(send).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '  ');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    expect(calls.typed, isEmpty);
  });

  testWidgets('a warning sign is a button that reports the sign', (
    tester,
  ) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(days)));

    expect(
      find.text('Tell us straight away if any of these started'),
      findsOneWidget,
    );
    await tester.tap(find.text('Sample warning to watch for'));

    expect(calls.signs, [days.watchFor.single]);
  });

  testWidgets('the flow\'s notices show reviewed text only', (tester) async {
    for (final (notice, text) in [
      (
        AssessmentNotice.askAgain,
        'I was not sure what you meant. Please tap one of these, or say it '
            'another way.',
      ),
      (
        AssessmentNotice.tapOrType,
        'I could not catch that just now. Please tap a choice, or type your '
            'answer.',
      ),
    ]) {
      await pumpAssessment(
        tester,
        QuestionView(
          key: ValueKey(notice),
          model: calls.model(days, notice: notice),
        ),
      );
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('while the model reads an answer, the inputs wait but the 1990 '
      'button and the warning signs do not (E1, E3)', (tester) async {
    await pumpAssessment(
      tester,
      QuestionView(model: calls.model(days, busy: true)),
      settle: false,
    );

    expect(find.text('Reading your answer, please wait'), findsOneWidget);
    expect(buttonWith<OutlinedButton>(tester, 'Under 3 days').enabled, isFalse);
    expect(
      buttonWith<OutlinedButton>(tester, 'I am not sure').enabled,
      isFalse,
    );
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );

    final call = find.byType(Call1990Button);
    expect(call.hitTestable(), findsOneWidget);
    final callButton = tester.widget<ButtonStyleButton>(
      find.descendant(
        of: call,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(callButton.enabled, isTrue);

    await tester.tap(find.text('Sample warning to watch for'));
    expect(calls.signs, hasLength(1));
  });

  testWidgets('the open prompt after "Something else" has typing and voice, '
      'no buttons', (tester) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(null)));

    expect(
      find.text('Tell us how you feel, in your own words'),
      findsOneWidget,
    );
    expect(find.byType(ChoiceButton), findsNothing);
    expect(find.textContaining('Question'), findsNothing);
    expect(find.byTooltip('Speak your answer'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'my ear hurts');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    expect(calls.typed, ['my ear hurts']);
  });

  group('voice (C3, #15)', () {
    late Directory root;

    setUp(() => root = tempRoot());

    Future<AssessmentHarness> pumpWithMic(
      WidgetTester tester,
      FakeMicrophone mic, {
      void Function(SpokenAnswer)? onSpoken,
    }) => pumpAssessment(
      tester,
      QuestionView(
        model: calls.model(days, onSpoken: onSpoken),
        recorder: VoiceClipRecorder(microphone: mic, tempRoot: root),
      ),
    );

    Future<void> startSpeaking(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Speak your answer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Listening. Tap Done when you have finished.'),
        findsOneWidget,
      );
      expect(leftIn(root), isNotEmpty, reason: 'recording to a file');
    }

    testWidgets('Done sends the clip as bytes, its file already deleted', (
      tester,
    ) async {
      final filesWhenSent = <List<FileSystemEntity>>[];
      await pumpWithMic(
        tester,
        FakeMicrophone(bytes: [4, 2]),
        onSpoken: (clip) {
          filesWhenSent.add(leftIn(root));
          calls.spoken.add(clip);
        },
      );

      await startSpeaking(tester);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(calls.spoken.single.audio, [4, 2]);
      expect(calls.spoken.single.mimeType, 'audio/mp4');
      expect(filesWhenSent.single, isEmpty);
      expect(leftIn(root), isEmpty);
      expect(find.byTooltip('Speak your answer'), findsOneWidget);
    });

    testWidgets('Cancel sends nothing and leaves no file', (tester) async {
      await pumpWithMic(tester, FakeMicrophone());

      await startSpeaking(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(calls.spoken, isEmpty);
      expect(leftIn(root), isEmpty);
    });

    testWidgets('tapping an answer mid-recording throws the take away', (
      tester,
    ) async {
      await pumpWithMic(tester, FakeMicrophone());

      await startSpeaking(tester);
      await tester.tap(find.text('Under 3 days'));
      await tester.pumpAndSettle();

      expect(calls.answers, [('q_days', 'under_3')]);
      expect(calls.spoken, isEmpty);
      expect(leftIn(root), isEmpty);
    });

    testWidgets('leaving the screen mid-recording leaves no file', (
      tester,
    ) async {
      final harness = await pumpWithMic(tester, FakeMicrophone());

      await startSpeaking(tester);
      harness.screen.value = const SizedBox();
      await tester.pump();

      expect(find.byType(QuestionView), findsNothing);
      expect(leftIn(root), isEmpty);
      expect(calls.spoken, isEmpty);
    });

    testWidgets('a failed recording says so and leaves no file', (
      tester,
    ) async {
      await pumpWithMic(tester, FakeMicrophone(startError: Exception('busy')));

      await tester.tap(find.byTooltip('Speak your answer'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'I could not record that. Please tap a choice, or type your answer.',
        ),
        findsOneWidget,
      );
      expect(leftIn(root), isEmpty);
      expect(calls.spoken, isEmpty);
    });

    testWidgets('a refused microphone says so', (tester) async {
      await pumpWithMic(tester, FakeMicrophone(allowed: false));

      await tester.tap(find.byTooltip('Speak your answer'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Suwa Maga cannot use the microphone. Please tap a choice, or type '
          'your answer.',
        ),
        findsOneWidget,
      );
      expect(leftIn(root), isEmpty);
    });

    testWidgets('a take ends by itself after 30 seconds', (tester) async {
      await pumpWithMic(tester, FakeMicrophone());

      await startSpeaking(tester);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();

      expect(calls.spoken, hasLength(1));
      expect(leftIn(root), isEmpty);
    });
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpAssessment(tester, QuestionView(model: calls.model(days)));
    expectTapTargets(tester);

    await tester.enterText(find.byType(TextField), 'text');
    await tester.pump();
    expectTapTargets(tester);
  });

  for (final language in [AppLanguage.si, AppLanguage.ta]) {
    testWidgets('long ${language.name} text wraps on a 5-inch phone', (
      tester,
    ) async {
      final question = longPresentation().question('q_long')!;
      await pumpAssessment(
        tester,
        QuestionView(model: calls.model(question)),
        language: language,
        size: smallPhone,
      );

      expect(tester.takeException(), isNull);
      final title = find.text(question.text.of(language));
      expect(tester.getSize(title).width, lessThanOrEqualTo(smallPhone.width));
      expect(tester.getSize(title).height, greaterThan(100), reason: 'wraps');
      for (final answer in question.answers) {
        await tester.scrollUntilVisible(
          find.text(answer.label.of(language)),
          100,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(tester.takeException(), isNull);
      expectTapTargets(tester);
      expectScriptFonts(tester);
    });
  }
}
