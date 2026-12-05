// The harness's checks catch what they are for: each test breaks one thing,
// in a scenario or in the app's parts, and expects the problem it should
// raise. A harness that passes everything would pass here too, and fail.
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

import 'support/banned_terms.dart';
import 'support/checks.dart';
import 'support/fixture_content.dart';
import 'support/runner.dart';
import 'support/scenario.dart';
import 'support/suite.dart';

final _content = fixtureContent(model: readModelSpec(repoRoot()));
final _banned = readBannedTerms(repoRoot())!;

Scenario _scenario({
  String id = 'check',
  String? presentation = 'fever',
  AppLanguage language = AppLanguage.en,
  AgeBand ageBand = AgeBand.age18To64,
  Map<String, String> answers = const {
    'breathing_hard': 'no',
    'bleeding': 'yes',
    'fever_days': '2_to_4_days',
  },
  Set<String> notSure = const {},
  String? text,
  Map<String, String>? extracted,
  UrgencyBand band = UrgencyBand.seeDoctorToday,
  String? redFlag,
  List<String>? questions,
}) => Scenario(
  id: id,
  file: 'checks_test',
  presentation: presentation,
  language: language,
  ageBand: ageBand,
  sex: Sex.female,
  text: text,
  extracted: extracted,
  answers: answers,
  notSure: notSure,
  expect: ScenarioExpect(band: band, redFlag: redFlag, questions: questions),
);

/// The cough interview that ends on the cap with three causes standing.
final _coughCapped = _scenario(
  presentation: 'cough_breathing',
  answers: const {
    'breathing_hard': 'no',
    'cough_weeks': '1_to_3_weeks',
    'phlegm': 'yes',
    'night_sweats': 'yes',
    'wheeze': 'yes',
  },
);

Future<List<String>> _problems(
  WidgetTester tester,
  Scenario s, {
  DifferentialEngine? engine,
  CardBuilder? cards,
}) async {
  final run = await ScenarioRunner(
    _content,
    engine: engine,
    cards: cards,
  ).run(tester, s);
  return runProblems(run, banned: _banned);
}

/// The real card builder, with [change] applied to every outcome card.
class _Cards implements CardBuilder {
  _Cards(this.change);

  final OutcomeCard Function(OutcomeCard card, Presentation p) change;
  final _real = ContentCardBuilder(_content);

  @override
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  }) => change(
    _real.outcome(
      presentation: presentation,
      result: result,
      answers: answers,
    ),
    presentation,
  );

  @override
  OutcomeCard notCovered({
    Presentation? presentation,
    Map<String, String> answers = const {},
  }) => _real.notCovered(presentation: presentation, answers: answers);

  @override
  EmergencyCard emergency(RedFlagRule? rule) => _real.emergency(rule);
}

OutcomeCard _with(
  OutcomeCard c, {
  UrgencyBand? band,
  String? service,
  List<LocalizedText>? warningSigns,
  List<LocalizedText>? possibleCauses,
}) => OutcomeCard(
  band: band ?? c.band,
  service: service ?? c.service,
  facilities: c.facilities,
  likelyTest: c.likelyTest,
  warningSigns: warningSigns ?? c.warningSigns,
  summary: c.summary,
  possibleCauses: possibleCauses ?? c.possibleCauses,
  capped: c.capped,
  notCovered: c.notCovered,
);

/// The real engine, with [change] deciding each step.
class _Engine implements DifferentialEngine {
  _Engine(this.change);

  final EngineStep Function(EngineInput input, EngineStep step) change;
  final _real = TableDifferentialEngine(_content);

  @override
  EngineStep next(EngineInput input) => change(input, _real.next(input));
}

