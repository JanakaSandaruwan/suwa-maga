import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';

import '../fakes/fakes.dart';
import 'flow_support.dart';

void main() {
  /// Fever, then "No" to the screening question: on "How many days".
  Future<FlowRig> onDays(WidgetTester tester, {bool voice = false}) async {
    final rig = FlowRig(voice: voice);
    await rig.pump(tester);
    await tapText(tester, 'Fever');
    await tapText(tester, 'No');
    expect(rig.questionId, 'q_days');
    return rig;
  }

  SpokenAnswer clip() =>
      SpokenAnswer(Uint8List.fromList([1, 2, 3, 4]), mimeType: 'audio/mp4');

  group('the button-only path', () {
    testWidgets('reaches the card with no network and no model call (Q3)', (
      tester,
    ) async {
      final rig = FlowRig();
      await rig.pump(tester);
      expect(showing(tester), Showing.home);

      await tapText(tester, 'Fever');
      expect(showing(tester), Showing.question);
      expect((rig.questionId, rig.number), ('q_bleeding', 1));

      await tapText(tester, 'No');
      expect((rig.questionId, rig.number), ('q_days', 2));
      await tapText(tester, '3 days or more');
      expect((rig.questionId, rig.number), ('q_rash', 3));
      await tapText(tester, 'No');

      // C7: the check screen before any outcome.
      expect(showing(tester), Showing.check);
      await tapText(tester, 'Yes, that is right');

      expect(showing(tester), Showing.outcome);
      final card = shownCard(tester);
      expect(card.band, UrgencyBand.seeDoctorToday);
      expect(card.likelyTest, text('Blood test'));
      expect(card.notCovered, isFalse);
      expect(rig.log, isNot(contains('extract')));
      expect(rig.engine.inputs.map((i) => i.questionsShown), [0, 1, 2, 3, 3]);
    });

    testWidgets('the 1990 button is on every screen of the interview (E1)', (
      tester,
    ) async {
      await onDays(tester);
      expect(find.byType(Call1990Button), findsOneWidget);
      await tapText(tester, 'Under 3 days');
      expect(find.byType(Call1990Button), findsOneWidget);
    });

    testWidgets('voice stays off until the microphone is declared (T03)', (
      tester,
    ) async {
      final rig = await onDays(tester);
      expect(rig.flow.home.onSpoken, isNull);
      expect(rig.flow.question!.onSpoken, isNull);
    });
  });

  group('the check screen (C7)', () {
    testWidgets('plays back every answer before any outcome', (tester) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');

      expect(showing(tester), Showing.check);
      final check = rig.flow.check!;
      expect(check.presentation.id, 'fever');
      expect(check.answers, {'q_bleeding': 'no', 'q_days': 'under_3'});
      expect(check.asked, {'q_bleeding', 'q_days'});
      expect(check.unsure, isEmpty);
      expect(find.text('Label q_days'), findsOneWidget);
      expect(find.text('Under 3 days'), findsOneWidget);
    });

    testWidgets('a fix is a new answer: red flags first (R1)', (tester) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');
      rig.log.clear();

      await tapText(tester, 'Label q_bleeding');
      await tapText(tester, 'Yes');

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
      expect(rig.log, ['matchAnswers']);
    });

    testWidgets('a fix runs the engine again, which may ask a new question', (
      tester,
    ) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');
      rig.log.clear();

      await tapText(tester, 'Label q_days');
      await tapText(tester, '3 days or more');

      expect(rig.log, ['matchAnswers', 'engine']);
      expect(showing(tester), Showing.question);
      expect((rig.questionId, rig.number), ('q_rash', 3));

      await tapText(tester, 'No');
      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.answers, {
        'q_bleeding': 'no',
        'q_days': '3_plus',
        'q_rash': 'no',
      });
    });

    testWidgets('a fix to "I am not sure" makes the question unsure', (
      tester,
    ) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');

      await tapText(tester, 'Label q_days');
      await tapText(tester, 'I am not sure');

      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.unsure, {'q_days'});
      expect(rig.flow.check!.answers, {'q_bleeding': 'no'});
      expect(rig.engine.inputs.last.unsure, {'q_days'});
    });

    testWidgets('confirming with every cause ruled out gives the not-covered '
        'card (C10)', (tester) async {
      final rig = await onDays(tester);
      await tapText(tester, '3 days or more');
      await tapText(tester, 'Yes');

      expect(showing(tester), Showing.check);
      await tapText(tester, 'Yes, that is right');

      expect(showing(tester), Showing.outcome);
      expect(shownCard(tester).notCovered, isTrue);
      expect(rig.flow.check!.answers, containsPair('q_rash', 'yes'));
    });

    testWidgets('the main problem line goes back home', (tester) async {
      await onDays(tester);
      await tapText(tester, 'Under 3 days');

      await tapText(tester, 'Fever');

      expect(showing(tester), Showing.home);
    });
  });

  group('red flags (E3, R1, R2)', () {
    testWidgets('a tapped answer goes through the matcher', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Fever');
      rig.log.clear();

      await tapText(tester, 'Yes');

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
      expect(rig.log, ['matchAnswers']);
    });

    testWidgets('typed text is checked before any model call; a hit never '
        'reaches the model', (tester) async {
      final rig = await onDays(tester);
      rig.log.clear();

      await typeAnswer(tester, 'I was vomiting blood');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
      expect(rig.log, ['matchText:I was vomiting blood']);
      expect(rig.model.requests, isEmpty);
    });

    testWidgets('typed text: the matcher, the model, the answers, then the '
        'engine', (tester) async {
      final rig = await onDays(tester);
      rig.model.reply(const ExtractionResult(answers: {'q_days': '3_plus'}));
      rig.log.clear();

      await typeAnswer(tester, 'three days now');
      await tester.pumpAndSettle();

      expect(rig.log, [
        'matchText:three days now',
        'extract',
        'matchAnswers',
        'engine',
      ]);
      expect((rig.questionId, rig.number), ('q_rash', 3));
    });

    testWidgets('extracted answers are checked too', (tester) async {
      final rig = await onDays(tester);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': 'under_3', 'q_bleeding': 'yes'},
        ),
      );

      await typeAnswer(tester, 'two days, and my gums bled');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
    });

    testWidgets('a spoken answer\'s transcript is matched before any answer '
        'from it is used', (tester) async {
      final rig = await onDays(tester, voice: true);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': 'under_3'},
          transcript: 'two days, vomiting blood',
        ),
      );
      rig.log.clear();
      final spoken = clip();

      rig.flow.question!.onSpoken!(questionContext(tester), spoken);
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(rig.log, ['extract', 'matchText:two days, vomiting blood']);
      expect(spoken.audio, everyElement(0), reason: 'wiped after the call');
    });

    testWidgets('a spoken answer: the transcript, the answers, then the '
        'engine', (tester) async {
      final rig = await onDays(tester, voice: true);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': 'under_3'},
          transcript: 'two days',
        ),
      );
      rig.log.clear();

      rig.flow.question!.onSpoken!(questionContext(tester), clip());
      await tester.pumpAndSettle();

      expect(rig.log, [
        'extract',
        'matchText:two days',
        'matchAnswers',
        'engine',
      ]);
      expect(rig.model.requests.single.answer, isA<SpokenAnswer>());
      expect(showing(tester), Showing.check);
    });

    testWidgets('red-flag rules follow the profile\'s age band (R5)', (
      tester,
    ) async {
      final child = Profile(name: 'Child', birthYear: 2023, sex: Sex.male);
      final rig = FlowRig(profiles: InMemoryProfileStore(child));
      await rig.pump(tester);
      await tapText(tester, 'Fever');
      await tapText(tester, 'No');

      await tapText(tester, '3 days or more');

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, childFeverRule.reason);
    });
  });

  group('when the model fails (E1-E3)', () {
    testWidgets('a failed reading asks to tap or type and uses nothing', (
      tester,
    ) async {
      final rig = await onDays(tester);
      rig.model.fail();
      rig.log.clear();

      await typeAnswer(tester, 'three days');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.question);
      final question = rig.flow.question!;
      expect((question.question?.id, question.number), ('q_days', 2));
      expect(question.notice, AssessmentNotice.tapOrType);
      expect(question.busy, isFalse);
      expect(find.text('three days'), findsOneWidget, reason: 'kept');
      expect(rig.log, ['matchText:three days', 'extract']);

      await tapText(tester, 'Under 3 days');
      expect(showing(tester), Showing.check);
    });

    testWidgets('a reading that times out asks to tap or type, and its late '
        'answer is dropped', (tester) async {
      final rig = await onDays(tester);
      final late = rig.model.hold();

      await typeAnswer(tester, 'three days');
      expect(rig.flow.question!.busy, isTrue);
      await tester.pump(rig.flow.timeout);

      expect(rig.flow.question!.busy, isFalse);
      expect(rig.flow.question!.notice, AssessmentNotice.tapOrType);
      rig.log.clear();

      late.complete(const ExtractionResult(answers: {'q_days': '3_plus'}));
      await tester.pumpAndSettle();
      expect(rig.log, isEmpty);
      expect((rig.questionId, rig.number), ('q_days', 2));
    });

    testWidgets('a spoken answer that comes back without a transcript asks '
        'to tap or type', (tester) async {
      final rig = await onDays(tester, voice: true);
      rig.model.reply(const ExtractionResult(answers: {'q_days': 'under_3'}));

      rig.flow.question!.onSpoken!(questionContext(tester), clip());
      await tester.pumpAndSettle();

      expect(rig.flow.question!.notice, AssessmentNotice.tapOrType);
      expect(rig.flow.check, isNull);
    });

    testWidgets('the 1990 button and the warning signs stay live while the '
        'model reads; a sign opens the emergency card at once', (tester) async {
      final rig = await onDays(tester);
      final late = rig.model.hold();

      await typeAnswer(tester, 'three days');
      await tester.pump();
      expect(rig.flow.question!.busy, isTrue);
      final call = tester.widget<FilledButton>(
        find.descendant(
          of: find.byType(Call1990Button),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(call.onPressed, isNotNull);

      await tapText(tester, 'Very sleepy');
      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, isNull);
      rig.log.clear();

      late.complete(const ExtractionResult(answers: {'q_days': '3_plus'}));
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.emergency);
      expect(rig.log, isEmpty);
    });

    testWidgets('Back while the model reads goes back, and the late answer '
        'is dropped', (tester) async {
      final rig = await onDays(tester);
      final late = rig.model.hold();
      await typeAnswer(tester, 'three days');
      await tester.pump();

      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
      rig.log.clear();

      late.complete(const ExtractionResult(answers: {'q_days': '3_plus'}));
      await tester.pumpAndSettle();
      expect(rig.log, isEmpty);
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
    });
  });

  group('extracted answers', () {
    testWidgets('all go to the engine, so questions already answered are '
        'skipped', (tester) async {
      final rig = await onDays(tester);
      rig.model.reply(
        const ExtractionResult(answers: {'q_days': '3_plus', 'q_rash': 'no'}),
      );

      await typeAnswer(tester, 'four days, no rash');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.check, reason: 'q_rash never asked');
      expect(rig.engine.inputs.last.answers, {
        'q_bleeding': 'no',
        'q_days': '3_plus',
        'q_rash': 'no',
      });
      expect(rig.flow.check!.asked, {'q_bleeding', 'q_days'});
    });

    testWidgets('pairs not in the presentation\'s bank are dropped (C5)', (
      tester,
    ) async {
      final rig = await onDays(tester);
      rig.model.reply(
        const ExtractionResult(
          answers: {
            'q_days': 'under_3',
            'q_wheeze': 'yes',
            'q_rash': 'sometimes',
            'q_unknown': 'yes',
          },
        ),
      );

      await typeAnswer(tester, 'two days');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.answers, {
        'q_bleeding': 'no',
        'q_days': 'under_3',
      });
      expect(rig.engine.inputs.last.answers, rig.flow.check!.answers);
    });
  });

  group('unclear answers (C6)', () {
    testWidgets('an uncertain answer is asked again; uncertain again, it is '
        'unsure and never asked again', (tester) async {
      final rig = await onDays(tester);
      rig.model
        ..reply(const ExtractionResult(uncertain: {'q_days'}))
        ..reply(const ExtractionResult(uncertain: {'q_days'}));

      await typeAnswer(tester, 'a while');
      await tester.pumpAndSettle();

      final again = rig.flow.question!;
      expect((again.question?.id, again.number), ('q_days', 3));
      expect(again.notice, AssessmentNotice.askAgain);
      expect(find.text('a while'), findsNothing, reason: 'a fresh screen');

      await typeAnswer(tester, 'some time');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.unsure, {'q_days'});
      expect(rig.engine.inputs.last.unsure, {'q_days'});
      expect(rig.engine.inputs.last.questionsShown, 3);
    });

    testWidgets('nothing matched later in the interview asks the question '
        'again', (tester) async {
      final rig = await onDays(tester);
      rig.model.reply(const ExtractionResult(nothingMatched: true));

      await typeAnswer(tester, 'my knee hurts');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.question);
      expect((rig.questionId, rig.number), ('q_days', 3));
      expect(rig.flow.question!.notice, AssessmentNotice.askAgain);
    });

    testWidgets('an answer about other questions only asks the question on '
        'screen again', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Fever');
      rig.model.reply(const ExtractionResult(answers: {'q_days': 'under_3'}));

      await typeAnswer(tester, 'fever for a day');
      await tester.pumpAndSettle();

      expect((rig.questionId, rig.number), ('q_bleeding', 2));
      expect(rig.flow.question!.notice, AssessmentNotice.askAgain);

      await tapText(tester, 'No');
      expect(showing(tester), Showing.check, reason: 'q_days was filled');
    });

    testWidgets('"I am not sure" is unsure and never asked again', (
      tester,
    ) async {
      final rig = await onDays(tester);

      await tapText(tester, 'I am not sure');

      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.unsure, {'q_days'});
      expect(rig.engine.inputs.last.unsure, {'q_days'});
    });
  });

  group('the open prompt', () {
    testWidgets('nothing matched on the first answer gives the not-covered '
        'card (C10)', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      expect(showing(tester), Showing.question);
      expect(rig.flow.question!.question, isNull);
      rig.model.reply(const ExtractionResult(nothingMatched: true));

      await typeAnswer(tester, 'my knee hurts');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.outcome);
      expect(shownCard(tester).notCovered, isTrue);
      final request = rig.model.requests.single;
      expect(request.currentQuestionId, isNull);
      expect(request.questions.keys, {
        'q_bleeding',
        'q_days',
        'q_rash',
        'q_wheeze',
        'q_phlegm',
        'q_night',
      });
    });

    testWidgets('picks the presentation the answer fills, and skips the '
        'questions it answered', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model.reply(
        const ExtractionResult(answers: {'q_wheeze': 'yes', 'q_phlegm': 'yes'}),
      );

      await typeAnswer(tester, 'wheezy and full of phlegm');
      await tester.pumpAndSettle();

      expect(rig.engine.inputs.last.presentationId, 'cough');
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
      await tapText(tester, 'No');
      expect((rig.questionId, rig.number), ('q_night', 2));
      await tapText(tester, 'Yes');

      expect(showing(tester), Showing.check);
      final check = rig.flow.check!;
      expect(check.answers, {
        'q_wheeze': 'yes',
        'q_phlegm': 'yes',
        'q_bleeding': 'no',
        'q_night': 'yes',
      });
      expect(check.asked, {'q_bleeding', 'q_night'});
      expect(find.text('Also told us'), findsOneWidget);
    });

    testWidgets('an answer that names no problem is asked once more, then '
        'gives the not-covered card', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model
        ..reply(const ExtractionResult(answers: {'q_bleeding': 'no'}))
        ..reply(const ExtractionResult(uncertain: {'q_days'}));

      await typeAnswer(tester, 'no bleeding');
      await tester.pumpAndSettle();
      expect(rig.flow.question!.question, isNull);
      expect(rig.flow.question!.notice, AssessmentNotice.askAgain);

      await typeAnswer(tester, 'just unwell');
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.outcome);
      expect(shownCard(tester).notCovered, isTrue);
    });

    testWidgets('a red-flag answer to a shared screening question is caught '
        'there too', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model.reply(const ExtractionResult(answers: {'q_bleeding': 'yes'}));

      await typeAnswer(tester, 'my gums keep bleeding');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
    });

    testWidgets('shared screening answers carry over; another presentation\'s '
        'own answers are set aside', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model.reply(
        const ExtractionResult(
          answers: {
            'q_bleeding': 'no',
            'q_wheeze': 'yes',
            'q_phlegm': 'yes',
            'q_days': 'under_3',
          },
        ),
      );

      await typeAnswer(tester, 'wheezy, phlegm, a day of fever, no bleeding');
      await tester.pumpAndSettle();

      expect(rig.engine.inputs.last.presentationId, 'cough');
      expect((rig.questionId, rig.number), ('q_night', 1));
      await tapText(tester, 'Yes');
      expect(rig.flow.check!.answers, {
        'q_bleeding': 'no',
        'q_wheeze': 'yes',
        'q_phlegm': 'yes',
        'q_night': 'yes',
      });
    });

    testWidgets('a failed reading uses one of its two tries, keeping the '
        'text; a second failure gives the not-covered card (D1)', (
      tester,
    ) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model
        ..fail()
        ..fail();

      await typeAnswer(tester, 'my knee hurts');
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.question);
      expect(rig.flow.question!.notice, AssessmentNotice.tapOrType);
      expect(find.text('my knee hurts'), findsOneWidget);

      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.outcome);
      expect(shownCard(tester).notCovered, isTrue);
      expect(rig.model.requests, hasLength(2));
    });

    testWidgets('a reading that times out does the same', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model
        ..hold()
        ..hold();

      await typeAnswer(tester, 'my knee hurts');
      await tester.pump(rig.flow.timeout);
      await tester.pumpAndSettle();
      expect(rig.flow.question!.notice, AssessmentNotice.tapOrType);

      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      await tester.pump(rig.flow.timeout);
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.outcome);
      expect(shownCard(tester).notCovered, isTrue);
    });

    testWidgets('after a failure, a reading that names the problem carries '
        'on', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');
      rig.model
        ..fail()
        ..reply(const ExtractionResult(answers: {'q_days': '3_plus'}));

      await typeAnswer(tester, 'fever for days');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(rig.engine.inputs.last.presentationId, 'fever');
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
    });

    testWidgets('a spoken answer on home: its transcript is matched before '
        'any answer from it is used', (tester) async {
      final rig = FlowRig(voice: true);
      await rig.pump(tester);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': '3_plus'},
          transcript: 'fever and vomiting blood',
        ),
      );
      rig.log.clear();

      rig.flow.home.onSpoken!(
        tester.element(find.text('Something else')),
        clip(),
      );
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, bleedingRule.reason);
      expect(rig.log, ['extract', 'matchText:fever and vomiting blood']);
    });

    testWidgets('typed text there is checked before the model too', (
      tester,
    ) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');

      await typeAnswer(tester, 'vomiting blood since morning');
      await tester.pumpAndSettle();

      expect(showing(tester), Showing.emergency);
      expect(rig.model.requests, isEmpty);
    });

    testWidgets('a spoken answer on home starts the interview', (tester) async {
      final rig = FlowRig(voice: true);
      await rig.pump(tester);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': '3_plus'},
          transcript: 'three days of fever',
        ),
      );

      rig.flow.home.onSpoken!(
        tester.element(find.text('Something else')),
        clip(),
      );
      await tester.pumpAndSettle();

      expect(rig.engine.inputs.last.presentationId, 'fever');
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
      expect(rig.model.requests.single.currentQuestionId, isNull);
    });
  });

  group('counting question screens (C11)', () {
    testWidgets('counts every screen, re-asks included, and the cap routes '
        'to the most urgent band', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Cough');
      await tapText(tester, 'No');
      expect((rig.questionId, rig.number), ('q_wheeze', 2));
      rig.model.reply(const ExtractionResult(uncertain: {'q_wheeze'}));

      await typeAnswer(tester, 'sometimes');
      await tester.pumpAndSettle();
      expect((rig.questionId, rig.number), ('q_wheeze', 3));

      await tapText(tester, 'Yes');
      expect(showing(tester), Showing.check);
      expect(rig.engine.inputs.map((i) => i.questionsShown), [0, 1, 2, 3]);

      await tapText(tester, 'Yes, that is right');
      final card = shownCard(tester);
      expect(card.capped, isTrue);
      expect(card.band, UrgencyBand.seeDoctorToday);
    });
  });

  group('the same answers (T4)', () {
    testWidgets('give the same questions and the same card', (tester) async {
      Future<(List<(String?, int)>, OutcomeCard)> run() async {
        final rig = FlowRig();
        rig.model.reply(const ExtractionResult(answers: {'q_days': '3_plus'}));
        await rig.pump(tester);
        final screens = <(String?, int)>[];
        void note() => screens.add((rig.questionId, rig.number!));

        await tapText(tester, 'Fever');
        note();
        await tapText(tester, 'No');
        note();
        await typeAnswer(tester, 'three days');
        await tester.pumpAndSettle();
        note();
        await tapText(tester, 'No');
        await tapText(tester, 'Yes, that is right');
        return (screens, shownCard(tester));
      }

      final (screens, card) = await run();
      final (againScreens, again) = await run();

      expect(againScreens, screens);
      expect(again.band, card.band);
      expect(again.service, card.service);
      expect(again.likelyTest, card.likelyTest);
      expect(again.warningSigns, card.warningSigns);
      expect(
        again.facilities.map((f) => f.id),
        card.facilities.map((f) => f.id),
      );
      expect(
        again.summary.map((l) => (l.question, l.answer)),
        card.summary.map((l) => (l.question, l.answer)),
      );
    });
  });

  group('the profile (A3)', () {
    testWidgets('with a store but no profile, an assessment starts on the '
        'profile screen, not with a guessed age and sex', (tester) async {
      for (final start in ['Fever', 'Something else']) {
        final rig = FlowRig(profiles: InMemoryProfileStore());
        await rig.pump(tester);

        await tapText(tester, start);

        expect(find.byType(ProfileScreen), findsOneWidget, reason: start);
        expect(rig.engine.inputs, isEmpty);
        expect(rig.flow.question, isNull);
      }
    });

    testWidgets('with no store wired (until T12), every patient is the '
        'fallback, and no profile line shows', (tester) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');

      final input = rig.engine.inputs.last;
      expect((input.ageBand, input.sex), (AgeBand.age18To64, Sex.female));
      expect(rig.flow.check!.age, isNull);
      expect(rig.flow.check!.sex, isNull);
      expect(find.textContaining('Age '), findsNothing);
    });
  });

  group('what reaches the model (X1, X2)', () {
    testWidgets('the answer, language, age band, sex and the bank only', (
      tester,
    ) async {
      final profile = Profile(
        name: 'Nimal Perera',
        birthYear: 1990,
        sex: Sex.male,
      );
      final rig = FlowRig(profiles: InMemoryProfileStore(profile));
      await rig.pump(tester);
      await tapText(tester, 'Fever');
      await tapText(tester, 'No');
      rig.model.reply(const ExtractionResult(answers: {'q_days': 'under_3'}));

      await typeAnswer(tester, 'two days');
      await tester.pumpAndSettle();

      final request = rig.model.requests.single;
      expect((request.answer as TypedAnswer).text, 'two days');
      expect(request.language, AppLanguage.en);
      expect(request.ageBand, AgeBand.age18To64);
      expect(request.sex, Sex.male);
      expect(request.currentQuestionId, 'q_days');
      expect(request.questions, {
        'q_bleeding': ['yes', 'no'],
        'q_days': ['under_3', '3_plus'],
        'q_rash': ['yes', 'no'],
      });
      // The profile line is the age and sex, never the name.
      expect(rig.flow.check!.age, 36);
      expect(rig.flow.check!.sex, Sex.male);
      expect(find.textContaining('Nimal'), findsNothing);
    });

    test('only the request builder talks to Gemini: the flow reaches the '
        'model through AnswerExtractor, for a Gemini-written table (#161) '
        'TableGenerator, and for a report photo (#163) ReportReader, and '
        'through nothing else', () {
      // #161: the table generator's interface, its request and the table it
      // gives back are declared in lib/gemini/, so the flow imports those
      // four files and no other from there: not the transport, the request
      // builder or the prompt. It is handed its generator and never makes
      // one. Only the allowed import itself is taken out of its line: what
      // else the line holds, such as a second import, is still checked.
      //
      // #163: two more, for a test report. The report reader's interface is
      // declared in gemini_report_reader.dart, and the values it gives back,
      // which a table request carries, in report_values.dart. The flow is
      // handed its reader and never makes one, and builds no report request:
      // it passes the crop to the reader.
      final tableTypes = RegExp(
        r"^import '\.\./gemini/(gemini_table_generator|generated_presentation|"
        r"generated_table|table_request|gemini_report_reader|report_values)"
        r"\.dart'",
      );
      for (final file in Directory('lib/flow').listSync().whereType<File>()) {
        final imports = file
            .readAsLinesSync()
            .where((l) => l.startsWith('import '))
            .map((l) => l.replaceFirst(tableTypes, ''))
            .join('\n');
        for (final banned in [
          'firebase_ai',
          'firebase_core',
          'package:http',
          'gemini/',
        ]) {
          expect(imports, isNot(contains(banned)), reason: file.path);
        }
        expect(
          file.readAsStringSync(),
          isNot(contains('GeminiTableGenerator')),
          reason: file.path,
        );
        expect(
          file.readAsStringSync(),
          isNot(contains('GeminiReportReader')),
          reason: file.path,
        );
      }
    });
  });

  group('Back', () {
    testWidgets('goes to the screen before, then home, and never closes the '
        'app mid-interview', (tester) async {
      final rig = await onDays(tester);
      expect((rig.questionId, rig.number), ('q_days', 2));

      await systemBack(tester);
      expect(showing(tester), Showing.question);
      expect((rig.questionId, rig.number), ('q_bleeding', 1));

      await systemBack(tester);
      expect(showing(tester), Showing.home);
      expect(rig.systemPops, isEmpty);

      // Home leaves the app as usual.
      await systemBack(tester);
      expect(rig.systemPops, hasLength(1));
    });

    testWidgets('from the check screen goes to the last question, undoing '
        'its answer', (tester) async {
      final rig = await onDays(tester);
      await tapText(tester, 'Under 3 days');
      expect(showing(tester), Showing.check);

      await systemBack(tester);
      expect(showing(tester), Showing.question);
      expect((rig.questionId, rig.number), ('q_days', 2));

      await tapText(tester, '3 days or more');
      expect((rig.questionId, rig.number), ('q_rash', 3));
      expect(rig.systemPops, isEmpty);
    });

    testWidgets('the screen\'s Back button works the same', (tester) async {
      final rig = await onDays(tester);

      await tapText(tester, 'Back');
      expect((rig.questionId, rig.number), ('q_bleeding', 1));
      await tapText(tester, 'Back');
      expect(showing(tester), Showing.home);
    });

    testWidgets('from the open prompt goes home', (tester) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Something else');

      await systemBack(tester);

      expect(showing(tester), Showing.home);
      expect(rig.systemPops, isEmpty);
    });

    testWidgets('a new interview starts fresh', (tester) async {
      final rig = await onDays(tester);
      await systemBack(tester);
      await systemBack(tester);

      await tapText(tester, 'Fever');

      expect((rig.questionId, rig.number), ('q_bleeding', 1));
      expect(rig.engine.inputs.last.answers, isEmpty);
    });
  });
}
