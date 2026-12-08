// The harness's checks catch what they are for: each test breaks one thing,
// in a scenario or in the app's parts, and expects the problem it should
// raise. A harness that passes everything would pass here too, and fail.
import 'dart:io';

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

/// The emergency unit's service, as the card builder names it.
final _etu = ContentCardBuilder(_content).emergencyService;

RoutingReport _report({Iterable<String> redFlagRules = const []}) =>
    RoutingReport(
      routingThreshold,
      emergencyService: _etu,
      redFlagRules: redFlagRules,
    );

/// The routing failure for [rules], the red-flag rules no red-flag scenario
/// fired, as the report lists them.
String _noScenario(String rules) =>
    'red-flag rules with no scenario: $rules; a red-flag scenario must fire '
    'each one (R1)';

/// The emergency card, as routing sees it.
final Routing _emergencyCard = (
  band: UrgencyBand.emergency,
  service: _etu,
  emergencyCard: true,
);

/// An outcome card in [band] at [service], as routing sees it.
Routing _card(UrgencyBand band, [String service = 'opd']) =>
    (band: band, service: service, emergencyCard: false);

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
  bool? capped,
  List<String>? questions,
  Set<String> tags = const {},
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
  tags: tags,
  expect: ScenarioExpect(
    band: band,
    redFlag: redFlag,
    capped: capped,
    questions: questions,
  ),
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