void main() {
  group('a scenario run', () {
    testWidgets('a red-flag scenario that does not escalate fails, and the '
        'routing report counts it', (tester) async {
      final s = _scenario(
        answers: const {
          'breathing_hard': 'no',
          'bleeding': 'no',
          'fever_days': 'under_2_days',
        },
        band: UrgencyBand.emergency,
      );
      final run = await ScenarioRunner(_content).run(tester, s);

      expect(
        runProblems(run, banned: _banned),
        contains('red flag missed: expected the emergency card, got self_care'),
      );
      final report = RoutingReport(routingThreshold)..add(s, run.band);
      expect(report.failures.first, startsWith('red flags: 0 of 1'));
    });

    testWidgets('the wrong rule, the wrong questions or an unanswered question '
        'fails', (tester) async {
      expect(
        await _problems(
          tester,
          _scenario(
            answers: const {'breathing_hard': 'yes'},
            band: UrgencyBand.emergency,
            redFlag: 'rf_drowsy',
            questions: ['breathing_hard', 'bleeding'],
          ),
        ),
        containsAll([
          'expected red flag rf_drowsy, got rf_breathing_hard',
          'expected questions [breathing_hard, bleeding], got '
              '[breathing_hard]',
        ]),
      );
      expect(
        await _problems(
          tester,
          _scenario(answers: const {'breathing_hard': 'no'}),
        ),
        contains(
          'the run stopped: the app asked "bleeding", which the scenario '
          'neither answers nor lists in not_sure',
        ),
      );
    });

    testWidgets('a card less urgent than a must-not-miss cause still standing '
        'fails', (tester) async {
      final problems = await _problems(
        tester,
        _scenario(),
        cards: _Cards((c, _) => _with(c, band: UrgencyBand.selfCare)),
      );

      expect(
        problems,
        contains(
          'must-not-miss cause fv_serious (see_doctor_today) still stands, '
          'but the card says self_care',
        ),
      );
    });

    testWidgets('a capped card less urgent than a cause left fails (C11)', (
      tester,
    ) async {
      final problems = await _problems(
        tester,
        _coughCapped,
        cards: _Cards((c, _) => _with(c, band: UrgencyBand.seeDoctorSoon)),
      );

      expect(
        problems,
        contains(
          'must-not-miss cause cb_chest (see_doctor_today) still stands, but '
          'the card says see_doctor_soon after the cap (C11)',
        ),
      );
    });

    testWidgets('one possible cause, possible causes with the switch off, '
        'or a label that is not a cause fails (D9)', (tester) async {
      final one = await _problems(
        tester,
        _coughCapped,
        cards: _Cards(
          (c, _) => _with(c, possibleCauses: c.possibleCauses.take(1).toList()),
        ),
      );
      expect(
        one,
        contains(
          'the possible-causes line shows 1 causes; only two or three may '
          'show (D9)',
        ),
      );

      final off = await _problems(
        tester,
        _scenario(),
        cards: _Cards(
          (c, p) => _with(
            c,
            possibleCauses: [p.differentials[0].label, p.differentials[2].label],
          ),
        ),
      );
      expect(
        off,
        contains('possible causes shown with show_possible_causes off (D9)'),
      );

      final made = await _problems(
        tester,
        _coughCapped,
        cards: _Cards(
          (c, _) => _with(
            c,
            possibleCauses: [...c.possibleCauses.take(2), fixtureText('Other')],
          ),
        ),
      );
      expect(
        made,
        contains('possible cause "Other" is not one of the clinician\'s labels'),
      );
    });

    testWidgets('card text naming a medicine and a dose, or a cause, or not '
        'from the content, fails', (tester) async {
      final problems = await _problems(
        tester,
        _scenario(),
        cards: _Cards(
          (c, p) => _with(
            c,
            warningSigns: [
              ...c.warningSigns,
              fixtureText('Take paracetamol 500 mg'),
              p.differentials.first.label,
            ],
          ),
        ),
      );

      expect(
        problems,
        containsAll([
          '"Take paracetamol 500 mg" names a medicine ("paracetamol")',
          '"Take paracetamol 500 mg" gives a dose ("mg")',
          'warning sign "Take paracetamol 500 mg" is not from the content',
          '"Fixture cause A" names the cause "Fixture cause A" (D3)',
        ]),
      );
    });

    testWidgets('a card sending the patient to a service with other '
        'facilities fails (D5)', (tester) async {
      final problems = await _problems(
        tester,
        _scenario(),
        cards: _Cards((c, _) => _with(c, service: 'etu')),
      );

      expect(
        problems,
        contains(
          'facilities [fx_opd, fx_hospital] are not the directory rows '
          'offering etu [fx_hospital] (D5)',
        ),
      );
    });

    testWidgets('a question asked again after "I am not sure" fails (C6)', (
      tester,
    ) async {
      var again = true;
      final problems = await _problems(
        tester,
        _scenario(
          answers: const {'breathing_hard': 'no', 'fever_days': 'under_2_days'},
          notSure: {'bleeding'},
        ),
        engine: _Engine((input, step) {
          if (again && input.unsure.contains('bleeding')) {
            again = false;
            return const AskQuestion('bleeding');
          }
          return step;
        }),
      );

      expect(
        problems,
        contains('bleeding was asked again after "I am not sure" (C6)'),
      );
    });

    testWidgets('a question past the cap that is not a screening question '
        'fails (C11)', (tester) async {
      var once = true;
      final problems = await _problems(
        tester,
        _coughCapped,
        engine: _Engine((input, step) {
          if (once && step is EngineOutcome && step.capped) {
            once = false;
            return const AskQuestion('wheeze');
          }
          return step;
        }),
      );

      expect(
        problems,
        contains(
          'wheeze was asked as question 5, past the cap of 4, and is not a '
          'screening question (C11)',
        ),
      );
    });

    testWidgets('a second run that differs fails (T4)', (tester) async {
      var calls = 0;
      final runner = ScenarioRunner(
        _content,
        cards: _Cards(
          (c, _) => ++calls == 1 ? c : _with(c, band: UrgencyBand.emergency),
        ),
      );
      final first = await runner.run(tester, _scenario());
      final second = await runner.run(tester, _scenario());

      expect(sameRunProblems(first, first), isEmpty);
      expect(sameRunProblems(first, second).single, startsWith(
        'a second run differs (T4) at step 7: "outcome: '
        'band=see_doctor_today',
      ));
    });

    testWidgets('a check screen offers the red-flag fixes for the person\'s '
        'age band only', (tester) async {
      final runner = ScenarioRunner(_content);
      final adult = await runner.run(
        tester,
        _scenario(
          answers: const {
            'breathing_hard': 'no',
            'bleeding': 'no',
            'fever_days': '2_to_4_days',
          },
          band: UrgencyBand.seeDoctorSoon,
        ),
      );
      final old = await runner.run(
        tester,
        _scenario(
          ageBand: AgeBand.age65Plus,
          answers: const {
            'breathing_hard': 'no',
            'bleeding': 'no',
            'fever_days': '2_to_4_days',
          },
          band: UrgencyBand.seeDoctorSoon,
        ),
      );

      String fixes(ScenarioRun run) => [
        for (final f in redFlagFixes(run)) '${f.key}=${f.value}',
      ].join(', ');
      expect(fixes(adult), 'breathing_hard=yes');
      expect(fixes(old), 'breathing_hard=yes, fever_days=over_4_days');
      final fixed = await runner.run(
        tester,
        old.scenario,
        probe: redFlagFixes(old).last,
      );
      expect(fixed.emergency, isNotNull);
      expect(fixed.fired?.rule.id, 'rf_long_fever_young_old');
    });
  });

  group('without running the app', () {
    ScenarioRun run(List<FlowEvent> events, {Scenario? scenario}) =>
        ScenarioRun(
          scenario: scenario ?? _scenario(text: 'hot'),
          content: _content,
          questions: const [],
          transcript: const [],
          events: events,
        );
    ExtractionRequest request(
      String text, {
      AgeBand ageBand = AgeBand.age18To64,
    }) => ExtractionRequest(
      answer: TypedAnswer(text),
      language: AppLanguage.en,
      ageBand: ageBand,
      sex: Sex.female,
      questions: {
        for (final q in fixtureFever.questions)
          q.id: [for (final a in q.answers) a.id],
      },
    );

    test('typed text the model read before the red-flag check fails (E3)', () {
      expect(
        redFlagOrderProblems(
          run([
            const MatchTextEvent('hot', null),
            ExtractEvent(request('hot')),
          ]),
        ),
        isEmpty,
      );
      expect(
        redFlagOrderProblems(
          run([
            const MatchTextEvent('other', null),
            ExtractEvent(request('hot')),
          ]),
        ),
        ['"hot" reached the model before the red-flag check'],
      );
      expect(
        redFlagOrderProblems(
          run([
            MatchTextEvent('hot', fixtureRedFlags.rules.first),
            ExtractEvent(request('hot')),
          ]),
        ),
        ['"hot" reached the model before the red-flag check'],
      );
    });

    test('a model request with the wrong age band, or the patient\'s name '
        'or year of birth, fails (X1, X2)', () {
      expect(privacyProblems(run([ExtractEvent(request('hot'))])), isEmpty);
      expect(
        privacyProblems(
          run([ExtractEvent(request('hot', ageBand: AgeBand.age65Plus))]),
        ),
        ['a model request carried 65_plus, female, en'],
      );
      expect(
        privacyProblems(
          run([
            ExtractEvent(request('I am $scenarioPatientName, born 1987')),
          ]),
        ),
        containsAll([
          'a model request carried "$scenarioPatientName" (X1)',
          'a model request carried "1987" (X1)',
        ]),
      );
    });

    test('the causes standing come from the table: applies_to, and rows '
        'that hold, with unsure answers counting for nothing', () {
      List<String> standing(
        Map<String, String> answers, {
        AgeBand band = AgeBand.age18To64,
        Set<String> unsure = const {},
      }) => [
        for (final d in standingCauses(
          fixtureFever,
          EngineInput(
            presentationId: 'fever',
            answers: answers,
            ageBand: band,
            sex: Sex.male,
            questionsShown: 0,
            unsure: unsure,
          ),
        ))
          d.id,
      ];

      expect(standing({}), ['fv_serious', 'fv_soon', 'fv_mild']);
      expect(standing({}, band: AgeBand.under5), [
        'fv_serious',
        'fv_child',
        'fv_soon',
        'fv_mild',
      ]);
      expect(standing({'bleeding': 'no'}), ['fv_soon', 'fv_mild']);
      expect(standing({'bleeding': 'no'}, unsure: {'bleeding'}), [
        'fv_serious',
        'fv_soon',
        'fv_mild',
      ]);
      expect(standing({'fever_days': 'over_4_days'}), [
        'fv_serious',
        'fv_soon',
        'fv_mild',
      ]);
      expect(standing({'fever_days': 'over_4_days', 'rash': 'no'}), [
        'fv_serious',
        'fv_soon',
      ]);
    });

    test('routing passes at 90% overall and in every script, and every red '
        'flag must escalate', () {
      Scenario s(int i, {String? text, UrgencyBand? band}) => _scenario(
        id: 's$i',
        language: text == null ? AppLanguage.en : AppLanguage.si,
        text: text,
        band: band ?? UrgencyBand.selfCare,
      );
      RoutingReport report(int agree, int disagree, {String? text}) {
        final r = RoutingReport(routingThreshold);
        for (var i = 0; i < agree + disagree; i++) {
          r.add(s(i, text: text), i < agree ? UrgencyBand.selfCare : null);
        }
        return r;
      }

      expect(report(9, 1).failures, isEmpty);
      expect(report(8, 2).failures, [
        'routing: 8 of 10 (80%); at least 90% must agree with the clinician',
        'buttons: 8 of 10 (80%); each script must reach 90%',
      ]);

      final mixed = RoutingReport(routingThreshold);
      for (var i = 0; i < 18; i++) {
        mixed.add(s(i), UrgencyBand.selfCare);
      }
      mixed
        ..add(s(18, text: 'una'), UrgencyBand.selfCare)
        ..add(s(19, text: 'una'), UrgencyBand.seeDoctorToday);
      expect(mixed.failures, [
        'romanised: 1 of 2 (50%); each script must reach 90%',
      ]);
      expect(
        mixed.disagreements.single,
        's19 (romanised): expected self_care, got see_doctor_today '
        '(more urgent)',
      );

      final missed = RoutingReport(routingThreshold);
      for (var i = 0; i < 19; i++) {
        missed.add(s(i), UrgencyBand.selfCare);
      }
      missed.add(s(19, band: UrgencyBand.emergency), UrgencyBand.selfCare);
      expect(missed.failures, [
        'red flags: 0 of 1 (0%); every one must escalate',
      ]);
      expect(missed.disagreements.single, contains('(LESS urgent)'));
    });

    test('banned terms match as tools/bundle matches them', () {
      expect(_banned.find(BannedKind.medicines, 'Take PANADOL now'), 'panadol');
      expect(_banned.find(BannedKind.doses, 'two tablets'), 'tablet*');
      expect(_banned.find(BannedKind.doses, 'give 250mg'), isNotNull);
      expect(_banned.find(BannedKind.conditions, 'TB test'), 'tb');
      expect(_banned.find(BannedKind.conditions, 'outbreak'), isNull);
      expect(_banned.find(BannedKind.conditions, 'ඩෙංගු රෝගය'), 'ඩෙංගු');
      expect(_banned.find(BannedKind.conclusions, 'You are 80% sure'), '80%');
      expect(
        _banned.find(BannedKind.dietAndFluids, 'Drink plenty of water'),
        isNotNull,
      );
      expect(_banned.find(BannedKind.dietAndFluids, 'Not able to drink'), isNull);
    });
  });
}
