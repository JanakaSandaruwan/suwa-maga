// Which question `GeneratedTableEvaluator` asks next, and when it stops
// (#197, point 4): the entries "Another presentation", "Who the causes apply
// to", "Screening questions first", "The next question" and "No question
// cap" of its class doc, and the constructor. Made-up tables, not clinical
// content.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/flow/generated_tree.dart';
import 'package:suwa_maga/generated/generated_table_evaluator.dart';

import 'evaluator_tables.dart';

void main() {
  group('Another presentation', () {
    final t = table(
      causes: [cause('strain', care), cause('nerve', soon)],
      questions: [question('fall')],
      evidence: [
        row('fall', 'no', rulesOut: ['strain', 'nerve']),
      ],
    );

    test('an input for another presentation id gives NotCovered', () {
      final evaluator = GeneratedTableEvaluator(t, floor: care);
      final other = EngineInput(
        presentationId: 'fever',
        answers: const {},
        ageBand: AgeBand.age18To64,
        sex: Sex.female,
        questionsShown: 0,
      );
      expect(evaluator.next(other), isA<NotCovered>());
      expect(evaluator.next(input(t)), isA<AskQuestion>());
    });

    test('that is the only NotCovered: every cause ruled out is an outcome '
        'at the floor, with no warning sign and no name', () {
      for (final floor in UrgencyBand.values) {
        final o = outcome(t, floor: floor, answers: {'fall': 'no'});
        expect(o.band, floor);
        expect(o.warningSigns, isEmpty);
        expect(o.possibleCauseIds, isEmpty);
      }
    });
  });

  group('Who the causes apply to', () {
    final t = table(
      causes: [
        cause('clot', emergency, sexes: {Sex.female}),
        cause('croup', today, ageBands: {AgeBand.under5}),
        cause('strain', care),
      ],
      questions: [
        question('breathless'),
        question('barking_cough'),
        question('fall'),
      ],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('barking_cough', 'yes', supports: ['croup']),
        row('fall', 'yes', supports: ['strain']),
      ],
    );

    test('a cause for the other sex or another age band is left out from '
        'the start: its question is not asked and its signs are not given', () {
      final man = interview(t, answer: (_) => 'yes', sex: Sex.male);
      expect(man.asked, ['fall']);
      expect(man.outcome.band, care);
      expect(signs(man.outcome), ['Sign strain']);
    });

    test('nor does an answer that supports it count', () {
      final o = outcome(
        t,
        sex: Sex.male,
        answers: {'breathless': 'yes', 'barking_cough': 'yes', 'fall': 'no'},
      );
      expect(o.band, care);
      expect(o.possibleCauseIds, isEmpty);
    });

    test('for the patient it applies to it counts', () {
      final woman = interview(t, answer: (_) => 'yes');
      expect(woman.asked, ['breathless']);
      expect(woman.outcome.band, emergency);

      final boy = interview(
        t,
        answer: (_) => 'yes',
        ageBand: AgeBand.under5,
        sex: Sex.male,
      );
      expect(boy.asked, ['barking_cough', 'fall']);
      expect(boy.outcome.band, today);
      expect(signs(boy.outcome), ['Sign croup', 'Sign strain']);
    });
  });

  group('Screening questions first (rule 1 of #169)', () {
    // The screening questions stand after a question of the table here. A
    // converted table has them first; the rule does not rely on that.
    final t = table(
      causes: [cause('clot', emergency), cause('strain', care)],
      questions: [
        question('breathless'),
        screening('chest_pain'),
        screening('fits'),
        question('fall'),
      ],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('fall', 'yes', supports: ['strain']),
      ],
    );

    test('every ask_first question, in table order, before any question of '
        'the table', () {
      expect(interview(t).asked, ['chest_pain', 'fits', 'breathless', 'fall']);
    });

    test('also when the answers held already give the emergency outcome', () {
      // "Yes" to the only question about the clot, taken from typed words
      // before any screen was shown.
      const typed = {'breathless': 'yes'};
      expect(asked(step(t, answers: typed)), 'chest_pain');
      expect(asked(step(t, answers: {...typed, 'chest_pain': 'no'})), 'fits');
      final done = step(
        t,
        answers: {...typed, 'chest_pain': 'no', 'fits': 'no'},
      );
      expect(outcomeOf(done).band, emergency);
    });

    test('a screening question answered or unsure is not asked again', () {
      expect(asked(step(t, answers: {'chest_pain': 'yes'})), 'fits');
      expect(asked(step(t, unsure: {'chest_pain'})), 'fits');
      expect(asked(step(t, unsure: {'chest_pain', 'fits'})), 'breathless');
    });

    test('a screening question the table has no row for is still asked', () {
      // Neither screening question is in any evidence row.
      expect(
        t.evidence.expand((row) => row.when.keys),
        isNot(anyOf(contains('chest_pain'), contains('fits'))),
      );
      expect(interview(t).asked.take(2), ['chest_pain', 'fits']);
    });

    group('ask_if is followed', () {
      // "bleeding" is asked only after three days of fever or more.
      final gated = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [
          screening('bleeding', askIf: {'fever_days': '3_plus'}),
          screening('fever_days', answers: ['under_3', '3_plus']),
          screening('fits'),
          question('fall'),
        ],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
        ],
      );

      test('the question it waits on is asked first, though it stands '
          'later in the table', () {
        expect(asked(step(gated)), 'fever_days');
      });

      test('asked once its ask_if holds', () {
        expect(
          asked(step(gated, answers: {'fever_days': '3_plus'})),
          'bleeding',
        );
        expect(interview(gated, answer: (q) => q.answers.last.id).asked, [
          'fever_days',
          'bleeding',
          'fits',
          'fall',
        ]);
      });

      test('never asked when the gate is answered otherwise or unsure', () {
        expect(asked(step(gated, answers: {'fever_days': 'under_3'})), 'fits');
        expect(asked(step(gated, unsure: {'fever_days'})), 'fits');
        expect(interview(gated, answer: (q) => q.answers.first.id).asked, [
          'fever_days',
          'fits',
          'fall',
        ]);
      });

      test('a question that waits on two: once one gate is unsure or '
          'answered otherwise, the other is not brought forward for it', () {
        // "bleeding" waits on the fever and on its length. "fits" stands
        // between it and the second of those.
        final twoGates = table(
          causes: [cause('strain', care), cause('nerve', soon)],
          questions: [
            screening('fever'),
            screening(
              'bleeding',
              askIf: {'fever': 'yes', 'fever_days': '3_plus'},
            ),
            screening('fits'),
            screening('fever_days', answers: ['under_3', '3_plus']),
            question('fall'),
          ],
          evidence: [
            row('fall', 'yes', supports: ['strain']),
          ],
        );
        // With a fever, the length is asked before "fits", for "bleeding".
        expect(asked(step(twoGates, answers: {'fever': 'yes'})), 'fever_days');
        expect(
          asked(
            step(twoGates, answers: {'fever': 'yes', 'fever_days': '3_plus'}),
          ),
          'bleeding',
        );
        // Without one, or not sure of it, "bleeding" can never be asked, and
        // the length keeps its own place after "fits".
        expect(asked(step(twoGates, answers: {'fever': 'no'})), 'fits');
        expect(asked(step(twoGates, unsure: {'fever'})), 'fits');
        expect(
          interview(
            twoGates,
            answer: (q) => q.id == 'fever' ? null : q.answers.first.id,
          ).asked,
          ['fever', 'fits', 'fever_days', 'fall'],
        );
      });
    });

    group('as the reviewed engine asks them', () {
      // The evaluator's screening code is a copy of the reviewed engine's,
      // which is private there. This holds the two together: on one table,
      // in every state of its screening questions, both engines ask the same
      // screening question, or neither asks one.
      void sameScreening(
        Presentation table,
        Iterable<(Map<String, String>, Set<String>)> states,
      ) {
        final reviewed = TableDifferentialEngine(
          ContentBundle(
            contentVersion: 'test',
            redFlags: const RedFlags(reviewedBy: 'Nobody', rules: []),
            presentations: [table],
            notCovered: NotCoveredContent(
              reviewedBy: 'Nobody',
              band: soon,
              service: 'opd',
              warningSigns: [text('A not-covered sign')],
            ),
          ),
        );
        final evaluator = GeneratedTableEvaluator(table, floor: care);
        final screeningIds = {
          for (final q in table.questions)
            if (q.askFirst) q.id,
        };
        String? screeningAsked(EngineStep s) =>
            s is AskQuestion && screeningIds.contains(s.questionId)
            ? s.questionId
            : null;
        var seen = 0;
        var asking = 0;
        for (final (answers, unsure) in states) {
          final i = input(table, answers: answers, unsure: unsure);
          final theirs = screeningAsked(reviewed.next(i));
          final ours = screeningAsked(evaluator.next(i));
          expect(ours, theirs, reason: '$answers, unsure $unsure');
          seen++;
          if (theirs != null) asking++;
        }
        // The comparison saw both kinds of state.
        expect(asking, greaterThan(0));
        expect(seen, greaterThan(asking));
      }

      test('a made-up set with gates: one that waits on two questions with '
          'another question between them, a chain of three, and a gate '
          'listed after its question', () {
        final gates = table(
          causes: [cause('strain', care), cause('nerve', soon)],
          questions: [
            screening('late', askIf: {'last': 'yes'}),
            screening('first'),
            screening('second', askIf: {'first': 'yes'}),
            screening('third', askIf: {'second': 'yes'}),
            screening('both', askIf: {'first': 'no', 'days': '3_plus'}),
            screening('between'),
            screening('days', answers: ['under_3', '3_plus']),
            screening('last'),
            question('fall'),
          ],
          evidence: [
            row('fall', 'yes', supports: ['strain']),
          ],
        );
        final screeningQuestions = [
          for (final q in gates.questions)
            if (q.askFirst) q,
        ];
        // 4 to the power 8 states: each question unanswered, unsure, or
        // given one of its two answers.
        sameScreening(gates, everyState(screeningQuestions));
      });

      test(
        'the ten screening questions of the built bundle, in every state a '
        'button interview can reach',
        skip: File('assets/content.json').existsSync()
            ? false
            : 'app/assets/content.json is not built: run tools/bundle',
        () {
          final content = ContentBundle.fromJson(
            jsonDecode(File('assets/content.json').readAsStringSync())
                as Map<String, Object?>,
          );
          final reviewedQuestions = reviewedScreening(content);
          expect(reviewedQuestions, isNotEmpty);
          final real = table(
            causes: [cause('strain', care), cause('nerve', soon)],
            questions: [...reviewedQuestions, question('fall')],
            evidence: [
              row('fall', 'yes', supports: ['strain']),
            ],
          );
          // Walk the interviews: the question asked gets each of its answers
          // and "I am not sure" in turn.
          Iterable<(Map<String, String>, Set<String>)> reachable(
            Map<String, String> answers,
            Set<String> unsure,
          ) sync* {
            yield (answers, unsure);
            final next = step(real, answers: answers, unsure: unsure);
            if (next is! AskQuestion) return;
            final q = real.question(next.questionId)!;
            if (!q.askFirst) return;
            yield* reachable(answers, {...unsure, q.id});
            for (final a in q.answers) {
              yield* reachable({...answers, q.id: a.id}, unsure);
            }
          }

          sameScreening(real, reachable(const {}, const {}));
        },
      );
    });
  });

  group('The next question (rule 2 of #169)', () {
    // The rows stand in another order than the questions. "fall" has one
    // row, which only rules a cause out. "weather" has no row.
    final t = table(
      causes: [
        cause('clot', emergency),
        cause('nerve', soon),
        cause('strain', care),
      ],
      questions: [
        question('fall'),
        question('weather'),
        question('tingling'),
        question('sore_to_press'),
        question('breathless'),
      ],
      evidence: [
        row('breathless', 'yes', supports: ['clot']),
        row('sore_to_press', 'yes', supports: ['strain']),
        row('tingling', 'yes', supports: ['nerve']),
        row('fall', 'no', rulesOut: ['strain']),
      ],
    );

    test('the first in table order that has a row naming a cause still '
        'possible, in supports or in rules_out', () {
      expect(interview(t, answer: (q) => q.id == 'fall' ? 'yes' : 'no').asked, [
        'fall',
        'tingling',
        'sore_to_press',
        'breathless',
      ]);
    });

    test('a question with no row is never asked', () {
      for (final first in ['yes', 'no']) {
        expect(
          interview(t, answer: (q) => q.id == 'fall' ? first : 'no').asked,
          isNot(contains('weather')),
        );
      }
    });

    test('a question whose rows name only causes that are ruled out is '
        'not asked', () {
      // "No" to the fall rules out the strain, the only cause the row of
      // "sore_to_press" names.
      expect(interview(t).asked, ['fall', 'tingling', 'breathless']);
    });

    test('a question answered before it was asked, or unsure, is skipped', () {
      expect(asked(step(t, answers: {'fall': 'yes'})), 'tingling');
      expect(
        asked(step(t, answers: {'fall': 'yes', 'tingling': 'no'})),
        'sore_to_press',
      );
      expect(
        asked(step(t, answers: {'fall': 'yes'}, unsure: {'tingling'})),
        'sore_to_press',
      );
    });

    test('with no such question, stop', () {
      final done = step(
        t,
        answers: {
          'fall': 'yes',
          'tingling': 'no',
          'sore_to_press': 'no',
          'breathless': 'no',
        },
      );
      expect(done, isA<EngineOutcome>());
      // Also with nothing answered, when no row names a possible cause.
      final noRows = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('weather')],
      );
      expect(step(noRows), isA<EngineOutcome>());
    });

    test('a row counts for a question only when its "when" gives one of '
        'the question\'s answers', () {
      final offBank = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall')],
        evidence: [
          row('fall', 'maybe', supports: ['strain']),
        ],
      );
      expect(step(offBank), isA<EngineOutcome>());
    });

    group('a row on two answers counts for a question only while it could '
        'still hold', () {
      final pairs = table(
        causes: [cause('nerve', soon), cause('strain', care)],
        questions: [question('fall'), question('tingling')],
        evidence: [
          rowWhen({'fall': 'no', 'tingling': 'yes'}, supports: ['nerve']),
        ],
      );

      test('asked while its other pair is unanswered or holds', () {
        expect(asked(step(pairs)), 'fall');
        expect(asked(step(pairs, answers: {'fall': 'no'})), 'tingling');
      });

      test('not asked once its other pair is answered otherwise', () {
        expect(step(pairs, answers: {'fall': 'yes'}), isA<EngineOutcome>());
      });

      test('not asked once its other pair is unsure', () {
        expect(step(pairs, unsure: {'fall'}), isA<EngineOutcome>());
      });
    });
  });

  group('No question cap (rule 4 of #169, as changed after the review of '
      '#177)', () {
    final t = table(
      cap: 1,
      causes: [cause('clot', emergency), cause('strain', care)],
      questions: [
        screening('chest_pain'),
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

    test('every question is asked though the table\'s cap is one', () {
      expect(t.questionCap, 1);
      expect(interview(t).asked, [
        'chest_pain',
        'breathless',
        'swollen',
        'fall',
      ]);
    });

    test('questionsShown changes no step, and no outcome is capped', () {
      var outcomes = 0;
      for (final (answers, unsure) in everyState(t.questions)) {
        final s = step(t, answers: answers, unsure: unsure);
        for (final shown in [1, 4, 50, 1000]) {
          expect(
            describeStep(
              step(t, answers: answers, unsure: unsure, shown: shown),
            ),
            describeStep(s),
            reason: '$answers, unsure $unsure, shown $shown',
          );
        }
        if (s is EngineOutcome) {
          outcomes++;
          expect(s.capped, isFalse, reason: '$answers, unsure $unsure');
        }
      }
      expect(outcomes, greaterThan(0));
    });

    test('an interview asks no question twice and ends, whatever the '
        'answers', () {
      // Each question answered yes, no or "I am not sure": 3 to the power 4
      // interviews. `interview` fails on a question asked a second time.
      final choices = <String?>['yes', 'no', null];
      var interviews = 0;
      for (var n = 0; n < 81; n++) {
        final run = interview(
          t,
          answer: (q) {
            final place = t.questions.indexOf(q);
            return choices[(n ~/ [1, 3, 9, 27][place]) % 3];
          },
        );
        interviews++;
        expect(run.asked.toSet(), hasLength(run.asked.length));
        expect(run.asked.length, lessThanOrEqualTo(t.questions.length));
      }
      expect(interviews, 81);
    });
  });

  group('The outcome: service and likely test (rule 7 of #169)', () {
    test('the service is the one the table\'s causes share, and there is no '
        'likely test, also when a cause names one', () {
      final t = table(
        causes: [
          cause('strain', care, service: 'clinic', test: 'An X-ray'),
          cause('nerve', soon, service: 'clinic'),
        ],
        questions: [question('fall')],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
        ],
      );
      for (final fall in ['yes', 'no']) {
        final o = outcome(t, answers: {'fall': fall});
        expect(o.service, 'clinic');
        expect(o.likelyTest, isNull);
      }
    });
  });

  group('A row with an empty "when"', () {
    test('holds for every patient: it supports and rules out before any '
        'answer', () {
      final t = table(
        causes: [
          cause('infection', today),
          cause('nerve', soon),
          cause('strain', care),
        ],
        questions: [],
        evidence: [
          rowWhen({}, supports: ['infection'], rulesOut: ['nerve']),
        ],
      );
      final o = outcome(t);
      expect(o.band, today);
      expect(signs(o), ['Sign infection', 'Sign strain']);
      expect(o.possibleCauseIds, ['infection', 'strain']);
    });
  });

  group('The constructor refuses a table it cannot run', () {
    test('a table with no cause', () {
      final none = table(causes: [], questions: [question('fall')]);
      expect(
        () => GeneratedTableEvaluator(none, floor: care),
        throwsArgumentError,
      );
    });

    test('a table whose causes name more than one service', () {
      final two = table(
        causes: [
          cause('strain', care, service: 'opd'),
          cause('clot', emergency, service: 'etu'),
        ],
        questions: [question('fall')],
      );
      expect(
        () => GeneratedTableEvaluator(two, floor: care),
        throwsArgumentError,
      );
    });

    test('a question that is not a screening question and has ask_if', () {
      final gatedQuestion = Question(
        id: 'tingling',
        text: text('Question tingling?'),
        label: text('Short tingling'),
        answers: [
          AnswerOption(id: 'yes', label: text('Answer yes')),
          AnswerOption(id: 'no', label: text('Answer no')),
        ],
        askIf: const {'fall': 'yes'},
      );
      final waits = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [question('fall'), gatedQuestion],
      );
      expect(
        () => GeneratedTableEvaluator(waits, floor: care),
        throwsArgumentError,
      );
    });

    test('a screening question with ask_if is taken', () {
      final screened = table(
        causes: [cause('strain', care), cause('nerve', soon)],
        questions: [
          screening('fever_days', answers: ['under_3', '3_plus']),
          screening('bleeding', askIf: {'fever_days': '3_plus'}),
        ],
      );
      expect(GeneratedTableEvaluator(screened, floor: care).table, screened);
    });
  });
}
