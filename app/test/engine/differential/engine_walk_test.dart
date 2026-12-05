/// Walks every interview a table allows, answer by answer, and checks what
/// must hold on every path: it ends (termination), asks again after an
/// uncertain answer (C6), never drops a must-not-miss cause without a row
/// that rules it out, and gives the same questions and card each time (T4).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

import '../../fakes/fakes.dart';
import 'table_fixtures.dart';

/// Test content shaped like a real table: screening, an ask_if follow-up,
/// a row needing two answers, a points-only question, and causes limited by
/// age band and sex.
Presentation walkTable() => table(
  id: 'walk',
  cap: 4,
  showPossibleCauses: true,
  causes: [
    cause(
      'c_mnm',
      band: UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'Blood count',
      signs: ['Bleeding', 'Belly pain'],
    ),
    cause(
      'c_child',
      band: UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      service: 'paeds',
      ageBands: {AgeBand.under5},
      signs: ['Drowsy', 'Bleeding'],
    ),
    cause('c_viral', band: UrgencyBand.selfCare, signs: ['Fever past 3 days']),
    cause(
      'c_uti',
      band: UrgencyBand.seeDoctorSoon,
      test: 'Urine test',
      sexes: {Sex.female},
      signs: ['Back pain'],
    ),
    cause(
      'c_resp',
      band: UrgencyBand.seeDoctorSoon,
      service: 'chest',
      signs: ['Fast breathing'],
    ),
  ],
  questions: [
    question('s_breath', askFirst: true),
    question('q_days', answers: ['under_2', '2_to_4', 'over_4']),
    question('q_cough'),
    question('q_urine'),
    question('q_rash', askIf: {'q_days': 'over_4'}),
    question('q_ache'),
  ],
  evidence: [
    row({'s_breath': 'no'}, supports: ['c_viral']),
    row({'q_days': 'under_2'}, supports: ['c_viral'], rulesOut: ['c_mnm']),
    row(
      {'q_days': 'over_4', 'q_rash': 'yes'},
      supports: ['c_mnm'],
      rulesOut: ['c_viral'],
    ),
    row({'q_days': '2_to_4', 'q_cough': 'yes'}, rulesOut: ['c_child']),
    row({'q_cough': 'no'}, rulesOut: ['c_resp']),
    row({'q_cough': 'yes'}, supports: ['c_resp']),
    row({'q_urine': 'no'}, rulesOut: ['c_uti']),
    row({'q_cough': 'no', 'q_urine': 'no'}, rulesOut: ['c_viral']),
    row({'q_ache': 'yes'}, supports: ['c_mnm', 'c_viral']),
  ],
);

/// Where one interview ended, and what was said on the way.
typedef Ending = ({
  List<String> log,
  Map<String, String> answers,
  Set<String> unsure,
  int shown,
  EngineStep step,
});

