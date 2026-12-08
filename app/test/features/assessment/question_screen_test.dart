import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_layout.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/assessment/voice_input.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import 'assessment_test_support.dart';

/// What the screen reported back.
class _Calls {
  final answers = <(String, String)>[];
  final notSure = <String>[];
  final typed = <String>[];
  final signs = <LocalizedText>[];
  final spoken = <SpokenAnswer>[];
  var backs = 0;

  QuestionModel model(
    Question? question, {
    int number = 1,
    bool busy = false,
    bool voice = true,
    bool back = false,
    AssessmentNotice? notice,
    void Function(SpokenAnswer)? onSpoken,
  }) => QuestionModel(
    question: question,
    number: number,
    busy: busy,
    notice: notice,
    onAnswer: (_, q, a) => answers.add((q, a)),
    onNotSure: (_, q) => notSure.add(q),
    onTyped: (_, text) => typed.add(text),
    onWarningSign: (_, sign) => signs.add(sign),
    onSpoken: voice ? (_, clip) => (onSpoken ?? spoken.add)(clip) : null,
    onBack: back ? (_) => backs++ : null,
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

  testWidgets('the flow\'s notices show reviewed text only; on the open '
      'prompt, which has no buttons, neither asks the patient to tap (C3, '
      'C6)', (tester) async {
    for (final (notice, withButtons, openPrompt) in [
      (
        AssessmentNotice.askAgain,
        'I was not sure what you meant. Please tap one of these, or say it '
            'another way.',
        'I was not sure what you meant. Please say it another way.',
      ),
      (
        AssessmentNotice.tapOrType,
        'I could not catch that just now. Please tap a choice, or type your '
            'answer.',
        'I could not catch that just now. Please type your answer again.',
      ),
    ]) {
      await pumpAssessment(
        tester,
        QuestionView(
          key: ValueKey((notice, days)),
          model: calls.model(days, notice: notice),
        ),
      );
      expect(find.text(withButtons), findsOneWidget, reason: '$notice');
      expect(find.text(openPrompt), findsNothing, reason: '$notice');

      await pumpAssessment(
        tester,
        QuestionView(
          key: ValueKey((notice, null)),
          model: calls.model(null, number: 2, notice: notice),
        ),
      );
      expect(find.byType(ChoiceButton), findsNothing);
      expect(find.text(openPrompt), findsOneWidget, reason: '$notice');
      expect(find.text(withButtons), findsNothing, reason: '$notice');
      expect(
        find.textContaining(RegExp(r'\btap\b', caseSensitive: false)),
        findsNothing,
        reason: '$notice: nothing on the open prompt says tap',
      );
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
      bool back = false,
    }) => pumpAssessment(
      tester,
      QuestionView(
        model: calls.model(days, onSpoken: onSpoken, back: back),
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

    testWidgets('on the open prompt, which has no buttons, neither voice '
        'problem notice asks the patient to tap; a question with buttons '
        'keeps the original (C3, E3)', (tester) async {
      for (final (problem, mic, withButtons, openPrompt) in [
        (
          'failed',
          () => FakeMicrophone(startError: Exception('busy')),
          'I could not record that. Please tap a choice, or type your answer.',
          'I could not record that. Please type your answer instead.',
        ),
        (
          'no permission',
          () => FakeMicrophone(allowed: false),
          'Suwa Maga cannot use the microphone. Please tap a choice, or type '
              'your answer.',
          'Suwa Maga cannot use the microphone. Please type your answer '
              'instead.',
        ),
      ]) {
        Future<void> speakOn(Question? question) async {
          await pumpAssessment(
            tester,
            QuestionView(
              key: ValueKey((problem, question)),
              model: calls.model(question),
              recorder: VoiceClipRecorder(microphone: mic(), tempRoot: root),
            ),
          );
          await tester.tap(find.byTooltip('Speak your answer'));
          await tester.pumpAndSettle();
        }

        await speakOn(days);
        expect(find.text(withButtons), findsOneWidget, reason: problem);
        expect(find.text(openPrompt), findsNothing, reason: problem);

        await speakOn(null);
        expect(find.byType(ChoiceButton), findsNothing);
        expect(find.text(openPrompt), findsOneWidget, reason: problem);
        expect(find.text(withButtons), findsNothing, reason: problem);
        expect(
          find.textContaining(RegExp(r'\btap\b', caseSensitive: false)),
          findsNothing,
          reason: '$problem: nothing on the open prompt says tap',
        );
        expect(leftIn(root), isEmpty);
        expect(calls.spoken, isEmpty);
      }
    });

    testWidgets('a take a killed app left behind is deleted when the '
        'screen is built', (tester) async {
      final old = Directory('${root.path}/suwa_voice_old')..createSync();
      File('${old.path}/answer.m4a').writeAsBytesSync([1, 2]);

      await pumpWithMic(tester, FakeMicrophone());

      expect(old.existsSync(), isFalse);
      expect(leftIn(root), isEmpty);
    });

    testWidgets('another screen covering it mid-recording throws the take '
        'away: nothing is sent, even after 30 seconds', (tester) async {
      await pumpWithMic(tester, FakeMicrophone());
      await startSpeaking(tester);

      unawaited(
        GoRouter.of(tester.element(find.byType(QuestionView)))
            .push(Routes.tips),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tips stub'), findsOneWidget);
      expect(leftIn(root), isEmpty);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(calls.spoken, isEmpty);

      GoRouter.of(tester.element(find.text('Tips stub'))).pop();
      await tester.pumpAndSettle();
      expect(find.byTooltip('Speak your answer'), findsOneWidget);
    });

    testWidgets('the app hidden mid-recording throws the take away; merely '
        'inactive, as under the permission prompt, keeps it', (tester) async {
      await pumpWithMic(tester, FakeMicrophone());
      await startSpeaking(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(leftIn(root), isNotEmpty, reason: 'inactive keeps the take');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(leftIn(root), isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(calls.spoken, isEmpty);
      expect(find.byTooltip('Speak your answer'), findsOneWidget);
    });

    testWidgets('Back mid-recording throws the take away', (tester) async {
      await pumpWithMic(tester, FakeMicrophone(), back: true);
      await startSpeaking(tester);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      expect(calls.backs, 1);
      expect(leftIn(root), isEmpty);
      expect(calls.spoken, isEmpty);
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

  group('Back', () {
    testWidgets('the Back button and the phone\'s back go to the flow', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        QuestionView(model: calls.model(days, back: true)),
      );

      expect(find.text('Back'), findsOneWidget);
      await tester.tap(find.text('Back'));
      expect(calls.backs, 1);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(calls.backs, 2);
      expect(find.byType(QuestionView), findsOneWidget, reason: 'not popped');
    });

    testWidgets('with no onBack there is no Back button', (tester) async {
      await pumpAssessment(tester, QuestionView(model: calls.model(days)));

      expect(find.byType(BackLink), findsNothing);
    });

    testWidgets('over another screen, the app bar\'s back arrow goes to the '
        'flow, with no second Back button', (tester) async {
      await pumpAssessment(tester, const Text('Below'));
      unawaited(
        Navigator.of(tester.element(find.text('Below'))).push(
          MaterialPageRoute<void>(
            builder: (_) => QuestionView(model: calls.model(days, back: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BackLink), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(calls.backs, 1);
      expect(find.byType(QuestionView), findsOneWidget, reason: 'not popped');
    });
  });

  group('layout (Q5)', () {
    const phone = Size(360, 640);

    ScrollPosition scroll(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(AssessmentBody),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('with text in the answer box and a hint that wraps, the '
        'screen scrolls rather than overflows at 360x640 (#59)', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        QuestionView(
          model: calls.model(
            days,
            back: true,
            notice: AssessmentNotice.tapOrType,
          ),
        ),
        size: phone,
      );
      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The hint is hidden once there is text, but still laid out. Unless
      // it wraps and the screen has to scroll, this test misses #59.
      final line = tester.getSize(find.text('hello')).height;
      expect(
        tester.getSize(find.text('Type your answer')).height,
        greaterThan(line * 1.5),
        reason: 'the hint wraps',
      );
      expect(scroll(tester).maxScrollExtent, greaterThan(0));

      // At the end of the scroll, the whole answer box is on screen, under
      // everything else.
      scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(TextField));
      expect(field.bottom, lessThanOrEqualTo(phone.height));
      expect(
        field.top,
        greaterThan(tester.getRect(find.text('I am not sure')).bottom),
      );
      expectTapTargets(tester);
    });

    testWidgets('with room to spare, the question is at the top and the '
        'answer box at the foot of the screen', (tester) async {
      await pumpAssessment(tester, QuestionView(model: calls.model(null)));

      expect(scroll(tester).maxScrollExtent, 0);
      final body = tester.getRect(find.byType(AssessmentBody));
      expect(
        tester
            .getRect(find.text('Tell us how you feel, in your own words'))
            .top,
        body.top + 8,
      );
      expect(tester.getRect(find.byType(TextField)).bottom, body.bottom - 20);
    });

    // The recording row is the narrowest place on the screen: "Listening"
    // over Cancel beside Done, each button half the panel. The text is drawn
    // in the test font, one square an em wide per character, so a label can
    // take more lines here than on a phone; language/real_font_fit_test.dart
    // measures the two labels in the bundled fonts.
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      final strings = lookupAppLocalizations(Locale(language.code));
      for (final textScale in [1.0, 2.0]) {
        testWidgets('the recording row, "Listening" over Cancel beside Done, '
            'fits (${language.name} at 360x640, text at ${textScale}x)', (
          tester,
        ) async {
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final root = tempRoot();
          await pumpAssessment(
            tester,
            QuestionView(
              model: calls.model(days, back: true),
              recorder: VoiceClipRecorder(
                microphone: FakeMicrophone(bytes: [4, 2]),
                tempRoot: root,
              ),
            ),
            language: language,
            size: phone,
          );
          expect(tester.takeException(), isNull);

          // The microphone is under the answers and the warning sign.
          final speak = find.byTooltip(strings.assessment_speak);
          await tester.ensureVisible(speak);
          await tester.pumpAndSettle();
          await tester.tap(speak);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(leftIn(root), isNotEmpty, reason: 'recording');

          scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          Finder button(String label) => find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          final panel = tester.getRect(find.byType(VoicePanel));
          final listening = tester.getRect(
            find.text(strings.assessment_listening),
          );
          final cancel = tester.getRect(button(strings.assessment_cancel));
          final done = tester.getRect(button(strings.assessment_done));

          // Inside the panel, and the panel inside the screen's width: the
          // line that says what Done does, then the two buttons side by
          // side, each half the row and whole on screen.
          expect(panel.left, greaterThanOrEqualTo(0));
          expect(panel.right, lessThanOrEqualTo(phone.width));
          for (final rect in [listening, cancel, done]) {
            expect(rect.left, greaterThan(panel.left));
            expect(rect.right, lessThan(panel.right));
            expect(rect.bottom, lessThan(panel.bottom));
          }
          expect(listening.bottom, lessThanOrEqualTo(cancel.top));
          expect(cancel.top, done.top);
          expect(cancel.right, lessThan(done.left));
          expect(cancel.width, moreOrLessEquals(done.width));
          for (final rect in [cancel, done]) {
            expect(rect.top, greaterThanOrEqualTo(0));
            expect(rect.bottom, lessThanOrEqualTo(phone.height));
            expect(rect.height, greaterThanOrEqualTo(48), reason: 'Q7');
          }
          // Each label is whole inside its button, however many lines it
          // takes.
          for (final label in [
            strings.assessment_cancel,
            strings.assessment_done,
          ]) {
            final text = tester.getRect(find.text(label));
            final around = tester.getRect(button(label));
            expect(text.left, greaterThanOrEqualTo(around.left), reason: label);
            expect(text.right, lessThanOrEqualTo(around.right), reason: label);
            expect(text.top, greaterThanOrEqualTo(around.top), reason: label);
            expect(
              text.bottom,
              lessThanOrEqualTo(around.bottom),
              reason: label,
            );
            // A label's box is never larger than its button allows, so one
            // cut off at the bottom is still inside the button. It must
            // also be as tall as its lines need at the width it has.
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.text(label),
                matching: find.byType(RichText),
              ),
            );
            expect(
              paragraph.size.height,
              greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicHeight(paragraph.size.width),
              ),
              reason: '"$label" is cut short: the height it has, and needs',
            );
          }
          expectTapTargets(tester);
          expectScriptFonts(tester);

          // Both buttons work at this size.
          await tester.tap(find.text(strings.assessment_done));
          await tester.pumpAndSettle();
          expect(calls.spoken.single.audio, [4, 2]);
          expect(find.byType(VoicePanel), findsNothing);

          await tester.ensureVisible(speak);
          await tester.pumpAndSettle();
          await tester.tap(speak);
          await tester.pumpAndSettle();
          scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
          await tester.pumpAndSettle();
          await tester.tap(find.text(strings.assessment_cancel));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(calls.spoken, hasLength(1), reason: 'nothing more was sent');
          expect(find.byType(VoicePanel), findsNothing);
          expect(leftIn(root), isEmpty);
        });
      }
    }
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpAssessment(
      tester,
      QuestionView(model: calls.model(days, back: true)),
    );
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
