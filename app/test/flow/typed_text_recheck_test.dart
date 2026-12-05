// What the patient typed or said, matched again (T35, #69): the flow keeps
// the interview's typed answers and transcripts in memory, and on a fix or a
// new age band or sex matches them again with the current patient, then the
// answers, then runs the engine (R1, E3 order). So a text-only red flag
// limited to under 5 fires on words typed as an adult once the profile says
// under 5 (R5). The text never reaches the model, and goes with the
// interview (P4, X1). The profile screen is stood in for as in
// profile_change_test.dart: change the store, then call onProfileClosed.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';

import 'flow_support.dart';

/// Text only (patterns, no `when`) and limited to under 5: the rule that
/// could not fire on words typed before the profile said under 5.
final childFitRule = RedFlagRule(
  id: 'rf_child_fit',
  reason: text('a fit in a young child'),
  patterns: const {
    'en': ['had a fit'],
  },
  ageBands: const {AgeBand.under5},
);

/// The flow content with [childFitRule] added.
ContentBundle recheckContent() {
  final content = flowContent();
  return ContentBundle(
    contentVersion: 'flow-test-recheck',
    redFlags: RedFlags(
      reviewedBy: content.redFlags.reviewedBy,
      rules: [...content.redFlags.rules, childFitRule],
    ),
    presentations: content.presentations,
    notCovered: content.notCovered,
    directory: content.directory,
  );
}

/// The rig's year is 2026: born 1986 is 40 (18 to 64), 1956 is 70 (65 and
/// over), 2023 is 3 (under 5).
Profile kamal({int birthYear = 1986, Sex sex = Sex.male}) =>
    Profile(name: 'Kamal Perera', birthYear: birthYear, sex: sex);

const _under5 = 2023;

