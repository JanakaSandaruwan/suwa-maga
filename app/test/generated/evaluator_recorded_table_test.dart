// `GeneratedTableEvaluator` on the one table Gemini wrote that is kept in the
// repo: every way to answer its six yes-or-no questions (#197, points 1 to
// 6). What each answer set should give is worked out here from the table's
// rows, which the doc comment of `recordedTable` lists, and from the rule of
// the class doc each test names. No call to Gemini: the reply is a file.
//
// The 64 answer sets are held in two ways, and each test's name says which:
//
// - as a button interview, each question answered when it is asked. The
//   emergency outcome ends 16 of the sets after the third question, with
//   three answers held, and those 16 are 2 interviews. So the 64 sets make
//   50 different interviews;
// - as a full answer set, all six answers held at once, which no interview
//   reaches for those 16 sets.

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'evaluator_tables.dart';

const _breathing = 'q_breathing';
const _fever = 'q_fever';
const _swelling = 'q_swelling';
const _activity = 'q_activity';
const _walking = 'q_walking_pain';
const _shooting = 'q_shooting';

void main() {
  final t = recordedTable();

  /// A button interview with "yes" to the questions in [yes] and "no" to the
  /// rest.
  Interview run(Set<String> yes, {UrgencyBand floor = today}) => interview(
    t,
    floor: floor,
    answer: (q) => q.answers[yes.any((id) => gen(id) == q.id) ? 0 : 1].id,
  );

  /// The outcome with all six answers held at once: "yes" to the questions
  /// in [yes] and "no" to the rest.
  EngineOutcome full(Set<String> yes, {UrgencyBand floor = today}) =>
      outcome(t, floor: floor, answers: recordedAnswers(t, yes));

  /// The outcome of [yes] held each way: as the interview it makes, and as a
  /// full answer set.
  Map<String, EngineOutcome> bothWays(
    Set<String> yes, {
    UrgencyBand floor = today,
  }) => {
    'interview': run(yes, floor: floor).outcome,
    'full set': full(yes, floor: floor),
  };

  /// The warning signs of the causes in [causes], in that order.
  List<String> signsOf(List<String> causes) => [
    for (final id in causes) ...en(t.differential(gen(id))!.warningSigns),
  ];

  final everySet = subsets(recordedQuestions).toList();

  test('the table is the one these tests were written for', () {
    expect(everySet, hasLength(64));
    expect(
      {
        for (final d in t.differentials)
          bare([d.id]).single: (d.band, d.mustNotMiss),
      },
      {
        'dvt': (emergency, true),
        'cellulitis': (today, true),
        'sciatica': (soon, false),
        'muscle_strain': (care, false),
        'peripheral_artery_disease': (soon, true),
        'joint_injury': (care, false),
      },
    );
    expect(bare(t.questions.map((q) => q.id)), recordedQuestions);
    expect(
      {
        for (final row in t.evidence)
          bare(row.when.keys).single: [bare(row.supports), bare(row.rulesOut)],
      },
      {
        _breathing: [
          ['dvt'],
          ['muscle_strain', 'joint_injury'],
        ],
        _fever: [
          ['cellulitis'],
          ['muscle_strain', 'peripheral_artery_disease'],
        ],
        _swelling: [
          ['dvt', 'cellulitis'],
          <String>[],
        ],
        _activity: [
          ['muscle_strain', 'joint_injury'],
          ['dvt', 'peripheral_artery_disease'],
        ],
        _walking: [
          ['peripheral_artery_disease'],
          ['muscle_strain'],
        ],
        _shooting: [
          ['sciatica'],
          ['cellulitis'],
        ],
      },
    );
    // Every row is on the "yes" of its question, the first answer.
    for (final row in t.evidence) {
      final q = t.question(row.when.keys.single)!;
      expect(row.when.values.single, q.answers.first.id);
      expect(q.answers, hasLength(2));
    }
  });

  group('The urgency (point 1)', () {
    test('emergency exactly when both rows of the emergency cause hold: yes '
        'to the breathing and to the swelling (each of the 64 sets as an '
        'interview and as a full set)', () {
      for (final floor in [today, soon, care]) {
        for (final yes in everySet) {
          for (final MapEntry(key: way, value: o) in bothWays(
            yes,
            floor: floor,
          ).entries) {
            expect(
              o.band == emergency,
              yes.containsAll([_breathing, _swelling]),
              reason: '$way, floor ${floor.json}, yes to $yes',
            );
          }
        }
      }
    });

    test('below that, the most urgent among the floor, "see a doctor '
        'today" for the one supported row of the emergency cause, and the '
        'bands of the other supported causes (as an interview and as a full '
        'set)', () {
      // With the floor least urgent. Cellulitis is "today" and must-not-miss,
      // so a yes to the fever or the swelling always counts. Sciatica and
      // the poor circulation are "soon", and no answer takes either away.
      UrgencyBand expected(Set<String> yes) {
        if (yes.containsAll([_breathing, _swelling])) return emergency;
        if (yes.contains(_breathing) ||
            yes.contains(_swelling) ||
            yes.contains(_fever)) {
          return today;
        }
        if (yes.contains(_walking) || yes.contains(_shooting)) return soon;
        return care;
      }

      for (final yes in everySet) {
        for (final MapEntry(key: way, value: o) in bothWays(
          yes,
          floor: care,
        ).entries) {
          expect(o.band, expected(yes), reason: '$way, yes to $yes');
        }
      }
    });

    test('never less urgent than the floor, and the floor itself when every '
        'answer is "No" (as an interview and as a full set)', () {
      for (final floor in UrgencyBand.values) {
        for (final yes in everySet) {
          for (final MapEntry(key: way, value: o) in bothWays(
            yes,
            floor: floor,
          ).entries) {
            expect(
              o.band.index,
              lessThanOrEqualTo(floor.index),
              reason: '$way, floor ${floor.json}, yes to $yes',
            );
          }
        }
        // Every answer "No" ends no interview early: the two are one state.
        expect(run({}, floor: floor).outcome.band, floor);
        expect(full({}, floor: floor).band, floor);
      }
    });
  });

  group('No answer rules out an emergency-band or must-not-miss cause '
      '(point 2)', () {
    test('the warning signs of the three such causes are on every outcome, '
        'and those of the others are gone when an answer rules them out (as '
        'an interview and as a full set)', () {
      for (final yes in everySet) {
        for (final MapEntry(key: way, value: o) in bothWays(yes).entries) {
          final given = signs(o);
          for (final kept in [
            'dvt',
            'cellulitis',
            'peripheral_artery_disease',
            // No row rules sciatica out.
            'sciatica',
          ]) {
            expect(
              given,
              containsAll(signsOf([kept])),
              reason: '$way, $kept, $yes',
            );
          }
          // The muscle strain is ruled out by three rows, the sprain by one.
          // (An interview the emergency outcome ends before the walking
          // question has a yes to the breathing, which rules it out too.)
          final strainOut =
              yes.contains(_breathing) ||
              yes.contains(_fever) ||
              yes.contains(_walking);
          expect(
            given.toSet().containsAll(signsOf(['muscle_strain'])),
            !strainOut,
            reason: '$way, muscle_strain, $yes',
          );
          expect(
            given.toSet().containsAll(signsOf(['joint_injury'])),
            !yes.contains(_breathing),
            reason: '$way, joint_injury, $yes',
          );
        }
      }
    });
  });

  group('The names (point 3)', () {
    test('every answer "No" names the three first causes outside the '
        'emergency band, in table order', () {
      expect(bare(run({}).outcome.possibleCauseIds), [
        'cellulitis',
        'sciatica',
        'muscle_strain',
      ]);
    });

    test('the 64 full answer sets, all six answers held: none gives exactly '
        'one name, and none gives no name', () {
      final byCount = <int, int>{};
      for (final yes in everySet) {
        final count = full(yes).possibleCauseIds.length;
        byCount[count] = (byCount[count] ?? 0) + 1;
      }
      expect(byCount, {2: 1, 3: 63});
    });

    test('the 50 button interviews those sets make: none ends with exactly '
        'one name, and none with no name', () {
      // An interview is told from another by the answers it holds at its
      // end: the 16 sets with a yes to the breathing and to the swelling
      // end after the third question and differ only in the fever.
      final namesOf = <String, List<String>>{};
      for (final yes in everySet) {
        final ran = run(yes);
        namesOf['${ran.answers}'] = ran.outcome.possibleCauseIds;
      }
      expect(namesOf, hasLength(50));
      final byCount = <int, int>{};
      for (final names in namesOf.values) {
        byCount[names.length] = (byCount[names.length] ?? 0) + 1;
      }
      expect(byCount, {2: 1, 3: 49});
    });

    test('the one set with two names: both are supported, and the two '
        'other causes left are must-not-miss ones its answers rule out (the '
        'same as an interview and as a full set)', () {
      for (final MapEntry(key: way, value: o) in bothWays({
        _breathing,
        _activity,
        _shooting,
      }).entries) {
        expect(bare(o.possibleCauseIds), ['dvt', 'sciatica'], reason: way);
      }
    });

    test('the emergency cause is named exactly when an answer supports it '
        '(as an interview and as a full set)', () {
      for (final yes in everySet) {
        for (final MapEntry(key: way, value: o) in bothWays(yes).entries) {
          expect(
            bare(o.possibleCauseIds).contains('dvt'),
            yes.contains(_breathing) || yes.contains(_swelling),
            reason: '$way, yes to $yes',
          );
        }
      }
    });

    test('no name is a cause that no answer held supports and one of them '
        'rules out (as an interview and as a full set)', () {
      for (final yes in everySet) {
        final ran = run(yes);
        for (final (way, held, o) in [
          ('interview', ran.answers, ran.outcome),
          ('full set', recordedAnswers(t, yes), full(yes)),
        ]) {
          final holding = [
            for (final row in t.evidence)
              if (held[row.when.keys.single] == row.when.values.single) row,
          ];
          final supported = {for (final row in holding) ...row.supports};
          final against = {for (final row in holding) ...row.rulesOut};
          for (final name in o.possibleCauseIds) {
            expect(
              supported.contains(name) || !against.contains(name),
              isTrue,
              reason: '$way, $name, yes to $yes',
            );
          }
        }
      }
    });

    test(
      'supported causes first, then the unsupported ones in table order',
      () {
        // The shooting pain supports sciatica and rules out cellulitis, which
        // is must-not-miss and so stays possible, and is not named.
        expect(bare(run({_shooting}).outcome.possibleCauseIds), [
          'sciatica',
          'muscle_strain',
          'peripheral_artery_disease',
        ]);
        // One row of the emergency cause's two: named first, and "today".
        final breathing = run({_breathing}).outcome;
        expect(breathing.band, today);
        expect(bare(breathing.possibleCauseIds), [
          'dvt',
          'cellulitis',
          'sciatica',
        ]);
        // The exercise supports two causes and rules out the emergency one,
        // which no answer supports: it is not named.
        expect(bare(run({_activity}).outcome.possibleCauseIds), [
          'muscle_strain',
          'joint_injury',
          'cellulitis',
        ]);
        // The fever rules out the muscle strain and the poor circulation.
        expect(bare(run({_fever}).outcome.possibleCauseIds), [
          'cellulitis',
          'sciatica',
          'joint_injury',
        ]);
        // A cause an answer supports is named though another rules it out.
        expect(bare(run({_fever, _shooting}).outcome.possibleCauseIds), [
          'cellulitis',
          'sciatica',
          'joint_injury',
        ]);
      },
    );

    test('the names are the same at every floor (as an interview and as a '
        'full set)', () {
      for (final yes in everySet) {
        final names = bothWays(yes);
        for (final floor in UrgencyBand.values) {
          for (final MapEntry(key: way, value: o) in bothWays(
            yes,
            floor: floor,
          ).entries) {
            expect(
              o.possibleCauseIds,
              names[way]!.possibleCauseIds,
              reason: '$way, floor ${floor.json}, yes to $yes',
            );
          }
        }
      }
    });
  });

  group('The questions (point 4)', () {
    test('the interviews: all six are asked, once each and in table order, '
        'unless the emergency outcome ends the interview after the third', () {
      final all = [for (final q in recordedQuestions) gen(q)];
      var stopped = 0;
      final different = <String>{};
      for (final yes in everySet) {
        final ran = run(yes);
        different.add('${ran.answers}');
        if (yes.containsAll([_breathing, _swelling])) {
          stopped++;
          expect(ran.asked, all.take(3), reason: 'yes to $yes');
        } else {
          expect(ran.asked, all, reason: 'yes to $yes');
        }
      }
      // 16 sets end early and are 2 interviews, so the 64 answer sets are
      // 50 different interviews.
      expect(stopped, 16);
      expect(different, hasLength(50));
    });

    test('the full sets: with all six answers held no question is asked', () {
      for (final yes in everySet) {
        expect(
          step(t, floor: today, answers: recordedAnswers(t, yes)),
          isA<EngineOutcome>(),
          reason: 'yes to $yes',
        );
      }
    });
  });

  group('The warning signs (point 5)', () {
    test('every answer "No": all six causes, the more urgent band first, '
        'then table order', () {
      expect(
        signs(run({}).outcome),
        signsOf([
          'dvt',
          'cellulitis',
          'sciatica',
          'peripheral_artery_disease',
          'muscle_strain',
          'joint_injury',
        ]),
      );
    });

    test('a supported cause comes first, and a cause an answer rules out '
        'is left out', () {
      expect(
        signs(run({_shooting}).outcome),
        signsOf([
          'sciatica',
          'dvt',
          'cellulitis',
          'peripheral_artery_disease',
          'muscle_strain',
          'joint_injury',
        ]),
      );
      expect(
        signs(run({_breathing}).outcome),
        signsOf(['dvt', 'cellulitis', 'sciatica', 'peripheral_artery_disease']),
      );
      // Cellulitis has two rows here, the emergency cause one.
      expect(
        signs(run({_fever, _swelling}).outcome),
        signsOf([
          'cellulitis',
          'dvt',
          'sciatica',
          'peripheral_artery_disease',
          'joint_injury',
        ]),
      );
    });
  });

  group('The same answers, the same result (point 6, T4)', () {
    test('the interviews: each run twice asks the same questions and ends '
        'the same', () {
      for (final floor in UrgencyBand.values) {
        for (final yes in everySet) {
          final first = run(yes, floor: floor);
          final second = run(yes, floor: floor);
          expect(second.asked, first.asked);
          expect(
            describeStep(second.outcome),
            describeStep(first.outcome),
            reason: 'floor ${floor.json}, yes to $yes',
          );
        }
      }
    });

    test('the full sets: the order the answers are held in, and the screens '
        'counted as shown, change nothing', () {
      for (final yes in everySet) {
        final answers = recordedAnswers(t, yes);
        final reversed = {
          for (final e in answers.entries.toList().reversed) e.key: e.value,
        };
        expect(reversed.keys, isNot(orderedEquals(answers.keys)));
        final first = describeStep(step(t, floor: today, answers: answers));
        expect(
          describeStep(step(t, floor: today, answers: reversed, shown: 50)),
          first,
          reason: 'yes to $yes',
        );
      }
    });
  });
}