/// Every interview [engine] allows on [p]: at each question the patient gives
/// each answer in turn, or is uncertain. An uncertain answer is left out and
/// the screen counted, as the flow does; uncertain again, the question is
/// unsure. Checks each question asked on the way.
List<Ending> walk(
  DifferentialEngine engine,
  Presentation p, {
  required AgeBand ageBand,
  required Sex sex,
}) {
  final screening = p.questions.where((q) => q.askFirst).length;
  // Each question is asked at most twice, and only screening questions go
  // past the cap.
  final maxScreens = p.questionCap + 2 * screening;
  final endings = <Ending>[];

  void visit(
    Map<String, String> answers,
    Set<String> unsure,
    int shown,
    String? reasking,
    List<String> log,
  ) {
    final s = engine.next(
      EngineInput(
        presentationId: p.id,
        answers: answers,
        ageBand: ageBand,
        sex: sex,
        questionsShown: shown,
        unsure: unsure,
      ),
    );
    final where = '${ageBand.json} ${sex.json} after $log';

    if (reasking != null) {
      // C6: after an uncertain answer, the same question again, unless the
      // re-ask used up the cap.
      final again = s is AskQuestion && s.questionId == reasking;
      final capped = s is EngineOutcome && s.capped;
      expect(again || capped, isTrue, reason: 'no re-ask: $where');
    }

    if (s is! AskQuestion) {
      endings.add((
        log: log,
        answers: answers,
        unsure: unsure,
        shown: shown,
        step: s,
      ));
      return;
    }

    final id = s.questionId;
    final q = p.question(id);
    expect(q, isNotNull, reason: 'unknown question $id: $where');
    expect(shown, lessThan(maxScreens), reason: 'no end in sight: $where');
    expect(answers.containsKey(id), isFalse, reason: 'asked again: $where');
    expect(unsure.contains(id), isFalse, reason: 'unsure asked: $where');
    if (!q!.askFirst) {
      expect(shown, lessThan(p.questionCap), reason: 'past the cap: $where');
    }

    for (final a in q.answers) {
      visit(
        {...answers, id: a.id},
        unsure,
        shown + 1,
        null,
        [...log, '$id=${a.id}'],
      );
    }
    if (reasking == id) {
      visit(answers, {...unsure, id}, shown + 1, null, [...log, '$id unsure']);
    } else {
      visit(answers, unsure, shown + 1, id, [...log, '$id uncertain']);
    }
  }

  visit(const {}, const {}, 0, null, const []);
  return endings;
}

/// Checks an ending against the table directly, without the engine: the
/// causes left are those that apply and that no holding row rules out.
void checkEnding(Presentation p, AgeBand ageBand, Sex sex, Ending e) {
  final where = '${ageBand.json} ${sex.json} after ${e.log}';
  bool holds(Map<String, String> pairs) => pairs.entries.every(
    (w) => !e.unsure.contains(w.key) && e.answers[w.key] == w.value,
  );
  final ruledOut = {
    for (final r in p.evidence)
      if (holds(r.when)) ...r.rulesOut,
  };
  final applies = [
    for (final d in p.differentials)
      if (d.appliesTo(ageBand, sex)) d,
  ];
  final left = [
    for (final d in applies)
      if (!ruledOut.contains(d.id)) d,
  ];

  // No screening question is left behind at any ending.
  for (final q in p.questions.where((q) => q.askFirst)) {
    final skipped =
        !e.answers.containsKey(q.id) &&
        !e.unsure.contains(q.id) &&
        holds(q.askIf);
    expect(skipped, isFalse, reason: 'screening ${q.id} skipped: $where');
  }

  switch (e.step) {
    case NotCovered():
      expect(left, isEmpty, reason: 'not covered with causes left: $where');
    case EngineOutcome(
      :final band,
      :final warningSigns,
      :final possibleCauseIds,
      :final capped,
    ):
      expect(left, isNotEmpty, reason: where);
      final mostUrgent = left
          .map((d) => d.band)
          .reduce((a, b) => a.moreUrgent(b));
      expect(band, mostUrgent, reason: 'band: $where');
      // Every cause left, must-not-miss ones above all, is still on the
      // card: its warning signs are there and the band is at least as urgent.
      for (final d in left) {
        expect(
          warningSigns,
          containsAll(d.warningSigns),
          reason: '${d.id} dropped without a rule-out: $where',
        );
        expect(band.index, lessThanOrEqualTo(d.band.index), reason: where);
      }
      final leftIds = {for (final d in left) d.id};
      if (left.length < 2) {
        expect(possibleCauseIds, isEmpty, reason: where);
      } else {
        expect(possibleCauseIds, hasLength(left.length.clamp(2, 3)));
        expect(leftIds, containsAll(possibleCauseIds), reason: where);
        final mustNotMiss = [
          for (final d in left)
            if (d.mustNotMiss) d.id,
        ];
        if (mustNotMiss.length <= 3) {
          expect(
            possibleCauseIds.take(mustNotMiss.length).toSet(),
            mustNotMiss.toSet(),
            reason: 'must-not-miss causes lead the line: $where',
          );
        }
      }
      if (capped) expect(e.shown, greaterThanOrEqualTo(p.questionCap));
    case AskQuestion():
      fail('an interview ended on a question: $where');
  }
}