void main() {
  /// A rig with [childFitRule], for [kamal] as an adult.
  Future<(FlowRig, HeldProfileStore)> start(
    WidgetTester tester, {
    bool voice = false,
  }) async {
    final store = HeldProfileStore(kamal());
    final rig = FlowRig(
      content: recheckContent(),
      profiles: store,
      voice: voice,
    );
    await rig.pump(tester);
    return (rig, store);
  }

  /// Fever, then "No" to the screening question: on "How many days".
  Future<(FlowRig, HeldProfileStore)> onDays(
    WidgetTester tester, {
    bool voice = false,
  }) async {
    final (rig, store) = await start(tester, voice: voice);
    await tapText(tester, 'Fever');
    await tapText(tester, 'No');
    expect(rig.questionId, 'q_days');
    return (rig, store);
  }

  /// Types [words] on the screen showing, read by the model as [answers].
  Future<void> say(
    WidgetTester tester,
    FlowRig rig,
    String words,
    Map<String, String> answers,
  ) async {
    rig.model.reply(ExtractionResult(answers: answers));
    await typeAnswer(tester, words);
    await tester.pumpAndSettle();
  }

  BuildContext checkContext(WidgetTester tester) =>
      tester.element(find.byType(CheckView));

  /// What the check screen does once the profile it opened pops.
  Future<void> closeProfile(WidgetTester tester, FlowRig rig) async {
    rig.flow.check!.onProfileClosed!(checkContext(tester));
    await tester.pumpAndSettle();
  }

  group('a new age band or sex matches what was typed or said again', () {
    testWidgets('a text-only rule for under 5 fires on words typed as an '
        'adult, once the year of birth makes the patient under 5 (R5)', (
      tester,
    ) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'two days, and he had a fit', {
        'q_days': 'under_3',
      });
      // At 40 the rule doesn't apply.
      expect(showing(tester), Showing.check);
      rig.log.clear();

      store.profile = kamal(birthYear: _under5);
      await closeProfile(tester, rig);

      // The kept text first: its hit ends the interview before the answers.
      expect(rig.log, ['matchText:two days, and he had a fit']);
      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, childFitRule.reason);
      expect(rig.model.requests, hasLength(1), reason: 'no model call');
    });

    testWidgets('a spoken answer\'s transcript is kept and matched again '
        'too', (tester) async {
      final (rig, store) = await onDays(tester, voice: true);
      rig.model.reply(
        const ExtractionResult(
          answers: {'q_days': 'under_3'},
          transcript: 'he had a fit yesterday',
        ),
      );
      rig.flow.question!.onSpoken!(
        questionContext(tester),
        SpokenAnswer(Uint8List.fromList([1, 2, 3]), mimeType: 'audio/mp4'),
      );
      await tester.pumpAndSettle();
      expect(showing(tester), Showing.check);
      rig.log.clear();

      store.profile = kamal(birthYear: _under5);
      await closeProfile(tester, rig);

      expect(rig.log, ['matchText:he had a fit yesterday']);
      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, childFitRule.reason);
    });

    testWidgets('every kept text, the open prompt\'s included, oldest first, '
        'then the answers, then the engine (E3 order)', (tester) async {
      for (final (change, after) in [
        ('a new sex', kamal(sex: Sex.female)),
        ('a new age band', kamal(birthYear: 1956)),
      ]) {
        final (rig, store) = await start(tester);
        await tapText(tester, 'Something else');
        await say(tester, rig, 'fever for two days', {'q_days': 'under_3'});
        expect(rig.questionId, 'q_bleeding', reason: change);
        await say(tester, rig, 'no bleeding', {'q_bleeding': 'no'});
        expect(showing(tester), Showing.check, reason: change);
        rig.log.clear();

        store.profile = after;
        await closeProfile(tester, rig);

        expect(rig.log, [
          'matchText:fever for two days',
          'matchText:no bleeding',
          'matchAnswers',
          'engine',
        ], reason: change);
        expect(showing(tester), Showing.check, reason: change);
      }
    });

    group('a profile read that lands after Back left the check screen', () {
      /// "he had a fit" typed as an adult, then the profile made under 5
      /// while Back goes to "How many days": the read lands on the question.
      Future<FlowRig> landedOnQuestion(
        WidgetTester tester, {
        bool voice = false,
      }) async {
        final (rig, store) = await onDays(tester, voice: voice);
        await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
        store
          ..profile = kamal(birthYear: _under5)
          ..gate = Completer();
        rig.flow.check!.onProfileClosed!(checkContext(tester));
        await tester.pump();
        await systemBack(tester);
        expect(rig.questionId, 'q_days');
        rig.log.clear();

        store.gate!.complete();
        await tester.pumpAndSettle();
        expect(rig.log, isEmpty, reason: 'nothing runs until the answer');
        expect(showing(tester), Showing.question);
        return rig;
      }

      /// The stand-in model answering, failing, or never answering.
      final models = <(String, void Function(ScriptedExtractor))>[
        ('answers', (m) => m.reply(const ExtractionResult())),
        ('fails', (m) => m.fail()),
        ('never answers', (m) => m.hold()),
      ];

      testWidgets('a tapped answer matches the kept text first', (
        tester,
      ) async {
        final rig = await landedOnQuestion(tester);

        await tapText(tester, 'Under 3 days');

        expect(rig.log, ['matchText:he had a fit']);
        expect(showing(tester), Showing.emergency);
        expect(shownEmergency(tester).reason, childFitRule.reason);
      });

      testWidgets('a typed answer: its own text, then the kept text, before '
          'any model call, whatever the model does (E3)', (tester) async {
        for (final (model, set) in models) {
          final rig = await landedOnQuestion(tester);
          set(rig.model);

          await typeAnswer(tester, 'two days');
          await tester.pumpAndSettle();

          expect(rig.log, [
            'matchText:two days',
            'matchText:he had a fit',
          ], reason: model);
          expect(showing(tester), Showing.emergency, reason: model);
          expect(shownEmergency(tester).reason, childFitRule.reason);
          expect(
            rig.model.requests,
            hasLength(1),
            reason: 'only "he had a fit"',
          );
        }
      });

      testWidgets('a spoken answer: the kept text before the call, whatever '
          'the model does, and the clip is wiped (E3)', (tester) async {
        for (final (model, set) in models) {
          final rig = await landedOnQuestion(tester, voice: true);
          set(rig.model);
          final spoken = SpokenAnswer(
            Uint8List.fromList([1, 2, 3]),
            mimeType: 'audio/mp4',
          );

          rig.flow.question!.onSpoken!(questionContext(tester), spoken);
          await tester.pumpAndSettle();

          expect(rig.log, ['matchText:he had a fit'], reason: model);
          expect(showing(tester), Showing.emergency, reason: model);
          expect(shownEmergency(tester).reason, childFitRule.reason);
          expect(rig.model.requests, hasLength(1), reason: model);
          expect(spoken.audio, everyElement(0), reason: model);
        }
      });

      testWidgets('with nothing to catch, a typed answer goes on to the model, '
          'and after the call only the answers and the engine run', (
        tester,
      ) async {
        final (rig, store) = await onDays(tester);
        await say(tester, rig, 'two days', {'q_days': 'under_3'});
        store
          ..profile = kamal(sex: Sex.female)
          ..gate = Completer();
        rig.flow.check!.onProfileClosed!(checkContext(tester));
        await tester.pump();
        await systemBack(tester);
        store.gate!.complete();
        await tester.pumpAndSettle();
        rig.log.clear();

        await say(tester, rig, 'three days', {'q_days': '3_plus'});

        expect(rig.log, [
          'matchText:three days',
          'matchText:two days',
          'matchText:three days',
          'matchAnswers',
          'extract',
          'matchAnswers',
          'engine',
        ]);
        expect(rig.questionId, 'q_rash');
        expect(rig.model.requests.last.sex, Sex.female);
      });
    });
  });

  group('a fix matches what was typed or said again', () {
    // A fix changes answers only. matchText reads the text and the age band,
    // and every kept text has been matched against the current band, when
    // it was typed or said and again on each change of band, so a fix alone
    // can't make a text-only rule newly match. The case where a fix or an
    // answer does is above: a band that changed while a question was on
    // screen. Here the order is shown.
    testWidgets('kept text, then the answers, then the engine, for a new '
        'answer and for "I am not sure"; an ordinary answer runs only its own '
        'check', (tester) async {
      final (rig, _) = await onDays(tester);
      await say(tester, rig, 'two days', {'q_days': 'under_3'});
      expect(showing(tester), Showing.check);
      rig.log.clear();

      await tapText(tester, 'Label q_days');
      await tapText(tester, '3 days or more');
      expect(rig.log, ['matchText:two days', 'matchAnswers', 'engine']);
      expect(rig.questionId, 'q_rash');
      rig.log.clear();

      await tapText(tester, 'No');
      expect(rig.log, ['matchAnswers', 'engine']);
      expect(showing(tester), Showing.check);
      rig.log.clear();

      await tapText(tester, 'Label q_rash');
      await tapText(tester, 'I am not sure');
      expect(rig.log, ['matchText:two days', 'matchAnswers', 'engine']);
      expect(rig.flow.check!.unsure, {'q_rash'});
    });

    testWidgets('a fix that is a red flag itself: the kept text first, then '
        'the answers end the interview', (tester) async {
      final (rig, _) = await onDays(tester);
      await say(tester, rig, 'two days', {'q_days': 'under_3'});
      rig.log.clear();

      await tapText(tester, 'Label q_bleeding');
      await tapText(tester, 'Yes');

      expect(rig.log, ['matchText:two days', 'matchAnswers']);
      expect(showing(tester), Showing.emergency);
    });
  });

  group('the first check is unchanged (E3)', () {
    testWidgets('a typed answer matches its own text before the model, and '
        'not the kept text again', (tester) async {
      final (rig, _) = await start(tester);
      await tapText(tester, 'Fever');
      await say(tester, rig, 'he had a fit, no bleeding', {'q_bleeding': 'no'});
      expect(rig.questionId, 'q_days');
      rig.log.clear();

      await say(tester, rig, 'two days', {'q_days': 'under_3'});

      expect(rig.log, [
        'matchText:two days',
        'extract',
        'matchAnswers',
        'engine',
      ]);
    });
  });

  group('the kept text never reaches the model (X1)', () {
    testWidgets('a re-check calls no model, and a later request carries only '
        'its own answer', (tester) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
      rig.log.clear();

      store.profile = kamal(sex: Sex.female);
      await closeProfile(tester, rig);
      expect(rig.log, isNot(contains('extract')));
      expect(rig.model.requests, hasLength(1));

      await systemBack(tester);
      expect(rig.questionId, 'q_days');
      await say(tester, rig, 'two days', {'q_days': 'under_3'});

      expect(rig.model.requests, hasLength(2));
      final request = rig.model.requests.last;
      expect((request.answer as TypedAnswer).text, 'two days');
      expect((request.ageBand, request.sex), (AgeBand.age18To64, Sex.female));
      expect(request.currentQuestionId, 'q_days');
      expect(request.questions, {
        'q_bleeding': ['yes', 'no'],
        'q_days': ['under_3', '3_plus'],
        'q_rash': ['yes', 'no'],
      });
    });

    test('the flow logs nothing and saves nothing', () {
      for (final file in Directory('lib/flow').listSync().whereType<File>()) {
        final source = file.readAsStringSync();
        for (final banned in [
          'print(',
          'debugPrint',
          'dart:developer',
          '.save(',
          'SessionStore',
        ]) {
          expect(source, isNot(contains(banned)), reason: file.path);
        }
      }
    });
  });

  group('the kept text goes with the interview (P4)', () {
    /// A new interview for [kamal] as an adult, tapped to the check screen,
    /// then made under 5. A "had a fit" kept from an earlier interview would
    /// give the emergency card; with nothing kept only the answers and the
    /// engine run.
    Future<void> expectNothingKept(
      WidgetTester tester,
      FlowRig rig,
      HeldProfileStore store,
    ) async {
      expect(showing(tester), Showing.home);
      store.profile = kamal();
      await tapText(tester, 'Fever');
      await tapText(tester, 'No');
      await tapText(tester, 'Under 3 days');
      expect(showing(tester), Showing.check);
      rig.log.clear();

      store.profile = kamal(birthYear: _under5);
      await closeProfile(tester, rig);

      expect(rig.log, ['matchAnswers', 'engine']);
      expect(showing(tester), Showing.check);
    }

    /// Home through the router, as the card screens' buttons go.
    Future<void> goHome(WidgetTester tester, Type screen) async {
      GoRouter.of(tester.element(find.byType(screen))).go(Routes.home);
      await tester.pumpAndSettle();
    }

    testWidgets('after the outcome card', (tester) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
      await tapText(tester, 'Yes, that is right');
      expect(showing(tester), Showing.outcome);
      await goHome(tester, OutcomeScreen);

      await expectNothingKept(tester, rig, store);
    });

    testWidgets('after the emergency card', (tester) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
      await tapText(tester, 'Label q_bleeding');
      await tapText(tester, 'Yes');
      expect(showing(tester), Showing.emergency);
      await goHome(tester, EmergencyScreen);

      await expectNothingKept(tester, rig, store);
    });

    testWidgets('after Back to home, even when the reading failed', (
      tester,
    ) async {
      final (rig, store) = await onDays(tester);
      rig.model.fail();
      await typeAnswer(tester, 'he had a fit');
      await tester.pumpAndSettle();
      expect(rig.questionId, 'q_days');
      await systemBack(tester);
      await systemBack(tester);

      await expectNothingKept(tester, rig, store);
    });

    testWidgets('after the main problem line goes home', (tester) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
      await tapText(tester, 'Fever');

      await expectNothingKept(tester, rig, store);
    });

    testWidgets('when a new interview starts while the last one is still '
        'open', (tester) async {
      final (rig, store) = await onDays(tester);
      await say(tester, rig, 'he had a fit', {'q_days': 'under_3'});
      // Home by a route change the flow doesn't see: the interview is open.
      await goHome(tester, CheckView);

      await expectNothingKept(tester, rig, store);
    });
  });
}
