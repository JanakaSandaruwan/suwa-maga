// The urgency `GeneratedTableEvaluator` gives (#197, point 1): when the
// outcome is the emergency band, what a supported cause does to the band
// below that, and the floor. Each group names the entry of the class doc it
// checks. Made-up tables, not clinical content.

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'evaluator_tables.dart';

void main() {
  group('The emergency outcome (rule 4 of #169, as changed by #180)', () {
    // The table asks two questions about its emergency cause.
    final twoQuestions = table(
      causes: [cause('clot', emergency), cause('strain', care)],
      questions: [
        question('breathless'),
        question('swollen'),
        question('fall'),
      ],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('swollen', 'yes', supports: ['clot']),
        row('fall', 'yes', supports: ['strain']),
      ],
    );

    test('two supporting rows that hold for one emergency-band cause give '
        'it, at every floor', () {
      for (final floor in UrgencyBand.values) {
        final o = outcome(
          twoQuestions,
          floor: floor,
          answers: {'breathless': 'yes', 'swollen': 'yes', 'fall': 'no'},
        );
        expect(o.band, emergency, reason: 'floor ${floor.json}');
      }
    });

    test('one answer is not enough: one of the two rows does not give it', () {
      for (final one in ['breathless', 'swollen']) {
        final o = outcome(
          twoQuestions,
          answers: {
            for (final q in ['breathless', 'swollen', 'fall'])
              q: q == one ? 'yes' : 'no',
          },
        );
        expect(o.band, today, reason: 'yes to $one only');
      }
    });

    test('then stop at once: no question of the table is asked after it', () {
      // With one row the second question about the cause is still asked.
      expect(
        asked(step(twoQuestions, answers: {'breathless': 'yes'})),
        'swollen',
      );
      // With two, the question about the fall is not.
      final after = step(
        twoQuestions,
        answers: {'breathless': 'yes', 'swollen': 'yes'},
      );
      expect(outcomeOf(after).band, emergency);
    });

    test('one row is enough when it is the only row in the table that '
        'supports the cause', () {
      final oneQuestion = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless'), question('fall')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
          row('fall', 'yes', supports: ['strain']),
        ],
      );
      expect(
        outcome(oneQuestion, answers: {'breathless': 'yes', 'fall': 'no'}).band,
        emergency,
      );
      expect(
        outcome(oneQuestion, answers: {'breathless': 'no', 'fall': 'yes'}).band,
        care,
      );
    });

    test('one row is enough when all the rows that support the cause are '
        'answers to one question', () {
      final oneQuestion = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [
          question('skin', answers: ['blue', 'white', 'as_usual']),
          question('fall'),
        ],
        evidence: [
          row('skin', 'blue', supports: ['clot']),
          row('skin', 'white', supports: ['clot']),
          row('fall', 'yes', supports: ['strain']),
        ],
      );
      for (final skin in ['blue', 'white']) {
        expect(
          outcome(oneQuestion, answers: {'skin': skin, 'fall': 'no'}).band,
          emergency,
          reason: skin,
        );
      }
      expect(
        outcome(oneQuestion, answers: {'skin': 'as_usual', 'fall': 'no'}).band,
        care,
      );
    });

    test('two rows could hold together when no question is given two '
        'answers between them, and then one of them is not enough', () {
      // Two rows on one question and a third on another: "blue" and "yes to
      // breathless" could both hold, so the cause needs two.
      final mixed = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [
          question('skin', answers: ['blue', 'white', 'as_usual']),
          question('breathless'),
        ],
        evidence: [
          row('skin', 'blue', supports: ['clot']),
          row('skin', 'white', supports: ['clot']),
          row('breathless', 'yes', supports: ['clot']),
        ],
      );
      expect(
        outcome(mixed, answers: {'skin': 'blue', 'breathless': 'no'}).band,
        today,
      );
      expect(
        outcome(mixed, answers: {'skin': 'as_usual', 'breathless': 'yes'}).band,
        today,
      );
      expect(
        outcome(mixed, answers: {'skin': 'white', 'breathless': 'yes'}).band,
        emergency,
      );
    });

    test('two rows on two answers could hold together when they give no '
        'question two answers, and cannot when they do', () {
      // The contract allows a row on two answers. The parser lets no such
      // table through today: a converted table has one pair to a row, so no
      // patient can reach this. Both rows give "breathless" the same answer,
      // so one set of answers makes both hold, and the cause needs both.
      final together = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless'), question('swollen')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
          rowWhen({'breathless': 'yes', 'swollen': 'yes'}, supports: ['clot']),
        ],
      );
      // One row holds: the other is still asked about, and "no" leaves
      // "see a doctor today".
      expect(asked(step(together, answers: {'breathless': 'yes'})), 'swollen');
      expect(
        outcome(together, answers: {'breathless': 'yes', 'swollen': 'no'}).band,
        today,
      );
      expect(
        outcome(
          together,
          answers: {'breathless': 'yes', 'swollen': 'yes'},
        ).band,
        emergency,
      );

      // These two give "breathless" two answers, so they cannot hold
      // together, and the one that holds is enough.
      final apart = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless'), question('swollen')],
        evidence: [
          rowWhen({'breathless': 'yes', 'swollen': 'yes'}, supports: ['clot']),
          rowWhen({'breathless': 'no', 'swollen': 'yes'}, supports: ['clot']),
        ],
      );
      for (final breathless in ['yes', 'no']) {
        expect(
          outcome(
            apart,
            answers: {'breathless': breathless, 'swollen': 'yes'},
          ).band,
          emergency,
          reason: 'breathless $breathless',
        );
        expect(
          outcome(
            apart,
            answers: {'breathless': breathless, 'swollen': 'no'},
          ).band,
          care,
          reason: 'breathless $breathless',
        );
      }
    });

    test('only an emergency-band cause gives it: two rows that hold for a '
        'cause in a band below do not, must-not-miss or not', () {
      // The emergency cause has no row. Each other cause, one in each band
      // below emergency, has two rows on two questions. The "today" one is
      // must-not-miss.
      final below = table(
        causes: [
          cause('clot', emergency),
          cause('infection', today, mustNotMiss: true),
          cause('nerve', soon),
          cause('strain', care),
        ],
        questions: [
          question('fever'),
          question('hot_skin'),
          question('tingling'),
          question('numb'),
          question('fall'),
          question('sore_to_press'),
        ],
        evidence: [
          row('fever', 'yes', supports: ['infection']),
          row('hot_skin', 'yes', supports: ['infection']),
          row('tingling', 'yes', supports: ['nerve']),
          row('numb', 'yes', supports: ['nerve']),
          row('fall', 'yes', supports: ['strain']),
          row('sore_to_press', 'yes', supports: ['strain']),
        ],
      );
      Map<String, String> yesTo(Set<String> yes) => {
        for (final q in below.questions)
          q.id: yes.contains(q.id) ? 'yes' : 'no',
      };
      for (final (first, second, band) in [
        ('fever', 'hot_skin', today),
        ('tingling', 'numb', soon),
        ('fall', 'sore_to_press', care),
      ]) {
        // Both rows of the cause hold: the outcome is the cause's own band.
        expect(
          outcome(below, answers: yesTo({first, second})).band,
          band,
          reason: 'yes to $first and $second',
        );
        // And the interview does not stop on them: with nothing else
        // answered, a question of the table is still asked.
        expect(
          step(below, answers: {first: 'yes', second: 'yes'}),
          isA<AskQuestion>(),
          reason: 'yes to $first and $second',
        );
      }
      // Every row of the table holds, two for each cause below emergency.
      for (final floor in [today, soon, care]) {
        final all = {for (final q in below.questions) q.id};
        expect(
          outcome(below, floor: floor, answers: yesTo(all)).band,
          today,
          reason: 'floor ${floor.json}',
        );
      }
    });

    test('one row each for two emergency causes does not give it', () {
      final twoCauses = table(
        causes: [cause('clot', emergency), cause('bleed', emergency)],
        questions: [
          question('breathless'),
          question('swollen'),
          question('black_stool'),
          question('faint'),
        ],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
          row('swollen', 'yes', supports: ['clot']),
          row('black_stool', 'yes', supports: ['bleed']),
          row('faint', 'yes', supports: ['bleed']),
        ],
      );
      final o = outcome(
        twoCauses,
        answers: {
          'breathless': 'yes',
          'swollen': 'no',
          'black_stool': 'yes',
          'faint': 'no',
        },
      );
      expect(o.band, today);
    });

    test('the supporting rows are counted over the whole table: a row put '
        'out of reach by an answer or by "I am not sure" is still needed', () {
      // "No" to the second question.
      expect(
        outcome(
          twoQuestions,
          answers: {'breathless': 'yes', 'swollen': 'no', 'fall': 'no'},
        ).band,
        today,
      );
      // "I am not sure" to it: the danger sign given to the first question is
      // one row short ("What this cannot do", the entry on "not sure").
      expect(
        outcome(
          twoQuestions,
          answers: {'breathless': 'yes', 'fall': 'no'},
          unsure: {'swollen'},
        ).band,
        today,
      );
    });

    test('every answer "No" does not give it when one of the two rows is on '
        'a "No" (#180)', () {
      // "No" to the fall supports the clot by absence. That is one row of
      // the cause's two.
      final byAbsence = table(
        causes: [cause('clot', emergency), cause('sprain', care)],
        questions: [question('swollen'), question('fall')],
        evidence: [
          row('swollen', 'yes', supports: ['clot']),
          row('fall', 'no', supports: ['clot']),
          row('fall', 'yes', supports: ['sprain']),
        ],
      );
      final o = interview(byAbsence).outcome;
      expect(o.band, isNot(emergency));
      expect(o.band, today);
    });

    test(
      'what this cannot do: two rows that hold on absence still give it',
      () {
        // Nothing in a generated answer says whether it is a danger sign or an
        // absence, so two "No" rows count as two.
        final twoAbsences = table(
          causes: [cause('clot', emergency), cause('sprain', care)],
          questions: [question('fall'), question('better_at_rest')],
          evidence: [
            row('fall', 'no', supports: ['clot']),
            row('better_at_rest', 'no', supports: ['clot']),
            row('fall', 'yes', supports: ['sprain']),
          ],
        );
        expect(interview(twoAbsences).outcome.band, emergency);
      },
    );
  });

  group('Evidence: which rows hold and what a row counts', () {
    test('a row holds only when every pair of its "when" is among the '
        'answers', () {
      // The contract allows a row on two answers; a converted table has none.
      final twoPairs = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless'), question('swollen')],
        evidence: [
          rowWhen({'breathless': 'yes', 'swollen': 'yes'}, supports: ['clot']),
        ],
      );
      // Its only supporting row holds: emergency.
      expect(
        outcome(
          twoPairs,
          answers: {'breathless': 'yes', 'swollen': 'yes'},
        ).band,
        emergency,
      );
      // One pair of the two: the row does not hold, and nothing is supported.
      for (final yes in ['breathless', 'swollen']) {
        final o = outcome(
          twoPairs,
          answers: {
            for (final q in ['breathless', 'swollen'])
              q: q == yes ? 'yes' : 'no',
          },
        );
        expect(o.band, care, reason: 'yes to $yes only');
      }
    });

    test('a row that holds gives a cause one count, however often it names '
        'the cause', () {
      final namedTwice = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless'), question('swollen')],
        evidence: [
          row('breathless', 'yes', supports: ['clot', 'clot']),
          row('swollen', 'yes', supports: ['clot']),
        ],
      );
      expect(
        outcome(
          namedTwice,
          answers: {'breathless': 'yes', 'swollen': 'no'},
        ).band,
        today,
      );
    });

    test('an answer that is not in the question\'s bank is no answer: the '
        'question is still to ask', () {
      final t = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
        ],
      );
      expect(asked(step(t, answers: {'breathless': 'maybe'})), 'breathless');
      // Nor does an answer to a question the table does not have count.
      expect(asked(step(t, answers: {'chest_pain': 'yes'})), 'breathless');
    });

    test('a question in "unsure" gives no evidence, also when an answer to '
        'it is held', () {
      final t = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [question('breathless')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
        ],
      );
      final o = outcome(
        t,
        answers: {'breathless': 'yes'},
        unsure: {'breathless'},
      );
      expect(o.band, care);
    });
  });

  group('The outcome: the band (rule 5 of #169)', () {
    // One cause in each band, each with its own question; the emergency one
    // has two.
    final bands = table(
      causes: [
        cause('clot', emergency),
        cause('infection', today),
        cause('nerve', soon),
        cause('strain', care),
      ],
      questions: [
        question('breathless'),
        question('swollen'),
        question('fever'),
        question('tingling'),
        question('fall'),
      ],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('swollen', 'yes', supports: ['clot']),
        row('fever', 'yes', supports: ['infection']),
        row('tingling', 'yes', supports: ['nerve']),
        row('fall', 'yes', supports: ['strain']),
      ],
    );
    UrgencyBand bandWith(UrgencyBand floor, Set<String> yes) => outcome(
      bands,
      floor: floor,
      answers: {
        for (final q in bands.questions)
          q.id: yes.contains(q.id) ? 'yes' : 'no',
      },
    ).band;

    test('the floor itself when no possible cause is supported, however '
        'urgent the causes still possible are', () {
      for (final floor in UrgencyBand.values) {
        expect(bandWith(floor, {}), floor, reason: 'floor ${floor.json}');
      }
    });

    test('the most urgent among the floor and the bands of the supported '
        'possible causes', () {
      expect(bandWith(care, {'fall'}), care);
      expect(bandWith(care, {'tingling'}), soon);
      expect(bandWith(care, {'fever'}), today);
      expect(bandWith(care, {'fall', 'tingling', 'fever'}), today);

      expect(bandWith(soon, {'fall'}), soon);
      expect(bandWith(soon, {'tingling'}), soon);
      expect(bandWith(soon, {'fever'}), today);

      expect(bandWith(today, {'fall'}), today);
      expect(bandWith(today, {'tingling'}), today);
      expect(bandWith(today, {'fever'}), today);
    });

    test('a supported emergency-band cause with too few rows counts as "see '
        'a doctor today", whatever the floor', () {
      expect(bandWith(care, {'breathless'}), today);
      expect(bandWith(soon, {'breathless'}), today);
      expect(bandWith(today, {'breathless'}), today);
      expect(bandWith(emergency, {'breathless'}), emergency);
      // Also beside a supported cause in a less urgent band.
      expect(bandWith(care, {'swollen', 'fall'}), today);
    });

    test('never less urgent than the floor, whatever the answers', () {
      var outcomes = 0;
      for (final floor in UrgencyBand.values) {
        for (final (answers, unsure) in everyState(bands.questions)) {
          final s = step(bands, floor: floor, answers: answers, unsure: unsure);
          if (s is! EngineOutcome) continue;
          outcomes++;
          expect(
            s.band.index,
            lessThanOrEqualTo(floor.index),
            reason: 'floor ${floor.json}, $answers, unsure $unsure',
          );
        }
      }
      // Every question answered or unsure gives an outcome: 3 to the power 5
      // of them at each floor, and more where the emergency outcome stops
      // the interview early.
      expect(outcomes, greaterThan(4 * 243));
    });

    test('a supported cause that an answer rules out adds nothing to the '
        'band', () {
      final ruledOut = table(
        causes: [cause('infection', today), cause('strain', care)],
        questions: [question('fever'), question('vaccinated')],
        evidence: [
          row('fever', 'yes', supports: ['infection']),
          row('vaccinated', 'yes', rulesOut: ['infection']),
        ],
      );
      expect(
        outcome(ruledOut, answers: {'fever': 'yes', 'vaccinated': 'no'}).band,
        today,
      );
      expect(
        outcome(ruledOut, answers: {'fever': 'yes', 'vaccinated': 'yes'}).band,
        care,
      );
    });
  });

  group('"I am not sure" to the question about an emergency cause (8)', () {
    final oneQuestion = table(
      causes: [cause('clot', emergency), cause('strain', care)],
      questions: [question('breathless'), question('fall')],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('fall', 'yes', supports: ['strain']),
      ],
    );

    test('supports nothing: the outcome is the floor, with that cause\'s '
        'warning signs on it', () {
      for (final floor in UrgencyBand.values) {
        final o = outcome(
          oneQuestion,
          floor: floor,
          answers: {'fall': 'no'},
          unsure: {'breathless'},
        );
        expect(o.band, floor, reason: 'floor ${floor.json}');
        expect(signs(o), contains('Sign clot'));
      }
    });

    test('unless another answer supports something more urgent', () {
      final withToday = table(
        causes: [cause('clot', emergency), cause('infection', today)],
        questions: [question('breathless'), question('fever')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
          row('fever', 'yes', supports: ['infection']),
        ],
      );
      expect(
        outcome(
          withToday,
          floor: care,
          answers: {'fever': 'yes'},
          unsure: {'breathless'},
        ).band,
        today,
      );
    });

    test('the question is not asked again', () {
      expect(asked(step(oneQuestion, unsure: {'breathless'})), 'fall');
    });
  });
}