void main() {
  final tables = <String, (ContentBundle Function(), String)>{
    'walk table': (() => bundle([walkTable()]), 'walk'),
    'sample bundle': (sampleContent, 'sample_fever'),
  };

  for (final MapEntry(key: name, value: (content, id)) in tables.entries) {
    group(name, () {
      final p = content().presentation(id)!;

      test('every interview ends, asks again after an uncertain answer, and '
          'never drops a cause without a row that rules it out', () {
        final engine = TableDifferentialEngine(content());
        for (final ageBand in AgeBand.values) {
          for (final sex in Sex.values) {
            final endings = walk(engine, p, ageBand: ageBand, sex: sex);
            expect(endings, isNotEmpty);
            for (final e in endings) {
              checkEnding(p, ageBand, sex, e);
            }
          }
        }
      });

      test('the same answers give the same questions and the same card '
          '(T4)', () {
        List<String> transcript() {
          // A fresh bundle, engine and card builder each time: nothing
          // carries over between runs.
          final bundle = content();
          final engine = TableDifferentialEngine(bundle);
          final cards = ContentCardBuilder(bundle);
          final presentation = bundle.presentation(id)!;
          return [
            for (final ageBand in AgeBand.values)
              for (final sex in Sex.values)
                for (final e in walk(
                  engine,
                  presentation,
                  ageBand: ageBand,
                  sex: sex,
                )) ...[
                  '${ageBand.json} ${sex.json} ${e.log}',
                  describeStep(e.step),
                  ...switch (e.step) {
                    final EngineOutcome o => describeCard(
                      cards.outcome(
                        presentation: presentation,
                        result: o,
                        answers: e.answers,
                      ),
                    ),
                    _ => describeCard(
                      cards.notCovered(
                        presentation: presentation,
                        answers: e.answers,
                      ),
                    ),
                  },
                ],
          ];
        }

        final first = transcript();
        expect(first, isNotEmpty);
        expect(transcript(), first);
      });

      test('the order answers arrive in makes no difference (T4)', () {
        final engine = TableDifferentialEngine(content());
        for (final e in walk(
          engine,
          p,
          ageBand: AgeBand.under5,
          sex: Sex.female,
        )) {
          final reversed = Map.fromEntries(e.answers.entries.toList().reversed);
          final again = engine.next(
            EngineInput(
              presentationId: p.id,
              answers: reversed,
              ageBand: AgeBand.under5,
              sex: Sex.female,
              questionsShown: e.shown,
              unsure: e.unsure,
            ),
          );
          expect(describeStep(again), describeStep(e.step), reason: '${e.log}');
        }
      });
    });
  }

  test('the walk reaches every kind of ending, so the checks above bite', () {
    final p = walkTable();
    final engine = TableDifferentialEngine(bundle([p]));
    final kinds = <String>{};
    final asked = <String>{};
    for (final ageBand in AgeBand.values) {
      for (final sex in Sex.values) {
        for (final e in walk(engine, p, ageBand: ageBand, sex: sex)) {
          asked.addAll(e.log.map((l) => l.split(RegExp('[= ]')).first));
          kinds.add(switch (e.step) {
            NotCovered() => 'not covered',
            EngineOutcome(capped: true) => 'capped',
            EngineOutcome(:final possibleCauseIds)
                when possibleCauseIds.length == 3 =>
              'three causes',
            EngineOutcome(:final possibleCauseIds)
                when possibleCauseIds.isEmpty =>
              'one cause',
            _ => 'other',
          });
        }
      }
    }
    expect(
      kinds,
      containsAll(['not covered', 'capped', 'three causes', 'one cause']),
    );
    expect(asked, containsAll(['s_breath', 'q_days', 'q_rash', 'q_urine']));
    // A question that can only add points is never asked.
    expect(asked, isNot(contains('q_ache')));
  });
}
