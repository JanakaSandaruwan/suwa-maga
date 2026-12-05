// A profile changed from the check screen's profile line (P3, #64): when the
// profile closes, the flow reads it again. A new age band or sex is a new
// answer, as a fix is (R1); a new age in the same band only changes the
// profile line; a new name changes nothing. The profile screen itself is
// stood in for by changing the store and calling onProfileClosed, as the
// check screen does once the profile pops; profile_link_test.dart in
// test/features/assessment/ runs the real one.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';

import '../fakes/fakes.dart';
import 'flow_support.dart';

/// The rig's year is 2026: born 1986 is 40 (18 to 64), 1985 is 41, 1956 is
/// 70 (65 and over), 2023 is 3 (under 5).
Profile sunil({int birthYear = 1986, Sex sex = Sex.male, String? name}) =>
    Profile(name: name ?? 'Sunil Perera', birthYear: birthYear, sex: sex);

/// A store whose next reads can be held, or fail.
class _Store extends InMemoryProfileStore {
  _Store(super.profile);

  Completer<void>? gate;
  bool fail = false;

  @override
  Future<Profile?> load() async {
    await gate?.future;
    if (fail) throw StateError('unreadable');
    return profile;
  }
}

/// The flow content with fever's causes limited: the serious one to women,
/// and one more for 65 and over only, which no answer rules out.
ContentBundle limitedContent() {
  final content = flowContent();
  final fever = content.presentation('fever')!;
  Differential limit(
    Differential d, {
    Set<AgeBand> ageBands = const {},
    Set<Sex> sexes = const {},
  }) => Differential(
    id: d.id,
    label: d.label,
    band: d.band,
    service: d.service,
    warningSigns: d.warningSigns,
    mustNotMiss: d.mustNotMiss,
    likelyTest: d.likelyTest,
    ageBands: ageBands,
    sexes: sexes,
  );
  return ContentBundle(
    contentVersion: 'flow-test-limited',
    redFlags: content.redFlags,
    presentations: [
      Presentation(
        id: fever.id,
        reviewedBy: fever.reviewedBy,
        label: fever.label,
        hint: fever.hint,
        questionCap: fever.questionCap,
        differentials: [
          for (final d in fever.differentials)
            d.id == 'f_serious' ? limit(d, sexes: {Sex.female}) : d,
          Differential(
            id: 'f_older',
            label: text('Cause f_older'),
            band: UrgencyBand.seeDoctorSoon,
            service: 'opd',
            warningSigns: [text('Sign f_older')],
            ageBands: const {AgeBand.age65Plus},
          ),
        ],
        questions: fever.questions,
        evidence: fever.evidence,
      ),
      ...content.presentations.where((p) => p.id != fever.id),
    ],
    notCovered: content.notCovered,
    directory: content.directory,
  );
}

