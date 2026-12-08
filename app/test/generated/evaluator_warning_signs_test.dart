// The warning signs `GeneratedTableEvaluator` gives (#197, point 5): the
// "warning signs" and "the order of the possible causes" entries of its
// class doc, rules 6 and 7 of #169. Made-up tables, not clinical content.

import 'package:flutter_test/flutter_test.dart';

import 'evaluator_tables.dart';

void main() {
  // In table order: an everyday cause, one to be seen soon, the emergency
  // one, a must-not-miss one to be seen today, a second one to be seen soon.
  final t = table(
    causes: [
      cause('strain', care, signs: ['Strain 1', 'Strain 2']),
      cause('nerve', soon, signs: ['Nerve 1']),
      cause('clot', emergency, signs: ['Clot 1', 'Clot 2']),
      cause('infection', today, mustNotMiss: true, signs: ['Infection 1']),
      cause('artery', soon, signs: ['Artery 1']),
    ],
    questions: [
      question('fall'),
      question('sore_to_press'),
      question('tingling'),
      question('breathless'),
      question('swollen'),
      question('fever'),
    ],
    evidence: [
      row(
        'fall',
        'yes',
        supports: ['strain'],
        rulesOut: ['nerve', 'infection'],
      ),
      row('sore_to_press', 'yes', supports: ['strain']),
      row('tingling', 'yes', supports: ['nerve']),
      row('breathless', 'yes', supports: ['clot']),
      row('swollen', 'yes', supports: ['clot']),
      row('fever', 'yes', supports: ['infection']),
    ],
  );
  List<String> signsWith(Set<String> yes) => signs(
    outcome(
      t,
      answers: {
        for (final q in t.questions) q.id: yes.contains(q.id) ? 'yes' : 'no',
      },
    ),
  );

  group('Warning signs: those of every possible cause, in the order of the '
      'possible causes (rules 6 and 7 of #169)', () {
    test('with nothing supported: the more urgent band first, then table '
        'order, each cause\'s signs in its own order', () {
      expect(signsWith({}), [
        'Clot 1',
        'Clot 2',
        'Infection 1',
        'Nerve 1',
        'Artery 1',
        'Strain 1',
        'Strain 2',
      ]);
    });

    test('a supported cause comes first, whatever its band', () {
      expect(signsWith({'tingling'}), [
        'Nerve 1',
        'Clot 1',
        'Clot 2',
        'Infection 1',
        'Artery 1',
        'Strain 1',
        'Strain 2',
      ]);
    });

    test('most supporting rows first, then the more urgent band', () {
      // The strain has two rows, the clot and the nerve one each.
      expect(signsWith({'sore_to_press', 'fall', 'breathless', 'tingling'}), [
        'Strain 1',
        'Strain 2',
        'Clot 1',
        'Clot 2',
        // The nerve is ruled out by the fall. The infection is too, and
        // stays: it is must-not-miss.
        'Infection 1',
        'Artery 1',
      ]);
    });

    test('a row that holds counts in the order for an emergency-band cause '
        'too, also when it is not enough for the emergency outcome', () {
      // One of the clot's two rows, and one of the strain's: the same count,
      // so the more urgent band decides and the clot is first. Were the
      // clot's row not counted, the strain would be.
      expect(signsWith({'swollen', 'sore_to_press'}), [
        'Clot 1',
        'Clot 2',
        'Strain 1',
        'Strain 2',
        'Infection 1',
        'Nerve 1',
        'Artery 1',
      ]);
      // With both of the strain's rows the strain is first.
      expect(signsWith({'swollen', 'sore_to_press', 'fall'}).take(4), [
        'Strain 1',
        'Strain 2',
        'Clot 1',
        'Clot 2',
      ]);
    });

    test('not those of a cause an answer rules out', () {
      final withFall = signsWith({'fall'});
      expect(withFall, isNot(contains('Nerve 1')));
      expect(withFall, [
        'Strain 1',
        'Strain 2',
        'Clot 1',
        'Clot 2',
        'Infection 1',
        'Artery 1',
      ]);
    });

    test('also those of a cause that is not named', () {
      final o = outcome(t, answers: {for (final q in t.questions) q.id: 'no'});
      // Five causes are possible and three are named.
      expect(o.possibleCauseIds, ['strain', 'nerve', 'infection']);
      expect(signs(o), containsAll(['Clot 1', 'Clot 2', 'Artery 1']));
    });

    test('on the emergency outcome too', () {
      expect(signsWith({'breathless', 'swollen'}), [
        'Clot 1',
        'Clot 2',
        'Infection 1',
        'Nerve 1',
        'Artery 1',
        'Strain 1',
        'Strain 2',
      ]);
    });
  });

  group('Each sign once', () {
    test('a sign two causes share is given once, at its first place', () {
      final shared = table(
        causes: [
          cause('strain', care, signs: ['Much worse pain', 'Strain 2']),
          cause('nerve', soon, signs: ['Nerve 1', 'Much worse pain']),
        ],
        questions: [question('fall')],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
        ],
      );
      expect(signs(outcome(shared, answers: {'fall': 'no'})), [
        'Nerve 1',
        'Much worse pain',
        'Strain 2',
      ]);
      expect(signs(outcome(shared, answers: {'fall': 'yes'})), [
        'Much worse pain',
        'Strain 2',
        'Nerve 1',
      ]);
    });
  });

  group('None when every cause is ruled out', () {
    test('the card builder then shows the not-covered card\'s', () {
      final allOut = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall')],
        evidence: [
          row('fall', 'no', rulesOut: ['strain', 'nerve']),
        ],
      );
      expect(outcome(allOut, answers: {'fall': 'no'}).warningSigns, isEmpty);
      expect(signs(outcome(allOut, answers: {'fall': 'yes'})), [
        'Sign nerve',
        'Sign strain',
      ]);
    });
  });
}
