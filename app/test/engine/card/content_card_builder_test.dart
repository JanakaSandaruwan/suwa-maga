import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

import '../../fakes/fakes.dart';
import '../differential/table_fixtures.dart';

Presentation presentation({bool showPossibleCauses = true}) => table(
  showPossibleCauses: showPossibleCauses,
  causes: [
    cause('a', band: UrgencyBand.seeDoctorToday, mustNotMiss: true),
    cause('b', band: UrgencyBand.seeDoctorSoon),
    cause('c', band: UrgencyBand.selfCare),
    cause('d', band: UrgencyBand.selfCare),
  ],
  questions: [
    question('q1'),
    question('q2', answers: ['short', 'long']),
    question('q3'),
  ],
);

final directory = [
  facility('opd_1', ['opd']),
  facility('etu_1', ['etu']),
  facility('both', ['opd', 'etu']),
  facility('clinic_1', ['clinic']),
];

EngineOutcome result({
  UrgencyBand band = UrgencyBand.seeDoctorToday,
  String service = 'opd',
  List<String> signs = const ['Sign a', 'Sign b'],
  List<String> possibleCauseIds = const ['a', 'b'],
  bool capped = false,
}) => EngineOutcome(
  band: band,
  service: service,
  likelyTest: text('Test a'),
  warningSigns: [for (final s in signs) text(s)],
  possibleCauseIds: possibleCauseIds,
  capped: capped,
);