void main() {
  /// Starts an interview for [profile] and taps [answers] to the check
  /// screen.
  Future<(FlowRig, _Store)> toCheck(
    WidgetTester tester,
    List<String> answers, {
    Profile? profile,
    ContentBundle? content,
  }) async {
    final store = _Store(profile ?? sunil());
    final rig = FlowRig(content: content, profiles: store);
    await rig.pump(tester);
    await tapText(tester, 'Fever');
    for (final answer in answers) {
      await tapText(tester, answer);
    }
    expect(showing(tester), Showing.check);
    return (rig, store);
  }

  BuildContext checkContext(WidgetTester tester) =>
      tester.element(find.byType(CheckView));

  /// What the check screen does once the profile it opened pops.
  Future<void> closeProfile(WidgetTester tester, FlowRig rig) async {
    rig.flow.check!.onProfileClosed!(checkContext(tester));
    await tester.pumpAndSettle();
  }

  const days3Plus = ['No', '3 days or more', 'No'];
  const under3 = ['No', 'Under 3 days'];

  group('a profile changed from the check screen (P3)', () {
    testWidgets('a year of birth that makes the patient under 5 is a new '
        'answer: the under-5 red flags run at once (R1, R5)', (tester) async {
      final (rig, store) = await toCheck(tester, days3Plus);
      expect(rig.flow.check!.age, 40);
      rig.log.clear();

      store.profile = sunil(birthYear: 2023);
      await closeProfile(tester, rig);

      expect(rig.log, ['matchAnswers']);
      expect(showing(tester), Showing.emergency);
      expect(shownEmergency(tester).reason, childFeverRule.reason);
    });

    testWidgets('into 65 and over: the engine runs again with the new band, '
        'a cause for that band now counts, and the check screen shows the '
        'new age (C7, T4)', (tester) async {
      final content = limitedContent();
      final (rig, store) = await toCheck(tester, under3, content: content);
      final engineRuns = rig.engine.inputs.length;
      // At 40, confirming now would give self care.
      expect(
        TableDifferentialEngine(content).next(rig.engine.inputs.last),
        isA<EngineOutcome>().having(
          (o) => o.band,
          'band',
          UrgencyBand.selfCare,
        ),
      );
      rig.log.clear();

      store.profile = sunil(birthYear: 1956);
      await closeProfile(tester, rig);

      expect(rig.log, ['matchAnswers', 'engine']);
      expect(rig.engine.inputs, hasLength(engineRuns + 1));
      final input = rig.engine.inputs.last;
      expect((input.ageBand, input.sex), (AgeBand.age65Plus, Sex.male));
      expect(input.answers, {'q_bleeding': 'no', 'q_days': 'under_3'});
      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.age, 70);
      expect(find.text('Age 70, male'), findsOneWidget);
      expect(find.text('Age 40, male'), findsNothing);

      await tapText(tester, 'Yes, that is right');
      final card = shownCard(tester);
      // At 70 the cause for 65 and over is still there, and the card takes
      // its band.
      expect(card.band, UrgencyBand.seeDoctorSoon);

      // T4: the same as an interview started with the new profile.
      final (fresh, _) = await toCheck(
        tester,
        under3,
        profile: sunil(birthYear: 1956),
        content: content,
      );
      await tapText(tester, 'Yes, that is right');
      expect(shownCard(tester).band, card.band);
      expect(shownCard(tester).service, card.service);
      expect(fresh.engine.inputs.last.ageBand, AgeBand.age65Plus);
    });

    testWidgets('a changed sex runs the engine again with it, the outcome '
        'changes, and only the age band and sex reach the model (C7, X2)', (
      tester,
    ) async {
      final content = limitedContent();
      final (rig, store) = await toCheck(tester, days3Plus, content: content);
      // For a man, the serious cause doesn't apply and the other is ruled
      // out: confirming now would give the not-covered card.
      expect(
        TableDifferentialEngine(content).next(rig.engine.inputs.last),
        isA<NotCovered>(),
      );
      rig.log.clear();

      store.profile = sunil(sex: Sex.female);
      await closeProfile(tester, rig);

      expect(rig.log, ['matchAnswers', 'engine']);
      expect(rig.engine.inputs.last.sex, Sex.female);
      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.sex, Sex.female);
      expect(find.text('Age 40, female'), findsOneWidget);

      // Back to the last question: a typed answer now carries the new sex,
      // and still nothing else about the patient.
      await systemBack(tester);
      expect(rig.questionId, 'q_rash');
      rig.model.reply(const ExtractionResult(answers: {'q_rash': 'no'}));
      await typeAnswer(tester, 'no rash');
      await tester.pumpAndSettle();
      final request = rig.model.requests.single;
      expect((request.ageBand, request.sex), (AgeBand.age18To64, Sex.female));

      expect(showing(tester), Showing.check);
      await tapText(tester, 'Yes, that is right');
      final card = shownCard(tester);
      expect(card.notCovered, isFalse);
      expect(card.band, UrgencyBand.seeDoctorToday);
    });

    testWidgets('a new age in the same band only changes the profile line', (
      tester,
    ) async {
      final (rig, store) = await toCheck(tester, under3);
      final before = rig.flow.check!;
      rig.log.clear();

      store.profile = sunil(birthYear: 1985);
      await closeProfile(tester, rig);

      expect(rig.log, isEmpty, reason: 'nothing the engine reads changed');
      expect(showing(tester), Showing.check);
      expect(rig.flow.check!.age, 41);
      expect(rig.flow.check!.answers, before.answers);
      expect(find.text('Age 41, male'), findsOneWidget);
    });

    testWidgets('a new name changes nothing in the interview', (tester) async {
      final (rig, store) = await toCheck(tester, under3);
      final before = rig.flow.check;
      rig.log.clear();

      store.profile = sunil(name: 'Sunil Silva');
      await closeProfile(tester, rig);

      expect(rig.log, isEmpty);
      expect(rig.flow.check, same(before));
      expect(find.text('Age 40, male'), findsOneWidget);
      await tapText(tester, 'Yes, that is right');
      expect(shownCard(tester).band, UrgencyBand.selfCare);
    });

    testWidgets('a profile that can\'t be read leaves the patient as it was', (
      tester,
    ) async {
      final (rig, store) = await toCheck(tester, under3);
      final before = rig.flow.check;
      rig.log.clear();

      store
        ..profile = sunil(birthYear: 2023)
        ..fail = true;
      await closeProfile(tester, rig);

      expect(tester.takeException(), isNull);
      expect(rig.log, isEmpty);
      expect(rig.flow.check, same(before));
    });

    group('Confirm while the profile is still being read', () {
      testWidgets('waits for it; a new age band replaces the check screen, '
          'so no card is built for the old patient', (tester) async {
        final (rig, store) = await toCheck(tester, days3Plus);
        store
          ..profile = sunil(birthYear: 2023)
          ..gate = Completer();
        rig.flow.check!.onProfileClosed!(checkContext(tester));
        await tester.pump();

        rig.flow.check!.onConfirm(checkContext(tester));
        await tester.pumpAndSettle();
        expect(showing(tester), Showing.check, reason: 'waiting');

        store.gate!.complete();
        await tester.pumpAndSettle();
        expect(showing(tester), Showing.emergency);
        expect(shownEmergency(tester).reason, childFeverRule.reason);
      });

      testWidgets('waits for it, then goes ahead when nothing the engine '
          'reads changed', (tester) async {
        final (rig, store) = await toCheck(tester, under3);
        store
          ..profile = sunil(name: 'Sunil Silva')
          ..gate = Completer();
        rig.flow.check!.onProfileClosed!(checkContext(tester));
        await tester.pump();

        rig.flow.check!.onConfirm(checkContext(tester));
        await tester.pumpAndSettle();
        expect(showing(tester), Showing.check, reason: 'waiting');

        store.gate!.complete();
        await tester.pumpAndSettle();
        expect(showing(tester), Showing.outcome);
        expect(shownCard(tester).band, UrgencyBand.selfCare);
      });
    });

    testWidgets('with no store wired there is no profile to open', (
      tester,
    ) async {
      final rig = FlowRig();
      await rig.pump(tester);
      await tapText(tester, 'Fever');
      await tapText(tester, 'No');
      await tapText(tester, 'Under 3 days');

      expect(rig.flow.check!.onProfileClosed, isNull);
    });
  });
}
