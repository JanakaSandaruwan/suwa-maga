// The same table and answers give the same questions, band, names and signs
// (#197, point 6; T4): the last paragraph of the class doc of
// `GeneratedTableEvaluator`, "nothing kept between calls, so the same
// EngineInput always gives the same EngineStep". Made-up tables, not
// clinical content.

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/generated/generated_table_evaluator.dart';

import 'evaluator_tables.dart';

void main() {
  // A screening question, an emergency cause with two questions, a
  // must-not-miss cause an answer speaks against, and two everyday causes.
  final t = table(
    causes: [
      cause('strain', care),
      cause('infection', today, mustNotMiss: true),
      cause('clot', emergency),
      cause('nerve', soon),
    ],
    questions: [
      screening('chest_pain'),
      question('fall'),
      question('breathless'),
      question('swollen'),
      question('fever'),
    ],
    evidence: [
      row(
        'fall',
        'yes',
        supports: ['strain'],
        rulesOut: ['infection', 'nerve'],
      ),
      row('breathless', 'yes', supports: ['clot']),
      row('swollen', 'yes', supports: ['clot']),
      row('fever', 'yes', supports: ['infection']),
    ],
  );
  final states = everyState(t.questions).toList();

  group('The same input always gives the same step (T4)', () {
    test('the states checked hold questions, outcomes below emergency and '
        'emergency outcomes', () {
      final kinds = {
        for (final (answers, unsure) in states)
          switch (step(t, answers: answers, unsure: unsure)) {
            AskQuestion() => 'question',
            EngineOutcome(:final band) when band == emergency => 'emergency',
            EngineOutcome() => 'outcome',
            NotCovered() => 'not covered',
          },
      };
      expect(kinds, {'question', 'outcome', 'emergency'});
      expect(states, hasLength(1024));
    });

    test('nothing is kept between calls: one evaluator asked again, after '
        'every other state, gives each step it gave first', () {
      for (final floor in UrgencyBand.values) {
        final evaluator = GeneratedTableEvaluator(t, floor: floor);
        final first = [
          for (final (answers, unsure) in states)
            describeStep(
              evaluator.next(input(t, answers: answers, unsure: unsure)),
            ),
        ];
        // Backwards, so each call follows a different one than before.
        for (final (i, (answers, unsure)) in states.indexed.toList().reversed) {
          expect(
            describeStep(
              evaluator.next(input(t, answers: answers, unsure: unsure)),
            ),
            first[i],
            reason: 'floor ${floor.json}, $answers, unsure $unsure',
          );
        }
      }
    });

    test('a second evaluator made from the same table gives the same', () {
      final one = GeneratedTableEvaluator(t, floor: today);
      final other = GeneratedTableEvaluator(t, floor: today);
      for (final (answers, unsure) in states) {
        final i = input(t, answers: answers, unsure: unsure);
        expect(
          describeStep(other.next(i)),
          describeStep(one.next(i)),
          reason: '$answers, unsure $unsure',
        );
      }
    });

    test('the order the answers and the unsure questions are held in '
        'changes nothing', () {
      var reordered = 0;
      for (final (answers, unsure) in states) {
        final answersBackwards = {
          for (final e in answers.entries.toList().reversed) e.key: e.value,
        };
        final unsureBackwards = unsure.toList().reversed.toSet();
        if (answers.length > 1 || unsure.length > 1) reordered++;
        expect(
          describeStep(
            step(t, answers: answersBackwards, unsure: unsureBackwards),
          ),
          describeStep(step(t, answers: answers, unsure: unsure)),
          reason: '$answers, unsure $unsure',
        );
      }
      expect(reordered, greaterThan(500));
    });

    test('the number of screens counted as shown changes nothing', () {
      for (final (answers, unsure) in states) {
        final shownNone = describeStep(
          step(t, answers: answers, unsure: unsure),
        );
        for (final shown in [1, 5, 6, 50]) {
          expect(
            describeStep(
              step(t, answers: answers, unsure: unsure, shown: shown),
            ),
            shownNone,
            reason: '$answers, unsure $unsure, shown $shown',
          );
        }
      }
    });

    test('an interview run twice asks the same questions in the same order '
        'and ends with the same band, names and signs', () {
      // Each question answered yes, no or "I am not sure".
      final choices = <String?>['yes', 'no', null];
      for (var n = 0; n < 243; n++) {
        String? answer(Question q) =>
            choices[(n ~/ [1, 3, 9, 27, 81][t.questions.indexOf(q)]) % 3];
        final first = interview(t, floor: today, answer: answer);
        final second = interview(t, floor: today, answer: answer);
        expect(second.asked, first.asked, reason: 'interview $n');
        expect(second.outcome.band, first.outcome.band);
        expect(second.outcome.possibleCauseIds, first.outcome.possibleCauseIds);
        expect(signs(second.outcome), signs(first.outcome));
        expect(describeStep(second.outcome), describeStep(first.outcome));
      }
    });
  });
}