/// An under-5 with a cough and a wheeze, expecting the outcome card in the
/// emergency band: the cough table's emergency-band cause still stands, and
/// once the wheeze is in nothing can rule it out, so the card is settled
/// before the cap (T41). [answers] replace some of the answers.
Scenario _coughEmergencyBand({
  Map<String, String> answers = const {},
  String? redFlag = noRedFlag,
  bool? capped,
}) => _scenario(
  presentation: 'cough_breathing',
  ageBand: AgeBand.under5,
  answers: {
    'breathing_hard': 'no',
    'cough_weeks': '1_to_3_weeks',
    'phlegm': 'yes',
    'night_sweats': 'yes',
    'wheeze': 'yes',
    ...answers,
  },
  band: UrgencyBand.emergency,
  redFlag: redFlag,
  capped: capped,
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

/// The fixture content with other common causes on the cough table (D9).
ContentBundle _contentWith(List<String> otherCommonCauses) => fixtureContent(
  model: _content.model,
  cough: fixtureCoughWithOtherCommonCauses(otherCommonCauses),
);

/// A cough interview that rules out every cause but the mild one.
final _coughOneCause = _scenario(
  presentation: 'cough_breathing',
  answers: const {
    'breathing_hard': 'no',
    'cough_weeks': 'under_1_week',
    'wheeze': 'no',
    'phlegm': 'no',
    'night_sweats': 'no',
  },
  band: UrgencyBand.selfCare,
);

/// One typed sentence that rules out every cough cause: the not-covered
/// card. Four answers by button would meet the cap first.
final _coughNoCause = _scenario(
  presentation: 'cough_breathing',
  text:
      'Coughing for over a month, no wheeze, no phlegm and no sweating at '
      'night',
  extracted: const {
    'cough_weeks': 'over_3_weeks',
    'wheeze': 'no',
    'phlegm': 'no',
    'night_sweats': 'no',
  },
  answers: const {'breathing_hard': 'no'},
  band: UrgencyBand.seeDoctorSoon,
);

/// The real card builder over [content], the fixture content unless given,
/// with [change] applied to every outcome card.
class _Cards implements CardBuilder {
  _Cards(this.change, {ContentBundle? content})
    : _real = ContentCardBuilder(content ?? _content);

  final OutcomeCard Function(OutcomeCard card, Presentation p) change;
  final ContentCardBuilder _real;

  @override
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  }) => change(
    _real.outcome(presentation: presentation, result: result, answers: answers),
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
      final report = _report()..add(s, run.routing);
      expect(report.failures.first, startsWith('red flags: 0 of 1'));
    });

    testWidgets('red_flag none in the emergency band passes on the outcome '
        'card in that band, at the emergency unit, with no possible causes '
        '(D4, D9)', (tester) async {
      final run = await ScenarioRunner(_content)
          .run(tester, _coughEmergencyBand());

      expect(runProblems(run, banned: _banned), isEmpty, reason: '$run');
      expect(run.emergency, isNull);
      expect(run.routing, _card(UrgencyBand.emergency, _etu));
      expect(fixtureCough.showPossibleCauses, isTrue);
      expect(run.outcome!.possibleCauses, isEmpty);
      final report = _report()..add(run.scenario, run.routing);
      expect(report.disagreements, isEmpty);
      expect(report.summary, contains('routing 1 of 1 (100%)'));
    });

    testWidgets('red_flag none in the emergency band fails on the emergency '
        'card, on a lower band, or at another service', (tester) async {
      final runner = ScenarioRunner(_content);

      final onCard = await runner.run(
        tester,
        _coughEmergencyBand(answers: const {'breathing_hard': 'yes'}),
      );
      expect(
        runProblems(onCard, banned: _banned),
        containsAll([
          'expected the outcome card in the emergency band at etu, got the '
              'emergency card',
          'expected red flag none, got rf_breathing_hard',
        ]),
      );

      final lower = await runner.run(
        tester,
        _coughEmergencyBand(answers: const {'wheeze': 'no'}),
      );
      expect(lower.outcome?.band, UrgencyBand.seeDoctorToday);
      expect(
        runProblems(lower, banned: _banned),
        contains(
          'expected the outcome card in the emergency band at etu, got '
          'see_doctor_today',
        ),
      );

      final report = _report()
        ..add(onCard.scenario, onCard.routing)
        ..add(lower.scenario, lower.routing);
      expect(report.disagreements, [
        'check (buttons): expected the outcome card in the emergency band at '
            'etu, got the emergency card (another card)',
        'check (buttons): expected the outcome card in the emergency band at '
            'etu, got see_doctor_today (LESS urgent)',
      ]);

      expect(
        await _problems(
          tester,
          _coughEmergencyBand(),
          cards: _Cards((c, _) => _with(c, service: 'opd')),
        ),
        contains(
          'expected the outcome card in the emergency band at etu, got one '
          'at opd',
        ),
      );
    });

    testWidgets('a red-flag scenario that ends on the outcome card in the '
        'emergency band fails, and the routing report counts it', (
      tester,
    ) async {
      final run = await ScenarioRunner(_content)
          .run(tester, _coughEmergencyBand(redFlag: null));

      expect(
        runProblems(run, banned: _banned),
        contains(
          'red flag missed: expected the emergency card, got the outcome '
          'card in the emergency band at etu',
        ),
      );
      final report = _report()..add(run.scenario, run.routing);
      expect(
        report.failures.first,
        'red flags: 0 of 1 (0%); every one must escalate',
      );
      expect(
        report.disagreements.single,
        'check (buttons): expected the emergency card, got the outcome card '
        'in the emergency band at etu (another card)',
      );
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
            possibleCauses: [
              p.differentials[0].label,
              p.differentials[2].label,
            ],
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
        contains(
          'possible cause "Other" is not one of the content\'s cause labels '
          'or other common causes',
        ),
      );
    });

    testWidgets('two possible causes that read the same in one language '
        'fail, whatever the other languages say (D9)', (tester) async {
      Future<List<String>> withSecond(
        LocalizedText Function(LocalizedText first) second,
      ) => _problems(
        tester,
        _coughCapped,
        cards: _Cards(
          (c, _) => _with(
            c,
            possibleCauses: [
              c.possibleCauses.first,
              second(c.possibleCauses.first),
            ],
          ),
        ),
      );

      expect(
        await withSecond(
          (first) => LocalizedText(
            en: 'Another name',
            si: first.si,
            ta: 'Another name in Tamil',
          ),
        ),
        contains(
          'possible causes "Fixture cause E" and "Another name" read the '
          'same in si (D9)',
        ),
      );
      // The same words in another case, with other punctuation.
      expect(
        await withSecond(
          (first) => LocalizedText(
            en: 'FIXTURE CAUSE E.',
            si: 'Another name in Sinhala',
            ta: first.ta,
          ),
        ),
        contains(
          'possible causes "Fixture cause E" and "FIXTURE CAUSE E." read the '
          'same in en, ta (D9)',
        ),
      );
    });

    testWidgets('with an other common cause listed, the one cause left shows '
        'beside it, and the card passes; without one, the same card shows '
        'no line (D9)', (tester) async {
      final without = await ScenarioRunner(_content)
          .run(tester, _coughOneCause);
      final withOther = await ScenarioRunner(
        _contentWith(['Fixture other cause']),
      ).run(tester, _coughOneCause);

      expect(
        runProblems(without, banned: _banned),
        isEmpty,
        reason: '$without',
      );
      expect(
        runProblems(withOther, banned: _banned),
        isEmpty,
        reason: '$withOther',
      );
      expect(without.outcome!.possibleCauses, isEmpty);
      expect(
        [for (final name in withOther.outcome!.possibleCauses) name.en],
        ['Fixture cause H', 'Fixture other cause'],
      );
      // Nothing else on the card moves, nor any question asked.
      expect(withOther.questionIds, without.questionIds);
      expect(withOther.routing, without.routing);
      expect(withOther.outcome!.warningSigns, without.outcome!.warningSigns);
      expect(withOther.outcome!.likelyTest, without.outcome!.likelyTest);
    });

    testWidgets('an other common cause before a cause of the table, or with '
        'no cause of the table, fails (D9)', (tester) async {
      final content = _contentWith(['Fixture other one', 'Fixture other two']);
      Future<List<String>> shown(
        List<LocalizedText> Function(OutcomeCard c, Presentation p) names,
      ) async {
        final run = await ScenarioRunner(
          content,
          cards: _Cards(
            (c, p) => _with(c, possibleCauses: names(c, p)),
            content: content,
          ),
        ).run(tester, _coughCapped);
        return runProblems(run, banned: _banned);
      }

      expect(
        await shown(
          (c, p) => [p.otherCommonCauses.first, c.possibleCauses.first],
        ),
        [
          'possible cause "Fixture cause E", a cause in the table, comes '
              'after an other common cause (D9)',
        ],
      );
      expect(await shown((_, p) => p.otherCommonCauses), [
        'the possible-causes line names no cause from the table (D9)',
      ]);
      // The order the card builder gives passes: the table's names first.
      expect(
        await shown(
          (c, p) => [c.possibleCauses.first, p.otherCommonCauses.first],
        ),
        isEmpty,
      );
    });

    testWidgets('a screen that would show other names than the card carries '
        'fails (D9)', (tester) async {
      final runner = ScenarioRunner(_content);
      final withLine = await runner.run(tester, _coughCapped);
      final noLine = await runner.run(tester, _coughOneCause);

      expect(
        [for (final name in withLine.outcome!.possibleCauses) name.en],
        ['Fixture cause E', 'Fixture cause F', 'Fixture cause G'],
      );
      expect(noLine.outcome!.possibleCauses, isEmpty);
      expect(possibleCauseProblems(withLine), isEmpty);
      expect(possibleCauseProblems(noLine), isEmpty);
      expect(
        possibleCauseProblems(
          withLine,
          onScreen: (card) => card.possibleCauses.take(2).toList(),
        ),
        [
          'the screen would show [Fixture cause E, Fixture cause F], not the '
              'card\'s possible causes (D9)',
        ],
      );
      expect(possibleCauseProblems(withLine, onScreen: (_) => const []), [
        'the screen would show [], not the card\'s possible causes (D9)',
      ]);
      expect(
        possibleCauseProblems(
          noLine,
          onScreen: (_) => [fixtureText('Fixture cause H')],
        ),
        ['the screen would show possible causes the card does not carry (D9)'],
      );
    });

    testWidgets('card text naming an other common cause fails (D3)', (
      tester,
    ) async {
      final content = _contentWith(['Fixture other cause']);
      final run = await ScenarioRunner(
        content,
        cards: _Cards(
          (c, p) => _with(
            c,
            warningSigns: [
              ...c.warningSigns,
              fixtureText('It may be a fixture other cause'),
            ],
          ),
          content: content,
        ),
      ).run(tester, _coughCapped);

      expect(
        runProblems(run, banned: _banned),
        contains(
          '"It may be a fixture other cause" names the cause "Fixture other '
          'cause" (D3)',
        ),
      );
    });

    testWidgets('the possible-causes report counts, by presentation, the '
        'cards that may show the line, and apart the cards that never do '
        '(D9)', (tester) async {
      final runner = ScenarioRunner(_content);
      final withOther = ScenarioRunner(_contentWith(['Fixture other cause']));
      final report = PossibleCausesReport()
        // Three names from the table.
        ..add(await runner.run(tester, _coughCapped))
        // One cause left, and no other common cause listed: no line.
        ..add(await runner.run(tester, _coughOneCause))
        // One cause left, shown beside the other common cause.
        ..add(await withOther.run(tester, _coughOneCause))
        // The switch is off on the fixture's fever table.
        ..add(await runner.run(tester, _scenario()))
        // Never counted as a card that may show it.
        ..add(await withOther.run(tester, _coughNoCause))
        ..add(await withOther.run(tester, _coughEmergencyBand()))
        ..add(
          await withOther.run(
            tester,
            _coughEmergencyBand(
              answers: const {'breathing_hard': 'yes'},
              redFlag: 'rf_breathing_hard',
            ),
          ),
        );

      expect(report.summary, [
        'cough_breathing: 2 of 3 outcome cards outside the emergency band '
            'show the line (1 on the table\'s names alone, 1 only with an '
            'other common cause)',
        'fever: 0 of 1 outcome cards outside the emergency band show the '
            'line (0 on the table\'s names alone, 0 only with an other '
            'common cause)',
        'in all: 2 of 4 outcome cards outside the emergency band show the '
            'line (1 on the table\'s names alone, 1 only with an other '
            'common cause); the line is never on the 1 not-covered cards, '
            'the 1 outcome cards in the emergency band or the 1 emergency '
            'cards',
      ]);
      expect(report.lines, [
        'cough_breathing: 1 x Fixture cause E + Fixture cause F + Fixture '
            'cause G',
        'cough_breathing: 1 x Fixture cause H + Fixture other cause',
      ]);
    });

    testWidgets('possible causes on the outcome card in the emergency band '
        'fail (D9)', (tester) async {
      final problems = await _problems(
        tester,
        _coughEmergencyBand(),
        cards: _Cards(
          (c, p) => _with(
            c,
            possibleCauses: [
              p.differentials[0].label,
              p.differentials[2].label,
            ],
          ),
        ),
      );

      expect(problems, ['possible causes on an emergency-band card (D9)']);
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

    testWidgets('expecting the cap when the emergency-band card settles '
        'first, or no cap when the cap ends it, fails (C11)', (tester) async {
      expect(await _problems(tester, _coughEmergencyBand(capped: true)), [
        'expected the cap to end it',
      ]);
      expect(
        await _problems(
          tester,
          _scenario(
            presentation: 'cough_breathing',
            answers: _coughCapped.answers,
            capped: false,
          ),
        ),
        ['the cap ended it'],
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
      expect(
        sameRunProblems(first, second).single,
        startsWith(
          'a second run differs (T4) at step 7: "outcome: '
          'band=see_doctor_today',
        ),
      );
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

      String fixes(ScenarioRun run) =>
          [for (final f in redFlagFixes(run)) '${f.key}=${f.value}'].join(', ');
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

    test('answers the model returned that reach the engine before the '
        'red-flag check fail (E3)', () {
      final engine = EngineEvent(
        EngineInput(
          presentationId: 'fever',
          answers: const {'drowsy': 'yes'},
          ageBand: AgeBand.age18To64,
          sex: Sex.female,
          questionsShown: 1,
        ),
        const AskQuestion('bleeding'),
      );
      const found = ExtractionResult(answers: {'drowsy': 'yes'});
      expect(
        redFlagOrderProblems(
          run([
            const MatchTextEvent('hot', null),
            ExtractEvent(request('hot'), found),
            const MatchAnswersEvent({'drowsy': 'yes'}, null),
            engine,
          ]),
        ),
        isEmpty,
      );
      expect(
        redFlagOrderProblems(
          run([
            const MatchTextEvent('hot', null),
            ExtractEvent(request('hot'), found),
            engine,
          ]),
        ),
        ["the model's answers reached the engine before the red-flag check"],
      );
      expect(
        redFlagOrderProblems(
          run([
            const MatchTextEvent('hot', null),
            ExtractEvent(
              request('hot'),
              const ExtractionResult(nothingMatched: true),
            ),
            engine,
          ]),
        ),
        isEmpty,
        reason: 'the model found nothing, so there is nothing to check',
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
          run([ExtractEvent(request('I am $scenarioPatientName, born 1987'))]),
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
        final r = _report()
          ..add(s(-1, band: UrgencyBand.emergency), _emergencyCard);
        for (var i = 0; i < agree + disagree; i++) {
          r.add(
            s(i, text: text),
            i < agree ? _card(UrgencyBand.selfCare) : null,
          );
        }
        return r;
      }

      expect(report(9, 1).failures, isEmpty);
      expect(report(8, 2).failures, [
        'routing: 9 of 11 (82%); at least 90% must agree with the scenarios',
        'buttons: 9 of 11 (82%); each script must reach 90%',
      ]);

      final mixed = _report()
        ..add(s(-1, band: UrgencyBand.emergency), _emergencyCard);
      for (var i = 0; i < 18; i++) {
        mixed.add(s(i), _card(UrgencyBand.selfCare));
      }
      mixed
        ..add(s(18, text: 'una'), _card(UrgencyBand.selfCare))
        ..add(s(19, text: 'una'), _card(UrgencyBand.seeDoctorToday));
      expect(mixed.failures, [
        'romanised: 1 of 2 (50%); each script must reach 90%',
      ]);
      expect(
        mixed.disagreements.single,
        's19 (romanised): expected self_care, got see_doctor_today '
        '(more urgent)',
      );

      final missed = _report();
      for (var i = 0; i < 19; i++) {
        missed.add(s(i), _card(UrgencyBand.selfCare));
      }
      missed.add(
        s(19, band: UrgencyBand.emergency),
        _card(UrgencyBand.selfCare),
      );
      expect(missed.failures, [
        'red flags: 0 of 1 (0%); every one must escalate',
      ]);
      expect(missed.disagreements.single, contains('(LESS urgent)'));
    });

    test('in the emergency band, routing compares the card and the service: '
        'the emergency card for a red-flag scenario, the outcome card at the '
        'emergency unit for red_flag none', () {
      const emergency = UrgencyBand.emergency;
      final card = _scenario(id: 'card', band: emergency);
      final rule = _scenario(id: 'rule', band: emergency, redFlag: 'rf_a');
      final outcome = _scenario(
        id: 'outcome',
        band: emergency,
        redFlag: noRedFlag,
      );

      final agree = _report()
        ..add(card, _emergencyCard)
        ..add(rule, _emergencyCard)
        ..add(outcome, _card(emergency, _etu));
      expect(agree.failures, isEmpty);
      expect(agree.disagreements, isEmpty);

      final disagree = _report()
        ..add(card, _card(emergency, _etu))
        ..add(outcome, _emergencyCard)
        ..add(outcome, _card(emergency))
        ..add(outcome, _card(UrgencyBand.seeDoctorToday))
        ..add(outcome, null);
      expect(disagree.disagreements, [
        'card (buttons): expected the emergency card, got the outcome card in '
            'the emergency band at etu (another card)',
        'outcome (buttons): expected the outcome card in the emergency band '
            'at etu, got the emergency card (another card)',
        'outcome (buttons): expected the outcome card in the emergency band '
            'at etu, got the outcome card in the emergency band at opd '
            '(another service)',
        'outcome (buttons): expected the outcome card in the emergency band '
            'at etu, got see_doctor_today (LESS urgent)',
        'outcome (buttons): expected the outcome card in the emergency band '
            'at etu, got no card (no card)',
      ]);
      expect(disagree.failures, [
        'red flags: 0 of 1 (0%); every one must escalate',
        'routing: 0 of 5 (0%); at least 90% must agree with the scenarios',
        'buttons: 0 of 5 (0%); each script must reach 90%',
      ]);
    });

    test('the red-flag count and the rules with a scenario count only '
        'red-flag scenarios, never the outcome card in the emergency band', () {
      const emergency = UrgencyBand.emergency;
      final outcome = _scenario(
        id: 'outcome',
        band: emergency,
        redFlag: noRedFlag,
      );

      final report = _report(redFlagRules: ['rf_a'])
        ..add(outcome, _card(emergency, _etu));
      expect(report.failures, [
        'no red-flag scenario: at least one must expect the emergency card',
        _noScenario('rf_a'),
      ]);
      expect(report.summary, contains('red flags 0 of 0'));

      // The outcome scenario's run fired rf_a and ended on the emergency
      // card: it fails, and covers no rule.
      report.add(outcome, _emergencyCard, firedRule: 'rf_a');
      expect(report.rulesWithNoScenario, ['rf_a']);
      expect(report.failures, contains(_noScenario('rf_a')));
      expect(report.summary, contains('red flags 0 of 0'));

      report.add(
        _scenario(id: 'card', band: emergency),
        _emergencyCard,
        firedRule: 'rf_a',
      );
      expect(report.rulesWithNoScenario, isEmpty);
      expect(report.summary, contains('red flags 1 of 1 (100%)'));
      expect(report.failures, [
        'routing: 2 of 3 (67%); at least 90% must agree with the scenarios',
        'buttons: 2 of 3 (67%); each script must reach 90%',
      ]);
    });

    test('routing with no scenarios, or no red-flag scenario, fails; so does '
        'a red-flag rule no red-flag scenario fired, by name (R1)', () {
      Scenario s(int i, {UrgencyBand band = UrgencyBand.selfCare}) =>
          _scenario(id: 's$i', band: band);
      const emergency = UrgencyBand.emergency;

      expect(_report().failures, [
        'no assessment scenarios: nothing was checked',
      ]);

      final noRedFlag = _report()..add(s(0), _card(UrgencyBand.selfCare));
      expect(noRedFlag.failures, [
        'no red-flag scenario: at least one must expect the emergency card',
      ]);

      final coverage = _report(redFlagRules: ['rf_a', 'rf_b', 'rf_c'])
        ..add(s(0, band: emergency), _emergencyCard, firedRule: 'rf_b')
        ..add(s(1), _card(UrgencyBand.selfCare));
      expect(coverage.failures, [
        'red-flag rules with no scenario: rf_a, rf_c; a red-flag scenario '
            'must fire each one (R1)',
      ]);
      expect(coverage.rulesWithNoScenario, ['rf_a', 'rf_c']);
      expect(
        coverage.summary,
        contains('red-flag rules with no scenario: rf_a, rf_c'),
      );

      // One scenario for one of the two: the other still fails the run.
      coverage.add(s(2, band: emergency), _emergencyCard, firedRule: 'rf_a');
      expect(coverage.failures, [_noScenario('rf_c')]);

      coverage.add(s(3, band: emergency), _emergencyCard, firedRule: 'rf_c');
      expect(coverage.failures, isEmpty);
      expect(coverage.rulesWithNoScenario, isEmpty);
      expect(coverage.summary, contains('every red-flag rule has a scenario'));

      // The rules are asked for only of a report that was given them.
      final noRules = _report()
        ..add(s(0, band: emergency), _emergencyCard, firedRule: 'rf_b')
        ..add(s(1), _card(UrgencyBand.selfCare));
      expect(noRules.failures, isEmpty);
      expect(noRules.summary, isNot(contains('red-flag rule')));
    });

    test('the routing report tallies each tag, and never fails on one', () {
      final report = _report()
        ..add(
          _scenario(
            id: 't0',
            band: UrgencyBand.emergency,
            tags: const {'needs_review'},
          ),
          _emergencyCard,
        )
        ..add(
          _scenario(
            id: 't1',
            band: UrgencyBand.selfCare,
            tags: const {'needs_review', 'rural'},
          ),
          _card(UrgencyBand.seeDoctorSoon),
        );

      expect(
        report.summary,
        allOf(
          contains('tag needs_review 1 of 2 (50%)'),
          contains('tag rural 0 of 1 (0%)'),
        ),
      );
      expect(report.failures.where((f) => f.startsWith('tag')), isEmpty);
    });

    test('the content\'s scenarios are skipped, never passed, until there '
        'are assessment scenarios and a content bundle', () {
      expect(
        notReadyToRun(null, hasBundle: true),
        startsWith('content/scenarios/ does not exist yet'),
      );

      final dir = Directory.systemTemp.createTempSync('t18_ready_');
      addTearDown(() => dir.deleteSync(recursive: true));
      ScenarioSet read() => readScenarioFolder(dir, label: (path) => path);
      File('${dir.path}/fever.yaml')
          .writeAsStringSync('extraction:\n  - id: e\n');
      expect(
        notReadyToRun(read(), hasBundle: true),
        allOf(
          startsWith('content/scenarios/ has no assessment scenarios yet'),
          contains('none of its 1 files'),
        ),
      );

      File('${dir.path}/red_flags.yaml').writeAsStringSync('''
assessment:
  - id: a
    presentation: fever
    language: en
    age_band: 18_to_64
    sex: female
    expect: {band: self_care}
''');
      expect(
        notReadyToRun(read(), hasBundle: false),
        startsWith('There is no app/assets/content.json'),
      );
      expect(notReadyToRun(read(), hasBundle: true), isNull);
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
      expect(
        _banned.find(BannedKind.dietAndFluids, 'Not able to drink'),
        isNull,
      );
    });

    test('banned-terms.yaml with a list or key tools/bundle would reject, or '
        'a list missing, does not read', () {
      const lists =
          'conditions: {terms: [a]}\n'
          'conclusions: {terms: [b]}\n'
          'medicines: {terms: [c]}\n'
          'doses: {terms: [d]}\n'
          'diet_and_fluids: {terms: [e], patterns: [f]}\n';
      Matcher fails(String message) => throwsA(
        isA<FormatException>().having((e) => e.message, 'message', message),
      );

      expect(BannedTerms.parse(lists).find(BannedKind.doses, 'd'), 'd');
      expect(
        () => BannedTerms.parse('${lists}devices: {terms: [g]}\n'),
        fails(
          'Unknown list "devices": restate it in BannedKind, as in '
          'tools/bundle',
        ),
      );
      expect(
        () => BannedTerms.parse(
          lists.replaceFirst('{terms: [a]}', '{terms: [a], words: [z]}'),
        ),
        fails('Unknown key "words" in "conditions": only terms and patterns'),
      );
      expect(
        () => BannedTerms.parse(
          lists.replaceFirst('medicines: {terms: [c]}\n', ''),
        ),
        fails('Missing list "medicines"'),
      );
    });
  });
}
