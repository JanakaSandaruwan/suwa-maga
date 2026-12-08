// No answer rules out an emergency-band or a must-not-miss cause (#197,
// point 2): the "Evidence" entry of the class doc of
// `GeneratedTableEvaluator`, rule 3 of #169. Made-up tables, not clinical
// content.

import 'package:flutter_test/flutter_test.dart';

import 'evaluator_tables.dart';

void main() {
  // "Yes" to the first question rules out all three causes. One is in the
  // emergency band and not marked must-not-miss, one is must-not-miss and
  // outside the emergency band, one is neither. Each has a question of its
  // own after that.
  final t = table(
    causes: [
      cause('clot', emergency),
      cause('infection', today, mustNotMiss: true),
      cause('strain', care),
    ],
    questions: [
      question('started_at_sport'),
      question('breathless'),
      question('swollen'),
      question('fever'),
      question('sore_to_press'),
    ],
    evidence: [
      row('started_at_sport', 'yes', rulesOut: ['clot', 'infection', 'strain']),
      row('breathless', 'yes', supports: ['clot']),
      row('swollen', 'yes', supports: ['clot']),
      row('fever', 'yes', supports: ['infection']),
      row('sore_to_press', 'yes', supports: ['strain']),
    ],
  );
  Map<String, String> yesTo(Set<String> yes) => {
    for (final q in t.questions) q.id: yes.contains(q.id) ? 'yes' : 'no',
  };

  group('Evidence: a row that holds rules out the causes in its rules_out, '
      'except an emergency-band or must-not-miss cause', () {
    test(
      'a cause that is neither is ruled out: its warning signs are gone',
      () {
        expect(signs(outcome(t, answers: yesTo({}))), [
          'Sign clot',
          'Sign infection',
          'Sign strain',
        ]);
        expect(signs(outcome(t, answers: yesTo({'started_at_sport'}))), [
          'Sign clot',
          'Sign infection',
        ]);
      },
    );

    test('and the question about it is no longer asked', () {
      final asked = interview(
        t,
        answer: (q) => q.id == 'started_at_sport' ? 'yes' : 'no',
      ).asked;
      expect(asked, isNot(contains('sore_to_press')));
      // While the same question is asked when the cause is still possible.
      expect(interview(t).asked, contains('sore_to_press'));
    });

    test('an emergency-band cause is not ruled out, must-not-miss or not: '
        'its questions are still asked and two rows still give emergency', () {
      final run = interview(
        t,
        answer: (q) => switch (q.id) {
          'started_at_sport' || 'breathless' || 'swollen' => 'yes',
          _ => 'no',
        },
      );
      expect(run.asked, ['started_at_sport', 'breathless', 'swollen']);
      expect(run.outcome.band, emergency);
      expect(signs(run.outcome), contains('Sign clot'));
    });

    test('an emergency-band cause is not ruled out: one row for it still '
        'counts as "see a doctor today"', () {
      final o = outcome(t, answers: yesTo({'started_at_sport', 'swollen'}));
      expect(o.band, today);
      expect(signs(o), contains('Sign clot'));
    });

    test('a must-not-miss cause is not ruled out: its question is still '
        'asked, and its row still raises the band and names it', () {
      final run = interview(
        t,
        answer: (q) => switch (q.id) {
          'started_at_sport' || 'fever' => 'yes',
          _ => 'no',
        },
      );
      expect(run.asked, contains('fever'));
      expect(run.outcome.band, today);
      expect(signs(run.outcome), contains('Sign infection'));
      expect(run.outcome.possibleCauseIds, contains('infection'));
    });

    test('a must-not-miss cause is not ruled out when its band is the least '
        'urgent one either', () {
      final mild = table(
        causes: [
          cause('anaemia', care, mustNotMiss: true),
          cause('strain', care),
        ],
        questions: [question('started_at_sport'), question('pale')],
        evidence: [
          row('started_at_sport', 'yes', rulesOut: ['anaemia', 'strain']),
          row('pale', 'yes', supports: ['anaemia']),
        ],
      );
      final run = interview(mild, answer: (_) => 'yes');
      expect(run.asked, ['started_at_sport', 'pale']);
      expect(signs(run.outcome), ['Sign anaemia']);
    });

    test('whatever the order of the rows in the table', () {
      // The row that rules out, last instead of first.
      final reversed = table(
        causes: t.differentials,
        questions: t.questions,
        evidence: t.evidence.reversed.toList(),
      );
      for (final yes in subsets([for (final q in t.questions) q.id])) {
        expect(
          describeStep(step(reversed, answers: yesTo(yes))),
          describeStep(step(t, answers: yesTo(yes))),
          reason: 'yes to $yes',
        );
      }
      expect(signs(outcome(reversed, answers: yesTo({'started_at_sport'}))), [
        'Sign clot',
        'Sign infection',
      ]);
    });

    test('every cause ruled out but the protected ones: they are all that '
        'is left, at every floor', () {
      for (final floor in [emergency, today, soon, care]) {
        final o = outcome(
          t,
          floor: floor,
          answers: yesTo({'started_at_sport'}),
        );
        expect(o.band, floor, reason: 'floor ${floor.json}');
        expect(signs(o), ['Sign clot', 'Sign infection']);
      }
    });
  });
}
