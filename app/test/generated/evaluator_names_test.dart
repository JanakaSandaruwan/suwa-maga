// The possible-cause ids `GeneratedTableEvaluator` gives, the names the card
// may show (#197, point 3): the "possible-cause ids" entry of its class doc,
// rule 6 of #169 as changed by #188, and the entries of "What this cannot
// do" that follow from it. Made-up tables, not clinical content.

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'evaluator_tables.dart';

void main() {
  List<String> names(
    Presentation table,
    Set<String> yes, {
    UrgencyBand floor = care,
  }) => outcome(
    table,
    floor: floor,
    answers: {
      for (final q in table.questions) q.id: yes.contains(q.id) ? 'yes' : 'no',
    },
  ).possibleCauseIds;

  group('First the possible causes an answer supports, in the order of the '
      'possible causes', () {
    // Five everyday causes. "Yes" to the first question supports four of
    // them; "yes" to the second gives one of those a second row.
    final t = table(
      causes: [
        cause('a_care', care),
        cause('b_soon', soon),
        cause('c_today', today),
        cause('d_soon', soon),
        cause('e_care', care),
      ],
      questions: [question('first'), question('second')],
      evidence: [
        row(
          'first',
          'yes',
          supports: ['a_care', 'b_soon', 'c_today', 'd_soon'],
        ),
        row('second', 'yes', supports: ['d_soon']),
      ],
    );

    test('with the same number of rows: the more urgent band first, then '
        'table order; the first three', () {
      expect(names(t, {'first'}), ['c_today', 'b_soon', 'd_soon']);
    });

    test('most supporting rows first, whatever the band', () {
      expect(names(t, {'first', 'second'}), ['d_soon', 'c_today', 'b_soon']);
    });

    test('a supported cause comes before every unsupported one, whatever '
        'their bands and places in the table', () {
      expect(names(t, {'second'}), ['d_soon', 'a_care', 'b_soon']);
    });
  });

  group('Then the possible causes no answer supports, outside the emergency '
      'band, that no holding row rules out, in table order', () {
    // In table order: an everyday cause, a must-not-miss one to be seen
    // today, one to be seen soon, the emergency one, one more everyday one.
    final t = table(
      causes: [
        cause('strain', care),
        cause('infection', today, mustNotMiss: true),
        cause('nerve', soon),
        cause('clot', emergency),
        cause('sprain', care),
      ],
      questions: [
        question('tingling'),
        question('breathless'),
        question('swollen'),
        question('twisted'),
      ],
      evidence: [
        row('tingling', 'yes', supports: ['nerve']),
        row('breathless', 'yes', supports: ['clot']),
        row('swollen', 'yes', supports: ['clot']),
        row('twisted', 'yes', supports: ['sprain']),
      ],
    );

    test('with nothing supported: the first three causes outside the '
        'emergency band, in table order and not by band', () {
      expect(names(t, {}), ['strain', 'infection', 'nerve']);
    });

    test('a name is not a finding: the first can be a serious one, because '
        'the table listed it first ("What this cannot do")', () {
      final seriousFirst = table(
        causes: [
          cause('infection', today, mustNotMiss: true),
          cause('strain', care),
          cause('clot', emergency),
        ],
        questions: [question('breathless')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
        ],
      );
      // Nothing the patient said supports either name.
      final o = outcome(seriousFirst, answers: {'breathless': 'no'});
      expect(o.possibleCauseIds, ['infection', 'strain']);
      expect(o.band, care);
    });

    test('the supported cause first, then the unsupported ones in table '
        'order, to three', () {
      expect(names(t, {'tingling'}), ['nerve', 'strain', 'infection']);
      expect(names(t, {'twisted'}), ['sprain', 'strain', 'infection']);
      expect(names(t, {'tingling', 'twisted'}), ['nerve', 'sprain', 'strain']);
    });

    test('an emergency-band cause no answer supports is not named, with or '
        'without a supported cause beside it', () {
      for (final yes in [
        <String>{},
        {'tingling'},
        {'twisted'},
        {'tingling', 'twisted'},
      ]) {
        expect(names(t, yes), isNot(contains('clot')), reason: 'yes to $yes');
      }
    });

    test('an emergency-band cause an answer supports is named: one row, '
        'which is not enough for the emergency outcome', () {
      final o = outcome(
        t,
        answers: {
          'tingling': 'no',
          'breathless': 'yes',
          'swollen': 'no',
          'twisted': 'no',
        },
      );
      expect(o.band, today);
      expect(o.possibleCauseIds, ['clot', 'strain', 'infection']);
    });

    test('the names do not depend on the floor', () {
      for (final yes in subsets([for (final q in t.questions) q.id])) {
        final atCare = names(t, yes);
        for (final floor in UrgencyBand.values) {
          expect(names(t, yes, floor: floor), atCare, reason: '$yes, $floor');
        }
      }
    });
  });

  group('A cause a holding row lists in rules_out', () {
    // "Yes" to the fall supports the strain and rules out the infection and
    // the nerve. The infection is must-not-miss, so it stays possible; the
    // nerve is gone. "No" to the cold skin also rules out the infection.
    final t = table(
      causes: [
        cause('strain', care),
        cause('infection', today, mustNotMiss: true),
        cause('nerve', soon),
        cause('clot', emergency),
      ],
      questions: [question('fall'), question('fever'), question('hot_skin')],
      evidence: [
        row(
          'fall',
          'yes',
          supports: ['strain'],
          rulesOut: ['infection', 'nerve'],
        ),
        row('fever', 'yes', supports: ['infection']),
        row('hot_skin', 'no', rulesOut: ['infection']),
      ],
    );

    test('an unsupported must-not-miss cause that a holding row rules out '
        'is not named, and its warning signs are still on the card', () {
      final o = outcome(
        t,
        answers: {'fall': 'no', 'fever': 'no', 'hot_skin': 'no'},
      );
      expect(o.possibleCauseIds, ['strain', 'nerve']);
      expect(signs(o), contains('Sign infection'));
    });

    test('the same cause is named while no holding row rules it out', () {
      final o = outcome(
        t,
        answers: {'fall': 'no', 'fever': 'no', 'hot_skin': 'yes'},
      );
      expect(o.possibleCauseIds, ['strain', 'infection', 'nerve']);
    });

    test('a cause an answer supports is named also when another holding '
        'row rules it out', () {
      final o = outcome(
        t,
        answers: {'fall': 'no', 'fever': 'yes', 'hot_skin': 'no'},
      );
      expect(o.possibleCauseIds, ['infection', 'strain', 'nerve']);
    });

    test('the fallback: one supported cause and no other name left gives '
        'the first three possible causes by rank, as before #188', () {
      // The strain is supported. The nerve is ruled out, the infection is
      // spoken against, and nothing supports the clot. So nothing may stand
      // beside the strain, and the names are the ones of before #188.
      final o = outcome(
        t,
        answers: {'fall': 'yes', 'fever': 'no', 'hot_skin': 'yes'},
      );
      expect(o.possibleCauseIds, ['strain', 'clot', 'infection']);
    });

    test('only there is an emergency-band cause no answer supports named: '
        'with one more everyday cause left it is not', () {
      // The same table with a cause the fall does not rule out.
      final oneMore = table(
        causes: [...t.differentials, cause('sprain', care)],
        questions: t.questions,
        evidence: t.evidence,
      );
      final o = outcome(
        oneMore,
        answers: {'fall': 'yes', 'fever': 'no', 'hot_skin': 'yes'},
      );
      expect(o.possibleCauseIds, ['strain', 'sprain']);
    });
  });

  group('Fewer than two names', () {
    test('with no cause supported: no names, though one cause outside the '
        'emergency band is left', () {
      final lone = table(
        causes: [
          cause('clot', emergency),
          cause('bleed', emergency),
          cause('strain', care),
        ],
        questions: [question('fall'), question('breathless')],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
          row('breathless', 'yes', supports: ['clot', 'bleed']),
        ],
      );
      expect(names(lone, {}), isEmpty);
      // With that one cause supported the fallback names all three.
      expect(names(lone, {'fall'}), ['strain', 'clot', 'bleed']);
    });

    test('the fallback gives two names when exactly two causes are '
        'possible', () {
      // Two names is the least the line may show (D9): "none when fewer than
      // two are possible", so two are enough. The strain is supported. The
      // clot is the only other cause, in the emergency band and supported by
      // no answer, so by the rule of #188 it may not stand beside the strain
      // and that list has one name. The fallback gives the names of before
      // #188: both possible causes by rank, the supported one first though
      // the table lists it second.
      final pair = table(
        causes: [cause('clot', emergency), cause('strain', care)],
        questions: [
          question('fall'),
          question('breathless'),
          question('swollen'),
        ],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
          row('breathless', 'yes', supports: ['clot']),
          row('swollen', 'yes', supports: ['clot']),
        ],
      );
      expect(names(pair, {'fall'}), ['strain', 'clot']);
      // With nothing supported the fallback does not run: the strain alone
      // is one name, so none.
      expect(names(pair, {}), isEmpty);
    });

    test('the fallback gives none when the supported cause is the only one '
        'possible', () {
      final alone = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall')],
        evidence: [
          row('fall', 'yes', supports: ['strain'], rulesOut: ['nerve']),
        ],
      );
      expect(names(alone, {'fall'}), isEmpty);
      expect(names(alone, {}), ['strain', 'nerve']);
    });

    test('two names are enough', () {
      final two = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall')],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
        ],
      );
      expect(names(two, {}), ['strain', 'nerve']);
      expect(names(two, {'fall'}), ['strain', 'nerve']);
    });

    test('no names when every cause is ruled out', () {
      final none = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall')],
        evidence: [
          row('fall', 'no', rulesOut: ['strain', 'nerve']),
        ],
      );
      final o = outcome(none, answers: {'fall': 'no'});
      expect(o.possibleCauseIds, isEmpty);
      expect(o.warningSigns, isEmpty);
    });
  });

  group('On the emergency outcome', () {
    test('the names are worked out the same way; the card that shows none '
        'of them is the card builder\'s', () {
      final t = table(
        causes: [
          cause('clot', emergency),
          cause('strain', care),
          cause('nerve', soon),
        ],
        questions: [question('breathless'), question('swollen')],
        evidence: [
          row('breathless', 'yes', supports: ['clot']),
          row('swollen', 'yes', supports: ['clot']),
        ],
      );
      final o = outcome(t, answers: {'breathless': 'yes', 'swollen': 'yes'});
      expect(o.band, emergency);
      expect(o.possibleCauseIds, ['clot', 'strain', 'nerve']);
    });
  });
}