void main() {
  final p = presentation();
  final content = bundle([p], directory: directory);
  final cards = ContentCardBuilder(content);

  OutcomeCard outcome({
    Presentation? on,
    EngineOutcome? from,
    Map<String, String> answers = const {},
  }) => cards.outcome(
    presentation: on ?? p,
    result: from ?? result(),
    answers: answers,
  );

  group('outcome card', () {
    test('carries urgency, where to go, what to bring, the likely test and '
        'warning signs (D2, D4)', () {
      final card = outcome();
      expect(card.band, UrgencyBand.seeDoctorToday);
      expect(card.service, 'opd');
      expect(card.facilities.map((f) => f.id), ['opd_1', 'both']);
      expect(en(card.facilities.map((f) => f.bring)), [
        'Bring opd_1',
        'Bring both',
      ]);
      expect(card.likelyTest?.en, 'Test a');
      expect(en(card.warningSigns), ['Sign a', 'Sign b']);
      expect(card.notCovered, isFalse);
      expect(card.capped, isFalse);
    });

    test('says when the question cap ended the interview (C11)', () {
      expect(outcome(from: result(capped: true)).capped, isTrue);
    });

    test('facility details are directory rows, never made up (D5)', () {
      final card = outcome(from: result(service: 'clinic'));
      expect(card.facilities, hasLength(1));
      expect(card.facilities.single, same(directory.last));
      expect(outcome(from: result(service: 'nowhere')).facilities, isEmpty);
    });

    test('always has warning signs (D6)', () {
      final card = outcome(from: result(signs: []));
      expect(en(card.warningSigns), ['Not-covered sign']);
    });

    test('the summary is what the patient said, in file order, symptoms only '
        '(D7)', () {
      final card = outcome(
        answers: {'q3': 'yes', 'q1': 'no', 'unknown': 'yes', 'q2': 'bogus'},
      );
      expect(
        [for (final l in card.summary) '${l.question.en}: ${l.answer.en}'],
        ['Short q1: Answer q1 no', 'Short q3: Answer q3 yes'],
      );
      final said = [
        for (final l in card.summary) ...[l.question, l.answer],
      ];
      for (final d in p.differentials) {
        expect(said, isNot(contains(d.label)));
      }
    });

    group('possible causes (D9)', () {
      test('are left out unless the presentation switches them on', () {
        final off = presentation(showPossibleCauses: false);
        expect(outcome(on: off).possibleCauses, isEmpty);
      });

      test('are the labels of the engine\'s causes, in the engine order', () {
        final card = outcome(from: result(possibleCauseIds: ['b', 'a']));
        expect(en(card.possibleCauses), ['Label b', 'Label a']);
        // The content's own text in every language, nothing made here.
        expect(card.possibleCauses, [
          p.differential('b')!.label,
          p.differential('a')!.label,
        ]);
      });

      test('are at most three', () {
        final card = outcome(
          from: result(possibleCauseIds: ['a', 'b', 'c', 'd']),
        );
        expect(en(card.possibleCauses), ['Label a', 'Label b', 'Label c']);
      });

      test('never one name alone', () {
        for (final ids in [
          ['a'],
          ['a', 'unknown'],
          ['a', 'a'],
        ]) {
          expect(
            outcome(from: result(possibleCauseIds: ids)).possibleCauses,
            isEmpty,
            reason: '$ids',
          );
        }
      });

      test('never in the emergency band', () {
        final card = outcome(from: result(band: UrgencyBand.emergency));
        expect(card.band, UrgencyBand.emergency);
        expect(card.possibleCauses, isEmpty);
        for (final band in UrgencyBand.values.skip(1)) {
          expect(
            outcome(from: result(band: band)).possibleCauses,
            hasLength(2),
          );
        }
      });

      group('where causes of one disease share a name', () {
        // a and b are one disease; c and d have names of their own.
        final shared = table(
          showPossibleCauses: true,
          causes: [
            cause('a', name: 'Flu', band: UrgencyBand.seeDoctorToday),
            cause('b', name: 'Flu', band: UrgencyBand.seeDoctorSoon),
            cause('c', band: UrgencyBand.selfCare),
            cause('d', band: UrgencyBand.selfCare),
          ],
          questions: [question('q1')],
        );

        test('a name shows once, whichever of its causes the engine gave', () {
          for (final ids in [
            ['a', 'c'],
            ['b', 'c'],
            ['a', 'b', 'c'],
            ['a', 'c', 'b'],
          ]) {
            final card = outcome(
              on: shared,
              from: result(possibleCauseIds: ids),
            );
            expect(en(card.possibleCauses), ['Flu', 'Label c'], reason: '$ids');
          }
        });

        test('two causes of one disease are one name, so none shows', () {
          final card = outcome(
            on: shared,
            from: result(possibleCauseIds: ['a', 'b']),
          );
          expect(card.possibleCauses, isEmpty);
        });

        test('a fourth cause shows when two of the first three are one '
            'disease, and never more than three names', () {
          final card = outcome(
            on: shared,
            from: result(possibleCauseIds: ['a', 'b', 'c', 'd']),
          );
          expect(en(card.possibleCauses), ['Flu', 'Label c', 'Label d']);
        });
      });

      group('other common causes', () {
        Presentation withOthers(
          List<String> others, {
          bool showPossibleCauses = true,
        }) => table(
          showPossibleCauses: showPossibleCauses,
          causes: p.differentials,
          questions: p.questions,
          otherCommonCauses: others,
        );
        final one = withOthers(['Allergy']);
        final two = withOthers(['Allergy', 'Smoke']);

        test('come after the causes\' names, to three names in all', () {
          List<String> names(Presentation on, List<String> ids) => en(
            outcome(
              on: on,
              from: result(possibleCauseIds: ids),
            ).possibleCauses,
          );
          expect(names(one, ['a']), ['Label a', 'Allergy']);
          expect(names(two, ['a']), ['Label a', 'Allergy', 'Smoke']);
          expect(names(one, ['b', 'a']), ['Label b', 'Label a', 'Allergy']);
          expect(names(two, ['b', 'a']), ['Label b', 'Label a', 'Allergy']);
          expect(names(two, ['a', 'b', 'c']), [
            'Label a',
            'Label b',
            'Label c',
          ]);
          expect(names(two, ['a', 'b', 'c', 'd']), [
            'Label a',
            'Label b',
            'Label c',
          ]);
        });

        test('are the content\'s own text in every language', () {
          final card = outcome(
            on: one,
            from: result(possibleCauseIds: ['a']),
          );
          expect(card.possibleCauses.last, one.otherCommonCauses.single);
          expect(card.possibleCauses.last.si, '[si] Allergy');
          expect(card.possibleCauses.last.ta, '[ta] Allergy');
        });

        test('never show without a cause from the table', () {
          for (final ids in [
            <String>[],
            ['unknown'],
          ]) {
            expect(
              outcome(
                on: two,
                from: result(possibleCauseIds: ids),
              ).possibleCauses,
              isEmpty,
              reason: '$ids',
            );
          }
        });

        test('never show with the switch off', () {
          final off = withOthers([
            'Allergy',
            'Smoke',
          ], showPossibleCauses: false);
          for (final ids in [
            ['a'],
            ['a', 'b'],
          ]) {
            expect(
              outcome(
                on: off,
                from: result(possibleCauseIds: ids),
              ).possibleCauses,
              isEmpty,
            );
          }
        });

        test('never show in the emergency band or on the not-covered card', () {
          expect(
            outcome(
              on: two,
              from: result(band: UrgencyBand.emergency),
            ).possibleCauses,
            isEmpty,
          );
          expect(
            outcome(
              on: two,
              from: result(
                band: UrgencyBand.emergency,
                possibleCauseIds: ['a'],
              ),
            ).possibleCauses,
            isEmpty,
          );
          expect(cards.notCovered(presentation: two).possibleCauses, isEmpty);
        });

        test('one that has the name of the only cause adds no second name', () {
          // The bundler refuses such content; the card still shows no single
          // name.
          final same = withOthers(['Label a']);
          expect(
            outcome(
              on: same,
              from: result(possibleCauseIds: ['a']),
            ).possibleCauses,
            isEmpty,
          );
          expect(
            en(
              outcome(
                on: same,
                from: result(possibleCauseIds: ['a', 'b']),
              ).possibleCauses,
            ),
            ['Label a', 'Label b'],
          );
        });

        test('taking them away leaves the causes\' names, and nothing else '
            'on the card changes', () {
          List<String> rest(OutcomeCard card) => [
            for (final line in describeCard(card))
              if (!line.startsWith('possible ')) line,
          ];
          for (final ids in [
            <String>[],
            ['a'],
            ['a', 'b'],
            ['a', 'b', 'c'],
          ]) {
            const answers = {'q1': 'yes', 'q2': 'long'};
            final from = result(possibleCauseIds: ids);
            final with2 = outcome(on: two, from: from, answers: answers);
            final without = outcome(on: p, from: from, answers: answers);
            expect(rest(with2), rest(without), reason: '$ids');
            expect(
              en(without.possibleCauses),
              ids.length < 2 ? isEmpty : [for (final id in ids) 'Label $id'],
              reason: '$ids',
            );
          }
        });
      });
    });
  });

  group('not-covered card (C10, D1)', () {
    test('comes from the not-covered content, with its warning signs', () {
      final card = cards.notCovered(presentation: p, answers: {'q1': 'yes'});
      expect(card.notCovered, isTrue);
      expect(card.band, UrgencyBand.seeDoctorSoon);
      expect(card.service, 'opd');
      expect(card.facilities.map((f) => f.id), ['opd_1', 'both']);
      expect(card.likelyTest?.en, 'Not-covered test');
      expect(en(card.warningSigns), ['Not-covered sign']);
      expect(card.capped, isFalse);
    });

    test('never shows possible causes, even with the switch on (D9)', () {
      expect(p.showPossibleCauses, isTrue);
      expect(cards.notCovered(presentation: p).possibleCauses, isEmpty);
      expect(cards.notCovered().possibleCauses, isEmpty);
    });

    test('summarises the answers, with or without a presentation (D7)', () {
      const answers = {'q2': 'long', 'other': 'yes'};
      for (final card in [
        cards.notCovered(presentation: p, answers: answers),
        cards.notCovered(answers: answers),
      ]) {
        expect(
          [for (final l in card.summary) '${l.question.en}: ${l.answer.en}'],
          ['Short q2: Answer q2 long'],
        );
      }
      expect(cards.notCovered().summary, isEmpty);
    });

    test('content with no not-covered warning signs gives no card without '
        'them (D6), and the emergency card still builds (E2)', () {
      final bare = ContentCardBuilder(
        bundle([p], directory: directory, notCoveredSigns: []),
      );
      expect(bare.notCovered, throwsStateError);
      expect(
        () => bare.outcome(
          presentation: p,
          result: result(signs: []),
          answers: const {},
        ),
        throwsStateError,
      );
      expect(
        en(
          bare
              .outcome(presentation: p, result: result(), answers: const {})
              .warningSigns,
        ),
        ['Sign a', 'Sign b'],
      );
      final emergency = bare.emergency(null);
      expect(emergency.facilities.map((f) => f.id), ['etu_1', 'both']);
    });
  });

  group('emergency card (R2, E2)', () {
    final rule = sampleContent().redFlags.rules.first;

    test('gives the red flag reason and the emergency units (D5)', () {
      final card = cards.emergency(rule);
      expect(card.reason, rule.reason);
      expect(card.facilities.map((f) => f.id), ['etu_1', 'both']);
      expect(card.facilities.first, same(directory[1]));
    });

    test('has no reason when the patient opened it', () {
      expect(cards.emergency(null).reason, isNull);
    });

    test('uses the emergency service type it is given', () {
      final custom = ContentCardBuilder(content, emergencyService: 'clinic');
      expect(custom.emergency(null).facilities.map((f) => f.id), ['clinic_1']);
    });
  });

  test('the same inputs give the same card (T4)', () {
    const answers = {'q1': 'yes', 'q2': 'short'};
    final reversed = Map.fromEntries(answers.entries.toList().reversed);
    final again = ContentCardBuilder(bundle([p], directory: directory));
    expect(
      describeCard(outcome(answers: reversed)),
      describeCard(outcome(answers: answers)),
    );
    expect(
      describeCard(
        again.outcome(presentation: p, result: result(), answers: answers),
      ),
      describeCard(outcome(answers: answers)),
    );
  });

  group('with the engine, on the sample bundle', () {
    final sample = sampleContent();
    final fever = sample.presentation('sample_fever')!;
    final engine = TableDifferentialEngine(sample);
    final sampleCards = ContentCardBuilder(sample);
    const answers = {
      'q_screen_bleeding': 'no',
      'q_days': '3_plus',
      'q_rash': 'no',
    };
    final step = engine.next(
      const EngineInput(
        presentationId: 'sample_fever',
        answers: answers,
        ageBand: AgeBand.age18To64,
        sex: Sex.female,
        questionsShown: 3,
      ),
    ) as EngineOutcome;

    test('the switch is off, so two causes left still show none (D9)', () {
      expect(step.possibleCauseIds, hasLength(2));
      final card = sampleCards.outcome(
        presentation: fever,
        result: step,
        answers: answers,
      );
      expect(card.possibleCauses, isEmpty);
      expect(card.band, UrgencyBand.seeDoctorToday);
      expect(card.facilities.map((f) => f.id), ['sample_opd']);
      expect(en(card.warningSigns), ['Sample warning A', 'Sample warning B']);
      expect(card.summary, hasLength(3));
    });
  });
}
