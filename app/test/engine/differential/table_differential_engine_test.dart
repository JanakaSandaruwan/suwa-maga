import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

import '../../fakes/fakes.dart';
import 'table_fixtures.dart';

const emergency = UrgencyBand.emergency;
const today = UrgencyBand.seeDoctorToday;
const soon = UrgencyBand.seeDoctorSoon;
const care = UrgencyBand.selfCare;

void main() {
  group('rule 1: start from the causes that apply', () {
    final p = table(
      causes: [
        cause('a', band: soon),
        cause('child', band: today, ageBands: {AgeBand.under5}),
        cause('woman', band: soon, service: 'gyn', sexes: {Sex.female}),
      ],
      questions: [],
    );

    test('leaves out a cause for another age band', () {
      final adult = outcomeOf(step(p, sex: Sex.male));
      expect(adult.band, soon);
      expect(en(adult.warningSigns), ['Sign a']);

      final child = outcomeOf(step(p, ageBand: AgeBand.under5, sex: Sex.male));
      expect(child.band, today);
      expect(en(child.warningSigns), ['Sign a', 'Sign child']);
    });

    test('leaves out a cause for the other sex', () {
      expect(en(outcomeOf(step(p, sex: Sex.male)).warningSigns), ['Sign a']);
      expect(en(outcomeOf(step(p, sex: Sex.female)).warningSigns), [
        'Sign a',
        'Sign woman',
      ]);
    });

    test('a cause with no applies_to applies to everyone', () {
      for (final band in AgeBand.values) {
        for (final sex in Sex.values) {
          expect(
            en(outcomeOf(step(p, ageBand: band, sex: sex)).warningSigns),
            contains('Sign a'),
          );
        }
      }
    });

    test('gives NotCovered when no cause applies', () {
      final children = table(
        causes: [
          cause('child', ageBands: {AgeBand.under5}),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['child']),
        ],
      );
      expect(step(children, ageBand: AgeBand.age65Plus), isA<NotCovered>());
    });
  });

  group('rule 2: evidence', () {
    final p = table(
      causes: [
        cause('a', band: today),
        cause('b', band: soon),
      ],
      questions: [question('q1'), question('q2')],
      evidence: [
        row({'q1': 'yes', 'q2': 'yes'}, rulesOut: ['a']),
      ],
    );

    test('a row whose when holds drops the causes it rules out', () {
      final o = outcomeOf(step(p, answers: {'q1': 'yes', 'q2': 'yes'}));
      expect(o.band, soon);
      expect(en(o.warningSigns), ['Sign b']);
    });

    test('a row holds only when every pair holds', () {
      final o = outcomeOf(step(p, answers: {'q1': 'yes', 'q2': 'no'}));
      expect(o.band, today);
      expect(en(o.warningSigns), ['Sign a', 'Sign b']);
    });

    test('points never change the band', () {
      final pointy = table(
        causes: [
          cause('self', band: care, service: 'home'),
          cause('doc', band: soon, service: 'opd'),
        ],
        questions: [question('q1'), question('q2'), question('q3')],
        evidence: [
          for (final q in ['q1', 'q2', 'q3'])
            row({q: 'yes'}, supports: ['self']),
        ],
      );
      final o = outcomeOf(
        step(pointy, answers: {'q1': 'yes', 'q2': 'yes', 'q3': 'yes'}),
      );
      expect(o.band, soon);
      expect(o.service, 'opd');
      expect(en(o.warningSigns), ['Sign self', 'Sign doc']);
    });

    test('a point never brings back a cause a row ruled out', () {
      for (final supportFirst in [true, false]) {
        final rows = [
          row({'q1': 'yes'}, rulesOut: ['a']),
          row({'q2': 'yes'}, supports: ['a']),
        ];
        final mixed = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [question('q1'), question('q2')],
          evidence: supportFirst ? rows.reversed.toList() : rows,
        );
        final o = outcomeOf(step(mixed, answers: {'q1': 'yes', 'q2': 'yes'}));
        expect(o.band, soon, reason: 'support first: $supportFirst');
        expect(en(o.warningSigns), ['Sign b']);
      }
    });

    test('an answer to an unsure question gives no evidence', () {
      final o = outcomeOf(
        step(p, answers: {'q1': 'yes', 'q2': 'yes'}, unsure: {'q2'}),
      );
      expect(o.band, today);
      expect(en(o.warningSigns), contains('Sign a'));
    });

    test('answers outside the bank give no evidence and do not count as '
        'answered', () {
      final single = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(single, answers: {'q1': 'maybe'})), 'q1');
      expect(asked(step(single, answers: {'other': 'yes'})), 'q1');
    });
  });

  group('rule 3: screening questions first', () {
    final splitter = question('q_split');
    final p = table(
      causes: [
        cause('a', band: today),
        cause('b', band: soon),
      ],
      questions: [
        splitter,
        question('s1', askFirst: true),
        question('s2', askFirst: true),
      ],
      evidence: [
        row({'q_split': 'yes'}, rulesOut: ['a']),
        row({'q_split': 'no'}, rulesOut: ['b']),
        row({'s1': 'yes'}, rulesOut: ['a', 'b']),
      ],
      cap: 3,
    );

    test('come before any other question, in file order', () {
      expect(asked(step(p)), 's1');
      expect(asked(step(p, answers: {'s1': 'no'}, shown: 1)), 's2');
      expect(
        asked(step(p, answers: {'s1': 'no', 's2': 'no'}, shown: 2)),
        'q_split',
      );
    });

    test('are skipped once answered, by tap or by extraction', () {
      expect(asked(step(p, answers: {'s2': 'yes'})), 's1');
      expect(asked(step(p, answers: {'s1': 'no', 's2': 'yes'})), 'q_split');
    });

    test('are asked even when every cause is already ruled out', () {
      expect(
        asked(step(p, answers: {'q_split': 'yes', 's1': 'yes'}, shown: 1)),
        's2',
      );
      expect(
        step(p, answers: {'q_split': 'yes', 's1': 'yes', 's2': 'no'}),
        isA<NotCovered>(),
      );
    });

    test('are asked even when one cause is left', () {
      expect(asked(step(p, answers: {'q_split': 'yes'}, shown: 1)), 's1');
    });

    test('are asked even at the question cap', () {
      expect(asked(step(p, answers: {'q_split': 'yes'}, shown: 3)), 's1');
      expect(asked(step(p, shown: 10)), 's1');
    });

    test('wait until their ask_if holds', () {
      final gated = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [
          question('s_gated', askFirst: true, askIf: {'q_gate': 'yes'}),
          question('q_gate'),
          question('q_split'),
        ],
        evidence: [
          row({'q_gate': 'yes'}, rulesOut: ['b']),
          row({'q_split': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(gated)), 'q_gate');
      expect(asked(step(gated, answers: {'q_gate': 'no'})), 'q_split');
      expect(asked(step(gated, answers: {'q_gate': 'yes'})), 's_gated');
    });

    test('are not asked again once unsure', () {
      expect(asked(step(p, unsure: {'s1'})), 's2');
      expect(asked(step(p, unsure: {'s1', 's2'})), 'q_split');
    });

    group('gated on a question that is not screening', () {
      // The architecture's example: `vomiting_count` is a red-flag check
      // asked only after `vomiting: yes`. Neither has evidence rows, so
      // neither is ever open; only `fever_days` can rule a cause out.
      final p = table(
        causes: [
          cause('mnm', band: today, mustNotMiss: true),
          cause('viral', band: care),
        ],
        questions: [
          question('fever_days', answers: ['under_2_days', 'over_2_days']),
          question('vomiting'),
          question(
            'vomiting_count',
            answers: ['once_or_twice', 'three_or_more'],
            askFirst: true,
            askIf: {'vomiting': 'yes'},
          ),
        ],
        evidence: [
          row({'fever_days': 'under_2_days'}, rulesOut: ['mnm']),
        ],
        cap: 2,
      );

      test('asks the gate first, then the screening question', () {
        expect(asked(step(p)), 'vomiting');
        expect(asked(step(p, answers: {'vomiting': 'yes'})), 'vomiting_count');
      });

      test('asks the gate even with one cause left or at the cap', () {
        expect(
          asked(step(p, answers: {'fever_days': 'under_2_days'}, shown: 1)),
          'vomiting',
        );
        expect(asked(step(p, shown: 5)), 'vomiting');
        expect(
          asked(step(p, answers: {'vomiting': 'yes'}, shown: 5)),
          'vomiting_count',
        );
      });

      test('drops the screening question once its gate is answered otherwise '
          'or unsure', () {
        expect(asked(step(p, answers: {'vomiting': 'no'})), 'fever_days');
        expect(asked(step(p, unsure: {'vomiting'})), 'fever_days');
        final o = outcomeOf(
          step(p, answers: {'vomiting': 'no', 'fever_days': 'under_2_days'}),
        );
        expect(o.band, care);
      });

      test('follows a gate through its own ask_if', () {
        final deep = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('q_split'),
            question('s', askFirst: true, askIf: {'g2': 'yes'}),
            question('g2', askIf: {'g1': 'yes'}),
            question('g1'),
          ],
          evidence: [
            row({'q_split': 'yes'}, rulesOut: ['a']),
          ],
        );
        expect(asked(step(deep)), 'g1');
        expect(asked(step(deep, answers: {'g1': 'yes'})), 'g2');
        expect(asked(step(deep, answers: {'g1': 'yes', 'g2': 'yes'})), 's');
        expect(asked(step(deep, answers: {'g1': 'no'})), 'q_split');
        expect(
          asked(step(deep, answers: {'g1': 'yes', 'g2': 'no'})),
          'q_split',
        );
      });

      test('does not ask one gate once another is answered otherwise or '
          'unsure', () {
        final twoGates = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('s', askFirst: true, askIf: {'g1': 'yes', 'g2': 'yes'}),
            question('g1'),
            question('g2'),
          ],
        );
        expect(asked(step(twoGates)), 'g1');
        expect(asked(step(twoGates, answers: {'g1': 'yes'})), 'g2');
        expect(step(twoGates, answers: {'g1': 'no'}), isA<EngineOutcome>());
        expect(step(twoGates, unsure: {'g1'}), isA<EngineOutcome>());
      });

      test('keeps screening questions in file order', () {
        final ordered = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('g'),
            question('s1', askFirst: true),
            question('s2', askFirst: true, askIf: {'g': 'yes'}),
          ],
        );
        expect(asked(step(ordered)), 's1');
        expect(asked(step(ordered, answers: {'s1': 'no'})), 'g');
      });
    });
  });

  group('rule 4: NotCovered', () {
    final p = table(
      causes: [
        cause('a', band: today),
        cause('b', band: soon),
      ],
      questions: [question('q1'), question('q2')],
      evidence: [
        row({'q1': 'yes'}, rulesOut: ['a']),
        row({'q2': 'yes'}, rulesOut: ['b']),
      ],
    );

    test('once every cause is ruled out', () {
      expect(step(p, answers: {'q1': 'yes', 'q2': 'yes'}), isA<NotCovered>());
    });

    test('never while a cause is left', () {
      // With b alone left, q2 could still rule it out, so it is asked (rule
      // 5); answered otherwise, b stays and the outcome is b's.
      expect(asked(step(p, answers: {'q1': 'yes'})), 'q2');
      final o = outcomeOf(step(p, answers: {'q1': 'yes', 'q2': 'no'}));
      expect(o.band, soon);
      expect(en(o.warningSigns), ['Sign b']);
    });

    test('for a presentation the bundle does not have', () {
      final engine = TableDifferentialEngine(bundle([p]));
      expect(
        engine.next(
          const EngineInput(
            presentationId: 'unknown',
            answers: {},
            ageBand: AgeBand.age18To64,
            sex: Sex.male,
            questionsShown: 0,
          ),
        ),
        isA<NotCovered>(),
      );
    });
  });

  group('rule 5: stop', () {
    test('when every remaining cause shares band and service and no answer '
        'could change that, even with a question that could rule one out', () {
      // q1 could rule out a, but every answer leaves b: soon at the OPD.
      final p = table(
        causes: [
          cause('a', band: soon, service: 'opd', mustNotMiss: true),
          cause('b', band: soon, service: 'opd'),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
      );
      final o = outcomeOf(step(p));
      expect(o.capped, isFalse);
      expect(o.band, soon);
      expect(o.service, 'opd');
    });

    group('with a shared band and service, not while an answer could rule '
        'out every remaining cause', () {
      // The issue's example (#39): with only viral left, the row
      // {long_fever: yes} rules it out. Typed as "fever for ten days",
      // extraction fills long_fever and the patient gets the not-covered
      // card; the buttons must reach it too.
      final fever = table(
        causes: [
          cause('dengue', band: today, mustNotMiss: true),
          cause('viral', band: care),
        ],
        questions: [question('bleeding'), question('long_fever')],
        evidence: [
          row({'bleeding': 'no'}, rulesOut: ['dengue']),
          row({'long_fever': 'yes'}, rulesOut: ['viral']),
        ],
        cap: 4,
      );

      test('asks long_fever with only viral left, and yes gives the '
          'not-covered card', () {
        expect(asked(step(fever)), 'bleeding');
        expect(
          asked(step(fever, answers: {'bleeding': 'no'}, shown: 1)),
          'long_fever',
        );
        expect(
          step(fever, answers: {'bleeding': 'no', 'long_fever': 'yes'}),
          isA<NotCovered>(),
        );
        final o = outcomeOf(
          step(fever, answers: {'bleeding': 'no', 'long_fever': 'no'}),
        );
        expect(o.band, care);
        expect(o.service, 'opd');
        expect(o.capped, isFalse);
      });

      test('the buttons end where the same facts typed at once end', () {
        const facts = {'bleeding': 'no', 'long_fever': 'yes'};
        // Typed: both answers filled from one sentence.
        expect(step(fever, answers: facts), isA<NotCovered>());
        // By button: each question asked in turn, answered from the facts.
        final answers = <String, String>{};
        var s = step(fever);
        while (s is AskQuestion) {
          answers[s.questionId] = facts[s.questionId]!;
          s = step(fever, answers: {...answers}, shown: answers.length);
        }
        expect(s, isA<NotCovered>());
        expect(answers, facts);
      });

      test('the cap still ends it, capped, weighing the not-covered card '
          'that long_fever could still give (C11, rule 7)', () {
        for (final shown in [4, 6]) {
          final o = outcomeOf(
            step(
              fever,
              answers: {'bleeding': 'no'},
              shown: shown,
              notCoveredService: 'general',
            ),
          );
          expect(o.capped, isTrue);
          // The not-covered card's band, see_doctor_soon, is more urgent
          // than the shared self_care, so its service comes with it.
          expect(o.band, soon);
          expect(o.service, 'general');
          expect(en(o.warningSigns), ['Sign viral', 'Not-covered sign']);
          expect(o.possibleCauseIds, isEmpty);
        }
      });

      test('rows that together rule out every cause keep it going', () {
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [question('q1'), question('q2')],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q2': 'yes'}, rulesOut: ['b']),
          ],
        );
        expect(asked(step(p)), 'q1');
        expect(asked(step(p, answers: {'q1': 'yes'})), 'q2');
        expect(step(p, answers: {'q1': 'yes', 'q2': 'yes'}), isA<NotCovered>());
        // With q1 answered no, a can no longer be ruled out: stop.
        expect(outcomeOf(step(p, answers: {'q1': 'no'})).capped, isFalse);
      });

      test('rows that contradict one another do not', () {
        // Each answer of q1 rules out one cause, never both.
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [question('q1')],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q1': 'no'}, rulesOut: ['b']),
          ],
        );
        expect(outcomeOf(step(p)).capped, isFalse);
      });

      test('nor does a row contradicted by an answer held, needing an unsure '
          'question, or outside the bank', () {
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [question('q1'), question('q2')],
          evidence: [
            row({'q1': 'yes', 'q2': 'yes'}, rulesOut: ['a', 'b']),
            row({'q1': 'yes', 'q_gone': 'yes'}, rulesOut: ['a', 'b']),
            row({'q1': 'yes', 'q2': 'maybe'}, rulesOut: ['a', 'b']),
          ],
        );
        expect(asked(step(p)), 'q1');
        expect(asked(step(p, answers: {'q1': 'yes'})), 'q2');
        expect(step(p, answers: {'q1': 'yes', 'q2': 'yes'}), isA<NotCovered>());
        expect(step(p, answers: {'q2': 'no'}), isA<EngineOutcome>());
        expect(step(p, answers: {'q1': 'no'}), isA<EngineOutcome>());
        expect(step(p, unsure: {'q2'}), isA<EngineOutcome>());
      });

      test('follows a gate to a question that could rule them all out', () {
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [
            question('q_follow', askIf: {'q_gate': 'yes'}),
            question('q_gate'),
          ],
          evidence: [
            row({'q_follow': 'yes'}, rulesOut: ['a', 'b']),
          ],
        );
        expect(asked(step(p)), 'q_gate');
        expect(asked(step(p, answers: {'q_gate': 'yes'})), 'q_follow');
        expect(outcomeOf(step(p, answers: {'q_gate': 'no'})).capped, isFalse);
        expect(outcomeOf(step(p, unsure: {'q_gate'})).capped, isFalse);
      });

      test('follows a chain of gates two deep to a question that could rule '
          'out the last cause (#55)', () {
        // The issue's example: g2 waits on g1, f on g2, and {f: yes} rules
        // out viral, the last cause.
        final p = table(
          causes: [cause('viral', band: care)],
          questions: [
            question('g1'),
            question('g2', askIf: {'g1': 'yes'}),
            question('f', askIf: {'g2': 'yes'}),
          ],
          evidence: [
            row({'f': 'yes'}, rulesOut: ['viral']),
          ],
        );
        expect(asked(step(p)), 'g1');
        expect(asked(step(p, answers: {'g1': 'yes'})), 'g2');
        expect(asked(step(p, answers: {'g1': 'yes', 'g2': 'yes'})), 'f');
        expect(
          step(p, answers: {'g1': 'yes', 'g2': 'yes', 'f': 'yes'}),
          isA<NotCovered>(),
        );
        for (final answers in [
          {'g1': 'no'},
          {'g1': 'yes', 'g2': 'no'},
        ]) {
          final o = outcomeOf(step(p, answers: answers));
          expect(o.capped, isFalse, reason: '$answers');
          expect(o.band, care, reason: '$answers');
        }
      });

      test('and to a question behind two unanswered gates (#55)', () {
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [
            question('q_follow', askIf: {'q_g1': 'yes', 'q_g2': 'yes'}),
            question('q_g1'),
            question('q_g2'),
          ],
          evidence: [
            row({'q_follow': 'yes'}, rulesOut: ['a', 'b']),
          ],
        );
        expect(asked(step(p)), 'q_g1');
        expect(asked(step(p, answers: {'q_g1': 'yes'})), 'q_g2');
        expect(asked(step(p, answers: {'q_g2': 'yes'})), 'q_g1');
        expect(outcomeOf(step(p, answers: {'q_g2': 'no'})).capped, isFalse);
      });

      group('rows behind opposite answers to one gate do not agree (#55, '
          'review of #61)', () {
        // a goes only through q1, which waits on h: yes; b only through q2,
        // which waits on h: no. No answers the buttons could give rule out
        // both, so on a shared band nothing could change the card.
        Presentation clash({required String q2Gate, int cap = 8}) => table(
          causes: [
            cause('a', band: care),
            cause('b', band: care),
            cause('c', band: care),
          ],
          questions: [
            question('h'),
            question('q1', askIf: {'h': 'yes'}),
            question('q2', askIf: {'h': q2Gate}),
            question('q3'),
          ],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q2': 'yes'}, rulesOut: ['b']),
            row({'q3': 'yes'}, rulesOut: ['c']),
          ],
          cap: cap,
        );

        test('below the cap, q3 is not asked: no way to no cause needs it', () {
          final o = outcomeOf(step(clash(q2Gate: 'no')));
          expect(o.capped, isFalse);
          expect(o.band, care);
          expect(o.possibleCauseIds, ['a', 'b', 'c']);
          // With h answered, the gate is settled and one row stays out of
          // reach: still nothing to ask.
          for (final h in ['yes', 'no']) {
            expect(
              step(clash(q2Gate: 'no'), answers: {'h': h}),
              isA<EngineOutcome>(),
              reason: h,
            );
          }
        });

        test('without the clash, the same rows keep it going', () {
          final p = clash(q2Gate: 'yes');
          expect(asked(step(p)), 'h');
          expect(asked(step(p, answers: {'h': 'yes'})), 'q1');
          expect(
            step(
              p,
              answers: {'h': 'yes', 'q1': 'yes', 'q2': 'yes', 'q3': 'yes'},
            ),
            isA<NotCovered>(),
          );
        });
      });

      test('asks only a question that could lead there', () {
        // q_x is open, since it could rule out a, but only with q_all: no,
        // which keeps b. By file order it would go first; q_all is asked.
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [question('q_x'), question('q_all')],
          evidence: [
            row({'q_x': 'yes', 'q_all': 'no'}, rulesOut: ['a']),
            row({'q_all': 'yes'}, rulesOut: ['a', 'b']),
          ],
        );
        expect(asked(step(p)), 'q_all');
        expect(outcomeOf(step(p, answers: {'q_all': 'no'})).capped, isFalse);
      });

      test('does not ask a question whose answer no way there needs', () {
        // q1 can rule out a, but b goes only through q_all, which rules out
        // a too: q1 never matters. By file order it would go first.
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [question('q1'), question('q_all')],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q_all': 'yes'}, rulesOut: ['a', 'b']),
          ],
        );
        expect(asked(step(p)), 'q_all');
        expect(outcomeOf(step(p, answers: {'q_all': 'no'})).capped, isFalse);
      });

      test('does not count a row the buttons can never reach: its gate is '
          'answered otherwise or unsure', () {
        // From the review of #53: with q_gate answered no, q_follow can never
        // be asked, so q1 and q_follow can't finish together. Asking q1
        // would spend the last screen, and the cap would cut off q_ok, which
        // alone gives the not-covered card.
        final p = table(
          causes: [cause('a'), cause('b')],
          questions: [
            question('q1'),
            question('q_gate'),
            question('q_follow', askIf: {'q_gate': 'yes'}),
            question('q_ok'),
          ],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q_follow': 'yes'}, rulesOut: ['b']),
            row({'q_ok': 'yes'}, rulesOut: ['a', 'b']),
          ],
          cap: 2,
        );
        for (final gate in [
          (answers: {'q_gate': 'no'}, unsure: <String>{}),
          (answers: <String, String>{}, unsure: {'q_gate'}),
        ]) {
          expect(
            asked(
              step(p, answers: gate.answers, unsure: gate.unsure, shown: 1),
            ),
            'q_ok',
            reason: '$gate',
          );
          expect(
            step(
              p,
              answers: {...gate.answers, 'q_ok': 'yes'},
              unsure: gate.unsure,
              shown: 2,
            ),
            isA<NotCovered>(),
          );
        }
        // With the gate open, q1 and q_follow can finish together.
        expect(asked(step(p, answers: {'q_gate': 'yes'}, shown: 1)), 'q1');
      });

      test('stays well inside a frame with many causes on one band', () {
        // Twelve causes on one band and service, four rows each, each row on
        // its own question. A search that tried every choice of rows would
        // take minutes when the last cause can't be ruled out.
        Presentation many({required bool lastRuledOut}) => table(
          causes: [for (var c = 0; c < 12; c++) cause('c$c')],
          questions: [
            for (var c = 0; c < 12; c++)
              for (var r = 0; r < 4; r++) question('q${c}_$r'),
          ],
          evidence: [
            for (var c = 0; c < 12; c++)
              if (c < 11 || lastRuledOut)
                for (var r = 0; r < 4; r++)
                  row({'q${c}_$r': 'yes'}, rulesOut: ['c$c']),
          ],
          cap: 60,
        );
        final none = many(lastRuledOut: false);
        final all = many(lastRuledOut: true);
        expect(outcomeOf(step(none)).capped, isFalse);
        expect(asked(step(all)), 'q0_0');
        // The best of five, after warming up: tests run unoptimised code at
        // first, and the app runs compiled code.
        int bestMicros(Presentation p) {
          for (var i = 0; i < 5; i++) {
            step(p);
          }
          var best = 1 << 30;
          for (var i = 0; i < 5; i++) {
            final watch = Stopwatch()..start();
            step(p);
            if (watch.elapsedMicroseconds < best) {
              best = watch.elapsedMicroseconds;
            }
          }
          return best;
        }

        // One frame is 16 ms.
        expect(bestMicros(none), lessThan(16000));
        expect(bestMicros(all), lessThan(16000));

        // The same rows, each question behind one chain of twelve gates
        // (#55): every gate is on the way to all 48 questions.
        Presentation chained({required bool lastRuledOut}) {
          final p = many(lastRuledOut: lastRuledOut);
          return table(
            causes: p.differentials,
            questions: [
              for (var g = 0; g < 12; g++)
                question(
                  'gate$g',
                  askIf: g == 0 ? {} : {'gate${g - 1}': 'yes'},
                ),
              for (final q in p.questions)
                question(q.id, askIf: {'gate11': 'yes'}),
            ],
            evidence: p.evidence,
            cap: 80,
          );
        }

        final chainedNone = chained(lastRuledOut: false);
        final chainedAll = chained(lastRuledOut: true);
        expect(outcomeOf(step(chainedNone)).capped, isFalse);
        expect(asked(step(chainedAll)), 'gate0');
        expect(bestMicros(chainedNone), lessThan(16000));
        expect(bestMicros(chainedAll), lessThan(16000));
      });

      test('still asks screening questions first', () {
        final p = table(
          causes: [cause('a')],
          questions: [question('q1'), question('s1', askFirst: true)],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
          ],
        );
        expect(asked(step(p)), 's1');
        expect(asked(step(p, answers: {'s1': 'no'})), 'q1');
      });

      test('never asks an unsure question again (C6)', () {
        expect(
          step(fever, answers: {'bleeding': 'no'}, unsure: {'long_fever'}),
          isA<EngineOutcome>(),
        );
      });
    });

    test('not while the service differs', () {
      final p = table(
        causes: [
          cause('a', band: soon, service: 'opd'),
          cause('b', band: soon, service: 'clinic'),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p)), 'q1');
    });

    test('not while the band differs', () {
      final p = table(
        causes: [
          cause('a', band: today, service: 'opd'),
          cause('b', band: soon, service: 'opd'),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p)), 'q1');
    });

    test('when no question is open', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
          row({'q2': 'yes'}, supports: ['a']),
        ],
      );
      final o = outcomeOf(step(p, answers: {'q1': 'no'}, shown: 1));
      expect(o.capped, isFalse);
      expect(o.band, today);
    });

    test('a stop that the cap did not cause is not capped', () {
      final shared = table(
        causes: [
          cause('a', band: soon),
          cause('b', band: soon),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
        cap: 2,
      );
      final noneOpen = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, supports: ['a']),
        ],
        cap: 2,
      );
      for (final shown in [2, 5]) {
        expect(outcomeOf(step(shared, shown: shown)).capped, isFalse);
        expect(outcomeOf(step(noneOpen, shown: shown)).capped, isFalse);
      }
    });

    group('at the question cap', () {
      final p = table(
        causes: [
          cause('care', band: care, service: 'home', mustNotMiss: true),
          cause('today', band: today, service: 'opd', test: 'Test today'),
          cause('soon', band: soon, service: 'clinic'),
        ],
        questions: [question('q1'), question('q2'), question('q3')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['care']),
          row({'q2': 'yes'}, rulesOut: ['today']),
          row({'q3': 'yes'}, rulesOut: ['soon']),
        ],
        cap: 2,
      );

      test('asks below it', () {
        expect(asked(step(p, answers: {'q1': 'no'}, shown: 1)), 'q2');
      });

      test('stops when the screens shown reach it, at the most urgent band '
          '(C11)', () {
        for (final shown in [2, 3]) {
          final o = outcomeOf(step(p, answers: {'q1': 'no'}, shown: shown));
          expect(o.capped, isTrue);
          expect(o.band, today);
          expect(o.service, 'opd');
          expect(o.likelyTest?.en, 'Test today');
          expect(en(o.warningSigns), ['Sign care', 'Sign today', 'Sign soon']);
        }
      });

      test('counts screens shown, not answers held', () {
        final wide = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('q1'),
            question('q2'),
            question('q3'),
            question('q4'),
          ],
          evidence: [
            for (final q in ['q1', 'q2', 'q3', 'q4'])
              row({q: 'yes'}, rulesOut: ['a']),
          ],
          cap: 2,
        );
        final extracted = {'q1': 'no', 'q2': 'no', 'q3': 'no'};
        expect(asked(step(wide, answers: extracted, shown: 1)), 'q4');
        expect(outcomeOf(step(wide, shown: 2)).capped, isTrue);
      });

      test('counts re-asks', () {
        // q1 is asked, the answer is uncertain and left out, so q1 is asked
        // again; still uncertain, it becomes unsure. Two screens: the cap.
        expect(asked(step(p, shown: 0)), 'q1');
        expect(asked(step(p, shown: 1)), 'q1');
        final o = outcomeOf(step(p, unsure: {'q1'}, shown: 2));
        expect(o.capped, isTrue);
        expect(o.band, today);
      });
    });

    group('once the emergency card is settled (#89)', () {
      // e, in the emergency band, beside milder causes that each have a
      // question of their own: t, must-not-miss, s, c, and child for
      // under-5s. File order puts the milder questions first.
      Presentation beside(
        List<Evidence> emergencyRows, {
        Set<AgeBand> emergencyAges = const {},
        int cap = 8,
        bool showPossibleCauses = false,
      }) => table(
        causes: [
          cause(
            'e',
            band: emergency,
            service: 'etu',
            mustNotMiss: true,
            test: 'Test e',
            ageBands: emergencyAges,
          ),
          cause('t', band: today, mustNotMiss: true),
          cause('s', band: soon),
          cause('c', band: care, service: 'home'),
          cause('child', band: today, ageBands: {AgeBand.under5}),
        ],
        questions: [
          question('q_s'),
          question('q_c'),
          question('q_t'),
          question('q_child'),
          question('q_e'),
        ],
        evidence: [
          row({'q_s': 'no'}, rulesOut: ['s']),
          row({'q_c': 'no'}, rulesOut: ['c']),
          row({'q_t': 'no'}, rulesOut: ['t']),
          row({'q_child': 'no'}, rulesOut: ['child']),
          ...emergencyRows,
        ],
        cap: cap,
        showPossibleCauses: showPossibleCauses,
      );
      final ruledOutByQE = [
        row({'q_e': 'no'}, rulesOut: ['e']),
      ];

      void expectSettled(EngineStep s, String reason) {
        final o = outcomeOf(s);
        expect(o.band, emergency, reason: reason);
        expect(o.service, 'etu', reason: reason);
        expect(o.likelyTest?.en, 'Test e', reason: reason);
        expect(o.capped, isFalse, reason: reason);
      }

      test('no open question can rule it out: the outcome at once, at every '
          'age band, with milder causes beside it or none', () {
        for (final ageBand in AgeBand.values) {
          for (final sex in Sex.values) {
            final reason = '${ageBand.json} ${sex.json}';
            // No row rules e out at all.
            final s = step(beside(const []), ageBand: ageBand, sex: sex);
            expectSettled(s, reason);
            // Every milder cause still stands, warning signs and all (D6).
            expect(en(outcomeOf(s).warningSigns), [
              'Sign e',
              'Sign t',
              'Sign s',
              'Sign c',
              if (ageBand == AgeBand.under5) 'Sign child',
            ], reason: reason);
            // The one row that could has been answered otherwise.
            expectSettled(
              step(
                beside(ruledOutByQE),
                answers: {'q_e': 'yes'},
                ageBand: ageBand,
                sex: sex,
              ),
              reason,
            );
            // Or the patient wasn't sure (C6).
            expectSettled(
              step(
                beside(ruledOutByQE),
                unsure: {'q_e'},
                ageBand: ageBand,
                sex: sex,
              ),
              reason,
            );
            // With no milder cause left, as before.
            final none = outcomeOf(
              step(
                beside(ruledOutByQE),
                answers: {
                  'q_s': 'no',
                  'q_c': 'no',
                  'q_t': 'no',
                  'q_child': 'no',
                  'q_e': 'yes',
                },
                ageBand: ageBand,
                sex: sex,
              ),
            );
            expect(none.band, emergency, reason: reason);
            expect(en(none.warningSigns), ['Sign e'], reason: reason);
          }
        }
      });

      test('an emergency cause for one age band settles only that band', () {
        // e applies only to under-5s, like a baby under 2 months.
        final p = beside(const [], emergencyAges: {AgeBand.under5});
        for (final ageBand in AgeBand.values) {
          final s = step(p, ageBand: ageBand);
          if (ageBand == AgeBand.under5) {
            expectSettled(s, ageBand.json);
          } else {
            // The milder causes decide the card, and the engine asks as
            // before: t is must-not-miss (rule 6).
            expect(asked(s), 'q_t', reason: ageBand.json);
          }
        }
      });

      test('an open question can still rule it out: it is asked, '
          'must-not-miss first, and the answer that keeps it ends there', () {
        final p = beside(ruledOutByQE);
        // Rule 6 as before: questions towards must-not-miss causes first, t
        // and e both, ties to file order; never q_s or q_c ahead of them.
        expect(asked(step(p)), 'q_t');
        expect(asked(step(p, answers: {'q_t': 'yes'})), 'q_e');
        expect(asked(step(p, answers: {'q_t': 'no'})), 'q_e');
        // e can't go now: the card is settled though q_s and q_c are open.
        for (final t in ['yes', 'no']) {
          expectSettled(step(p, answers: {'q_t': t, 'q_e': 'yes'}), t);
        }
        // e gone: a lower band asks as before, even questions that can't
        // change its band and service, since they still change the warning
        // signs (D6) and possible causes (D9).
        expect(asked(step(p, answers: {'q_t': 'yes', 'q_e': 'no'})), 'q_s');
        expect(
          asked(step(p, answers: {'q_t': 'yes', 'q_e': 'no', 'q_s': 'no'})),
          'q_c',
        );
      });

      test('one emergency cause that can\'t go settles the card, though a '
          'question could still rule out another', () {
        final p = table(
          causes: [
            cause('e1', band: emergency, service: 'etu', mustNotMiss: true),
            cause('e2', band: emergency, service: 'etu', mustNotMiss: true),
            cause('s', band: soon),
          ],
          questions: [question('q_s'), question('q1'), question('q2')],
          evidence: [
            row({'q_s': 'no'}, rulesOut: ['s']),
            row({'q1': 'no'}, rulesOut: ['e1']),
            row({'q2': 'no'}, rulesOut: ['e2']),
          ],
        );
        expect(asked(step(p)), 'q1');
        expect(outcomeOf(step(p, answers: {'q1': 'yes'})).band, emergency);
        expect(asked(step(p, answers: {'q1': 'no'})), 'q2');
        expect(
          outcomeOf(step(p, answers: {'q1': 'no', 'q2': 'yes'})).capped,
          isFalse,
        );
        expect(asked(step(p, answers: {'q1': 'no', 'q2': 'no'})), 'q_s');
      });

      test('emergency causes on more than one service: asks as before', () {
        // e_other, must-not-miss, leads; ruled out, e_etu leads and the
        // service changes. Which questions could change the lead isn't
        // worked out: every open question stays open.
        final p = table(
          causes: [
            cause('e_etu', band: emergency, service: 'etu'),
            cause(
              'e_other',
              band: emergency,
              service: 'other',
              mustNotMiss: true,
            ),
            cause('s', band: soon),
          ],
          questions: [question('q_s'), question('q_other')],
          evidence: [
            row({'q_s': 'no'}, rulesOut: ['s']),
            row({'q_other': 'no'}, rulesOut: ['e_other']),
          ],
        );
        expect(asked(step(p)), 'q_other');
        expect(asked(step(p, answers: {'q_other': 'yes'})), 'q_s');
        expect(
          outcomeOf(step(p, answers: {'q_other': 'yes', 'q_s': 'yes'})).service,
          'other',
        );
        // e_other gone, the one emergency cause left is on one service and
        // nothing rules it out: settled, though q_s is still open.
        final o = outcomeOf(step(p, answers: {'q_other': 'no'}));
        expect(o.band, emergency);
        expect(o.service, 'etu');
        expect(o.capped, isFalse);
      });

      group('emergency causes on one service with different likely tests: '
          'asks as before until one test is left (D4)', () {
        // Like dengue with warning signs and malaria after travel on the
        // fever pathway: both at the emergency unit, each with its own test.
        // Each yes gives its cause a point, and the lead gives the test.
        Presentation twoTests({String malariaTest = 'Parasites'}) => table(
          causes: [
            cause(
              'dengue',
              band: emergency,
              service: 'etu',
              mustNotMiss: true,
              test: 'FBC',
            ),
            cause(
              'malaria',
              band: emergency,
              service: 'etu',
              mustNotMiss: true,
              test: malariaTest,
            ),
            cause('t', band: today, mustNotMiss: true),
            cause('s', band: soon),
          ],
          questions: [
            question('q_signs'),
            question('q_travel'),
            question('q_t'),
            question('q_s'),
          ],
          evidence: [
            row({'q_signs': 'no'}, rulesOut: ['dengue']),
            row({'q_signs': 'yes'}, supports: ['dengue']),
            row({'q_travel': 'no'}, rulesOut: ['malaria']),
            row({'q_travel': 'yes'}, supports: ['malaria']),
            row({'q_t': 'no'}, rulesOut: ['t']),
            row({'q_s': 'no'}, rulesOut: ['s']),
          ],
        );
        final p = twoTests();

        test('the review of #91: travel typed first, malaria can\'t go but '
            'dengue can, so its question is asked and can change the '
            'test', () {
          const travel = {'q_travel': 'yes'};
          expect(asked(step(p, answers: travel)), 'q_signs');
          // Yes: both stay, tied on points, and dengue leads by file order.
          final yes = outcomeOf(
            step(
              p,
              answers: {
                ...travel,
                'q_signs': 'yes',
                'q_t': 'yes',
                'q_s': 'yes',
              },
            ),
          );
          expect(yes.band, emergency);
          expect(yes.likelyTest?.en, 'FBC');
          // With one test for both, the same answer settles it at once.
          final same = outcomeOf(
            step(twoTests(malariaTest: 'FBC'), answers: travel),
          );
          expect(same.band, emergency);
          expect(same.likelyTest?.en, 'FBC');
          expect(same.capped, isFalse);
        });

        test('settled once one is ruled out and the other can\'t go', () {
          for (final (answers, likelyTest) in [
            ({'q_travel': 'yes', 'q_signs': 'no'}, 'Parasites'),
            ({'q_signs': 'yes', 'q_travel': 'no'}, 'FBC'),
          ]) {
            final o = outcomeOf(step(p, answers: answers));
            expect(o.band, emergency, reason: '$answers');
            expect(o.service, 'etu', reason: '$answers');
            expect(o.likelyTest?.en, likelyTest, reason: '$answers');
            expect(o.capped, isFalse, reason: '$answers');
          }
        });

        test('both still standing on different tests: asks as before, on '
            'the button path too', () {
          expect(asked(step(p)), 'q_signs');
          expect(asked(step(p, answers: {'q_signs': 'yes'})), 'q_travel');
          expect(
            asked(step(p, answers: {'q_signs': 'yes', 'q_travel': 'yes'})),
            'q_t',
          );
        });
      });

      group('through ask_if gates', () {
        // e goes only through f, behind g2, behind g1 (#55).
        final chain = beside([
          row({'f': 'no'}, rulesOut: ['e']),
        ]);
        final p = table(
          causes: chain.differentials,
          questions: [
            ...chain.questions,
            question('g1'),
            question('g2', askIf: {'g1': 'yes'}),
            question('f', askIf: {'g2': 'yes'}),
          ],
          evidence: chain.evidence,
        );

        test('a gate on the way, at any depth, keeps it going: towards a '
            'must-not-miss cause, so ahead of the milder questions', () {
          const t = {'q_t': 'yes'};
          expect(asked(step(p, answers: t)), 'g1');
          expect(asked(step(p, answers: {...t, 'g1': 'yes'})), 'g2');
          expect(
            asked(step(p, answers: {...t, 'g1': 'yes', 'g2': 'yes'})),
            'f',
          );
          expect(
            asked(
              step(p, answers: {...t, 'g1': 'yes', 'g2': 'yes', 'f': 'no'}),
            ),
            'q_s',
          );
        });

        test('settled once a gate anywhere on the way is answered otherwise '
            'or unsure, or f keeps e', () {
          for (final (answers, unsure) in [
            ({'g1': 'no'}, <String>{}),
            ({'g1': 'yes', 'g2': 'no'}, <String>{}),
            (<String, String>{}, {'g1'}),
            ({'g1': 'yes'}, {'g2'}),
            ({'g1': 'yes', 'g2': 'yes'}, {'f'}),
            ({'g1': 'yes', 'g2': 'yes', 'f': 'yes'}, <String>{}),
          ]) {
            expectSettled(
              step(p, answers: answers, unsure: unsure),
              '$answers $unsure',
            );
          }
        });

        test('settled at once when the rows that would rule out two '
            'emergency causes need one gate answered two ways', () {
          Presentation clash({required String q2Gate}) => table(
            causes: [
              cause('e1', band: emergency, service: 'etu', mustNotMiss: true),
              cause('e2', band: emergency, service: 'etu', mustNotMiss: true),
              cause('s', band: soon),
            ],
            questions: [
              question('q_s'),
              question('h'),
              question('q1', askIf: {'h': 'yes'}),
              question('q2', askIf: {'h': q2Gate}),
            ],
            evidence: [
              row({'q_s': 'no'}, rulesOut: ['s']),
              row({'q1': 'no'}, rulesOut: ['e1']),
              row({'q2': 'no'}, rulesOut: ['e2']),
            ],
          );
          // h: yes reaches q1, h: no q2: no answers rule out both.
          expect(outcomeOf(step(clash(q2Gate: 'no'))).band, emergency);
          // Without the clash, h opens the way to both.
          final open = clash(q2Gate: 'yes');
          expect(asked(step(open)), 'h');
          expect(asked(step(open, answers: {'h': 'yes'})), 'q1');
          expect(outcomeOf(step(open, answers: {'h': 'no'})).band, emergency);
        });
      });

      test('screening questions still come first (rule 3)', () {
        final p = table(
          causes: beside(const []).differentials,
          questions: [question('s1', askFirst: true), question('q_s')],
          evidence: [
            row({'q_s': 'no'}, rulesOut: ['s']),
          ],
        );
        expect(asked(step(p)), 's1');
        expect(asked(step(p, shown: 20)), 's1');
        expectSettled(step(p, answers: {'s1': 'no'}), 'screened');
      });

      group('the cap (C11, rule 7)', () {
        final p = beside(ruledOutByQE, cap: 2);

        test('settled at or past the cap: the cap didn\'t end it', () {
          for (final shown in [2, 5]) {
            expectSettled(
              step(p, answers: {'q_e': 'yes'}, shown: shown),
              '$shown',
            );
          }
        });

        test('not settled at the cap: capped as before, weighing the '
            'not-covered card, whose band can\'t beat emergency', () {
          // Nothing answered yet: q_e could still rule e out, and rows
          // that agree could rule out every cause.
          for (final shown in [2, 5]) {
            for (final notCoveredBand in [soon, emergency]) {
              final reason = '$shown ${notCoveredBand.json}';
              final o = outcomeOf(
                step(
                  p,
                  shown: shown,
                  notCoveredBand: notCoveredBand,
                  notCoveredService: 'general',
                ),
              );
              expect(o.capped, isTrue, reason: reason);
              expect(o.band, emergency, reason: reason);
              // On a tie the lead cause keeps service and test.
              expect(o.service, 'etu', reason: reason);
              expect(o.likelyTest?.en, 'Test e', reason: reason);
              expect(en(o.warningSigns), [
                'Sign e',
                'Sign t',
                'Sign s',
                'Sign c',
                'Not-covered sign',
              ], reason: reason);
              expect(o.possibleCauseIds, isEmpty, reason: reason);
            }
          }
        });
      });

      test('the card builder shows the settled outcome as an emergency-band '
          'card with no possible causes, even with the line on (D9)', () {
        final p = beside(const [], showPossibleCauses: true);
        final content = bundle(
          [p],
          directory: [
            facility('f_opd', ['opd']),
            facility('f_etu', ['etu']),
          ],
        );
        final o = outcomeOf(
          TableDifferentialEngine(content).next(
            EngineInput(
              presentationId: p.id,
              answers: const {},
              ageBand: AgeBand.age18To64,
              sex: Sex.female,
              questionsShown: 0,
            ),
          ),
        );
        expect(o.possibleCauseIds, ['e', 't', 's']);
        final card = ContentCardBuilder(content)
            .outcome(presentation: p, result: o, answers: const {});
        expect(card.band, emergency);
        expect([for (final f in card.facilities) f.id], ['f_etu']);
        expect(card.possibleCauses, isEmpty);
        expect(card.capped, isFalse);
      });
    });
  });

  group('open questions', () {
    test('a question that can only add points is never chosen', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q_points'), question('q_split')],
        evidence: [
          row({'q_points': 'yes'}, supports: ['a']),
          row({'q_points': 'no'}, supports: ['b']),
          row({'q_split': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p)), 'q_split');
      expect(step(p, answers: {'q_split': 'no'}), isA<EngineOutcome>());
    });

    test('a row needing two answers is reached one question at a time', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes', 'q2': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p)), 'q1');
      expect(asked(step(p, answers: {'q1': 'yes'})), 'q2');
    });

    test('a row contradicted by an answer held opens nothing', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes', 'q2': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(step(p, answers: {'q1': 'no'}), isA<EngineOutcome>());
    });

    test('a row needing an unsure question opens nothing', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes', 'q2': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(step(p, unsure: {'q2'}), isA<EngineOutcome>());
    });

    test('a row ruling out only causes already gone opens nothing', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
          cause('c', band: care),
        ],
        questions: [question('q1'), question('q2'), question('q3')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
          row({'q2': 'yes'}, rulesOut: ['a']),
          row({'q3': 'yes'}, rulesOut: ['c']),
        ],
      );
      expect(asked(step(p, answers: {'q1': 'yes'})), 'q3');
    });

    test('a row ruling out only a cause that does not apply opens nothing', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
          cause('child', band: soon, ageBands: {AgeBand.under5}),
        ],
        questions: [question('q_child'), question('q1')],
        evidence: [
          row({'q_child': 'yes'}, rulesOut: ['child']),
          row({'q1': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p, ageBand: AgeBand.under5)), 'q_child');
      expect(asked(step(p)), 'q1');
    });

    group('ask_if', () {
      Presentation gated(List<Evidence> followUpRows) => table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [
          question('q_follow', askIf: {'q_gate': 'yes'}),
          question('q_gate'),
        ],
        evidence: followUpRows,
      );

      final p = gated([
        row({'q_follow': 'yes'}, rulesOut: ['a']),
      ]);

      test('a question whose ask_if does not hold is not asked', () {
        expect(step(p, answers: {'q_gate': 'no'}), isA<EngineOutcome>());
      });

      test('a question whose answer opens one that could rule out is open', () {
        expect(asked(step(p)), 'q_gate');
        expect(asked(step(p, answers: {'q_gate': 'yes'})), 'q_follow');
      });

      test('a question that only opens one that adds points is not open', () {
        final points = gated([
          row({'q_follow': 'yes'}, supports: ['a']),
        ]);
        expect(step(points), isA<EngineOutcome>());
      });

      test('a question behind two unanswered gates opens both, while both '
          'can still be given what it needs (#55)', () {
        final twoPairs = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('q_follow', askIf: {'q_gate': 'yes', 'q_x': 'yes'}),
            question('q_gate'),
            question('q_x'),
          ],
          evidence: [
            row({'q_follow': 'yes'}, rulesOut: ['a']),
          ],
        );
        // Neither answer alone completes the ask_if; together they do.
        expect(asked(step(twoPairs)), 'q_gate');
        expect(asked(step(twoPairs, answers: {'q_x': 'yes'})), 'q_gate');
        expect(asked(step(twoPairs, answers: {'q_gate': 'yes'})), 'q_x');
        expect(
          asked(step(twoPairs, answers: {'q_gate': 'yes', 'q_x': 'yes'})),
          'q_follow',
        );
        expect(step(twoPairs, answers: {'q_x': 'no'}), isA<EngineOutcome>());
        expect(step(twoPairs, answers: {'q_gate': 'no'}), isA<EngineOutcome>());
        expect(step(twoPairs, unsure: {'q_x'}), isA<EngineOutcome>());
      });

      group('a chain of gates two deep (#55)', () {
        // q_follow waits on q_mid, which waits on q_top: nothing is open on
        // the way unless the engine follows the whole chain.
        final chain = table(
          causes: [
            cause('a', band: today),
            cause('b', band: soon),
          ],
          questions: [
            question('q_follow', askIf: {'q_mid': 'yes'}),
            question('q_mid', askIf: {'q_top': 'yes'}),
            question('q_top'),
          ],
          evidence: [
            row({'q_follow': 'yes'}, rulesOut: ['a']),
          ],
        );

        test('opens its first gate, then each in turn', () {
          expect(asked(step(chain)), 'q_top');
          expect(asked(step(chain, answers: {'q_top': 'yes'})), 'q_mid');
          expect(
            asked(step(chain, answers: {'q_top': 'yes', 'q_mid': 'yes'})),
            'q_follow',
          );
          expect(
            outcomeOf(
              step(
                chain,
                answers: {'q_top': 'yes', 'q_mid': 'yes', 'q_follow': 'yes'},
              ),
            ).band,
            soon,
          );
        });

        test('opens nothing once a gate anywhere on the way is answered '
            'otherwise or unsure', () {
          for (final (answers, unsure) in [
            ({'q_top': 'no'}, <String>{}),
            ({'q_top': 'yes', 'q_mid': 'no'}, <String>{}),
            (<String, String>{}, {'q_top'}),
            ({'q_top': 'yes'}, {'q_mid'}),
          ]) {
            final o = outcomeOf(step(chain, answers: answers, unsure: unsure));
            expect(o.band, today, reason: '$answers $unsure');
            expect(o.capped, isFalse, reason: '$answers $unsure');
          }
        });

        test('stops at a gate already answered, by tap or by extraction', () {
          // q_mid filled from what was typed, though q_top was never
          // asked: q_follow can be asked now.
          expect(asked(step(chain, answers: {'q_mid': 'yes'})), 'q_follow');
        });

        test('opens the shared gate of a diamond: two gates on its way that '
            'both need it answered the same way', () {
          final diamond = table(
            causes: [
              cause('a', band: today),
              cause('b', band: soon),
            ],
            questions: [
              question('q_follow', askIf: {'q_left': 'yes', 'q_right': 'yes'}),
              question('q_left', askIf: {'q_top': 'yes'}),
              question('q_right', askIf: {'q_top': 'yes'}),
              question('q_top'),
            ],
            evidence: [
              row({'q_follow': 'yes'}, rulesOut: ['a']),
            ],
          );
          expect(asked(step(diamond)), 'q_top');
          expect(asked(step(diamond, answers: {'q_top': 'yes'})), 'q_left');
          expect(
            asked(step(diamond, answers: {'q_top': 'yes', 'q_left': 'yes'})),
            'q_right',
          );
          expect(step(diamond, answers: {'q_top': 'no'}), isA<EngineOutcome>());
        });

        test('opens nothing when the way needs one gate answered two ways', () {
          // q_follow needs q_mid: yes and q_side: yes; q_mid waits on
          // q_top: yes, q_side on q_top: no.
          final clash = table(
            causes: [
              cause('a', band: today),
              cause('b', band: soon),
            ],
            questions: [
              question('q_follow', askIf: {'q_mid': 'yes', 'q_side': 'yes'}),
              question('q_mid', askIf: {'q_top': 'yes'}),
              question('q_side', askIf: {'q_top': 'no'}),
              question('q_top'),
            ],
            evidence: [
              row({'q_follow': 'yes'}, rulesOut: ['a']),
            ],
          );
          expect(step(clash), isA<EngineOutcome>());
        });
      });
    });

    test('an answered question is never asked again', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
          cause('c', band: care),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a', 'b']),
          row({'q1': 'no'}, rulesOut: ['c']),
          row({'q2': 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(p)), 'q1');
      expect(asked(step(p, answers: {'q1': 'no'})), 'q2');
      expect(step(p, answers: {'q1': 'no', 'q2': 'no'}), isA<EngineOutcome>());
    });

    test('an unsure question is never asked again', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [question('q1'), question('q2')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['a']),
          row({'q2': 'yes'}, rulesOut: ['b']),
        ],
      );
      expect(asked(step(p)), 'q1');
      expect(asked(step(p, unsure: {'q1'})), 'q2');
      expect(step(p, unsure: {'q1', 'q2'}), isA<EngineOutcome>());
    });
  });

  group('rule 6: which open question', () {
    test('one that could rule out a must-not-miss cause comes first', () {
      final p = table(
        causes: [
          cause('m', band: today, mustNotMiss: true),
          cause('b', band: soon),
          cause('c', band: care),
          cause('d', band: care, service: 'home'),
        ],
        questions: [question('q_many'), question('q_mnm')],
        evidence: [
          row({'q_many': 'yes'}, rulesOut: ['b', 'c']),
          row({'q_many': 'no'}, rulesOut: ['d']),
          row({'q_mnm': 'no'}, rulesOut: ['m']),
        ],
      );
      // q_many leaves at most 3 causes, q_mnm 4, yet q_mnm goes first.
      expect(asked(step(p)), 'q_mnm');
      // With m gone, the rest are compared on their worst answer.
      expect(asked(step(p, answers: {'q_mnm': 'no'})), 'q_many');
    });

    group('so does a gate on the way to one, at any depth (#70)', () {
      // m, must-not-miss, goes only through q_mnm, behind [gates]. q_mild
      // comes first in the file and its worst answer leaves fewer causes
      // than a gate's, but it goes only towards milder causes.
      Presentation behind(List<Question> gates, Map<String, String> askIf) =>
          table(
            causes: [
              cause('m', band: today, mustNotMiss: true),
              cause('a', band: care),
              cause('b', band: care, service: 'home'),
            ],
            questions: [
              question('q_mild'),
              ...gates,
              question('q_mnm', askIf: askIf),
            ],
            evidence: [
              row({'q_mild': 'yes'}, rulesOut: ['a']),
              row({'q_mild': 'no'}, rulesOut: ['b']),
              row({'q_mnm': 'no'}, rulesOut: ['m']),
            ],
          );

      test('one gate', () {
        final p = behind([question('q_gate')], {'q_gate': 'yes'});
        expect(asked(step(p)), 'q_gate');
        expect(asked(step(p, answers: {'q_gate': 'yes'})), 'q_mnm');
        expect(
          asked(step(p, answers: {'q_gate': 'yes', 'q_mnm': 'no'})),
          'q_mild',
        );
        // With the way closed, the gate leads nowhere.
        expect(asked(step(p, answers: {'q_gate': 'no'})), 'q_mild');
        expect(asked(step(p, unsure: {'q_gate'})), 'q_mild');
      });

      test('a chain two deep', () {
        final p = behind(
          [
            question('q_top'),
            question('q_mid', askIf: {'q_top': 'yes'}),
          ],
          {'q_mid': 'yes'},
        );
        expect(asked(step(p)), 'q_top');
        expect(asked(step(p, answers: {'q_top': 'yes'})), 'q_mid');
        expect(
          asked(step(p, answers: {'q_top': 'yes', 'q_mid': 'yes'})),
          'q_mnm',
        );
        expect(
          asked(
            step(p, answers: {'q_top': 'yes', 'q_mid': 'yes', 'q_mnm': 'no'}),
          ),
          'q_mild',
        );
        // A gate anywhere on the way answered otherwise closes it.
        expect(asked(step(p, answers: {'q_top': 'no'})), 'q_mild');
        expect(
          asked(step(p, answers: {'q_top': 'yes', 'q_mid': 'no'})),
          'q_mild',
        );
        // A gate already answered, here by extraction, isn't followed.
        expect(asked(step(p, answers: {'q_mid': 'yes'})), 'q_mnm');
      });

      test('but not a gate towards milder causes only', () {
        final p = table(
          causes: [
            cause('m', band: today, mustNotMiss: true),
            cause('a', band: care),
            cause('b', band: care, service: 'home'),
          ],
          questions: [
            question('q_gate'),
            question('q_mild', askIf: {'q_gate': 'yes'}),
            question('q_mnm'),
          ],
          evidence: [
            row({'q_mild': 'yes'}, rulesOut: ['a']),
            row({'q_mild': 'no'}, rulesOut: ['b']),
            row({'q_mnm': 'yes'}, rulesOut: ['m']),
          ],
        );
        // Both leave three causes at worst, and q_gate is first in the file.
        expect(asked(step(p)), 'q_mnm');
      });

      test('within the group, the worst answer and then file order still '
          'decide', () {
        Presentation p(List<Evidence> direct) => table(
          causes: [
            cause('m1', band: today, mustNotMiss: true),
            cause('m2', band: soon, mustNotMiss: true),
            cause('c', band: care),
          ],
          questions: [
            question('q_gate'),
            question('q_behind', askIf: {'q_gate': 'yes'}),
            question('q_direct'),
          ],
          evidence: [
            row({'q_behind': 'yes'}, rulesOut: ['m1']),
            ...direct,
          ],
        );
        // q_direct leaves two causes whatever the answer, the gate three.
        expect(
          asked(
            step(
              p([
                row({'q_direct': 'yes'}, rulesOut: ['m1']),
                row({'q_direct': 'no'}, rulesOut: ['m2']),
              ]),
            ),
          ),
          'q_direct',
        );
        // Both leave three at worst: the gate is first in the file.
        expect(
          asked(
            step(
              p([
                row({'q_direct': 'yes'}, rulesOut: ['m1']),
              ]),
            ),
          ),
          'q_gate',
        );
      });
    });

    test('takes the one whose worst answer leaves the fewest causes', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
          cause('c', band: care),
          cause('d', band: care, service: 'home'),
        ],
        questions: [question('q_one'), question('q_two')],
        evidence: [
          row({'q_one': 'yes'}, rulesOut: ['a']),
          row({'q_two': 'yes'}, rulesOut: ['a', 'b']),
          row({'q_two': 'no'}, rulesOut: ['c']),
        ],
      );
      expect(asked(step(p)), 'q_two');
    });

    test('judges by the worst answer, not the best', () {
      final p = table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
          cause('c', band: care),
          cause('d', band: care, service: 'home'),
        ],
        questions: [question('q_lucky'), question('q_even')],
        evidence: [
          row({'q_lucky': 'yes'}, rulesOut: ['b', 'c', 'd']),
          row({'q_even': 'yes'}, rulesOut: ['c', 'd']),
          row({'q_even': 'no'}, rulesOut: ['a', 'b']),
        ],
      );
      // q_lucky leaves 1 cause at best but 4 at worst; q_even leaves 2 either
      // way.
      expect(asked(step(p)), 'q_even');
    });

    test('compares worst answers within the must-not-miss group too', () {
      final p = table(
        causes: [
          cause('m1', band: today, mustNotMiss: true),
          cause('m2', band: soon, mustNotMiss: true),
          cause('c', band: care),
        ],
        questions: [question('q_a'), question('q_b'), question('q_c')],
        evidence: [
          row({'q_a': 'yes'}, rulesOut: ['m1']),
          row({'q_b': 'yes'}, rulesOut: ['m1']),
          row({'q_b': 'no'}, rulesOut: ['m2']),
          row({'q_c': 'yes'}, rulesOut: ['c', 'm1']),
          row({'q_c': 'no'}, rulesOut: ['c', 'm2']),
        ],
      );
      // q_c leaves one cause whatever the answer; q_b two; q_a three.
      expect(asked(step(p)), 'q_c');
    });

    test('ties go to file order', () {
      Presentation ordered(List<String> ids) => table(
        causes: [
          cause('a', band: today),
          cause('b', band: soon),
        ],
        questions: [for (final id in ids) question(id)],
        evidence: [
          for (final id in ids) row({id: 'yes'}, rulesOut: ['a']),
        ],
      );
      expect(asked(step(ordered(['q_x', 'q_y']))), 'q_x');
      expect(asked(step(ordered(['q_y', 'q_x']))), 'q_y');
    });
  });

  group('asking again (C6)', () {
    final p = table(
      causes: [
        cause('a', band: today),
        cause('b', band: soon),
      ],
      questions: [question('q1'), question('q2')],
      evidence: [
        row({'q1': 'yes'}, rulesOut: ['a']),
        row({'q2': 'yes'}, rulesOut: ['a']),
      ],
    );

    test('an uncertain answer, left out, is asked again', () {
      expect(asked(step(p, shown: 0)), 'q1');
      expect(asked(step(p, shown: 1)), 'q1');
    });

    test('nothing matched after the first answer: the same question again', () {
      final answers = {'q1': 'no'};
      expect(asked(step(p, answers: answers, shown: 1)), 'q2');
      expect(asked(step(p, answers: answers, shown: 2)), 'q2');
    });

    test('still uncertain after asking again, it is unsure and the engine '
        'moves on', () {
      expect(asked(step(p, unsure: {'q1'}, shown: 2)), 'q2');
    });
  });

  group('rule 7: the outcome', () {
    test('band is the most urgent remaining', () {
      final p = table(
        causes: [
          cause('c', band: care),
          cause('t', band: today),
          cause('s', band: soon),
        ],
        questions: [],
      );
      expect(outcomeOf(step(p)).band, today);
    });

    group('lead cause in that band (D4)', () {
      Presentation leads(List<Differential> causes) => table(
        causes: causes,
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, supports: ['y']),
          row({'q1': 'no'}, supports: ['x']),
        ],
      );

      test('must-not-miss first, over points', () {
        final p = leads([
          cause('y', band: today, service: 'y_svc', test: 'Test y'),
          cause(
            'm',
            band: today,
            service: 'm_svc',
            test: 'Test m',
            mustNotMiss: true,
          ),
        ]);
        final o = outcomeOf(step(p, answers: {'q1': 'yes'}));
        expect(o.service, 'm_svc');
        expect(o.likelyTest?.en, 'Test m');
      });

      test('then most points', () {
        final p = leads([
          cause('x', band: today, service: 'x_svc', test: 'Test x'),
          cause('y', band: today, service: 'y_svc', test: 'Test y'),
        ]);
        final o = outcomeOf(step(p, answers: {'q1': 'yes'}));
        expect(o.service, 'y_svc');
        expect(o.likelyTest?.en, 'Test y');
        expect(outcomeOf(step(p, answers: {'q1': 'no'})).service, 'x_svc');
      });

      test('then file order', () {
        final p = leads([
          cause('first', band: today, service: 'first_svc'),
          cause('second', band: today, service: 'second_svc', test: 'T2'),
        ]);
        final o = outcomeOf(step(p, answers: {'q1': 'yes'}));
        expect(o.service, 'first_svc');
        expect(o.likelyTest, isNull);
      });

      test('only from the most urgent band', () {
        final p = leads([
          cause('y', band: care, service: 'home', mustNotMiss: true),
          cause('t', band: today, service: 't_svc'),
        ]);
        final o = outcomeOf(step(p, answers: {'q1': 'yes'}));
        expect(o.band, today);
        expect(o.service, 't_svc');
      });
    });

    test('warning signs of every remaining cause, without repeats (D6)', () {
      final p = table(
        causes: [
          cause('a', band: today, signs: ['s1', 's2']),
          cause('b', band: soon, signs: ['s2', 's3']),
          cause('c', band: soon, signs: ['s4']),
        ],
        questions: [question('q1')],
        evidence: [
          row({'q1': 'yes'}, rulesOut: ['c']),
        ],
      );
      expect(en(outcomeOf(step(p, answers: {'q1': 'yes'})).warningSigns), [
        's1',
        's2',
        's3',
      ]);
    });

    group('possible-cause ids (D9)', () {
      final p = table(
        causes: [
          cause('p1', band: soon),
          cause('p2', band: soon),
          cause('p3', band: soon),
          cause('m', band: care, mustNotMiss: true),
          cause('p4', band: soon),
        ],
        questions: [question('q1'), question('q2'), question('q_out')],
        evidence: [
          row({'q1': 'yes'}, supports: ['p2', 'p3']),
          row({'q2': 'yes'}, supports: ['p2']),
          row({'q_out': 'yes'}, rulesOut: ['p1', 'p2', 'p3', 'p4']),
          row({'q_out': 'no'}, rulesOut: ['p2', 'p3', 'p4']),
        ],
      );

      test('at most three: must-not-miss, then points, then file order', () {
        final o = outcomeOf(
          step(p, answers: {'q1': 'yes', 'q2': 'yes'}, unsure: {'q_out'}),
        );
        expect(o.possibleCauseIds, ['m', 'p2', 'p3']);
      });

      test('file order among causes on equal points', () {
        final o = outcomeOf(step(p, unsure: {'q_out'}));
        expect(o.possibleCauseIds, ['m', 'p1', 'p2']);
      });

      test('two causes left: both', () {
        final o = outcomeOf(step(p, answers: {'q_out': 'no'}));
        expect(o.possibleCauseIds, ['m', 'p1']);
      });

      test('none when only one cause is left', () {
        final o = outcomeOf(step(p, answers: {'q_out': 'yes'}));
        expect(o.possibleCauseIds, isEmpty);
        expect(en(o.warningSigns), ['Sign m']);
      });
    });

    group('possible-cause ids where causes of one disease share a name '
        '(D9)', () {
      // Flu is one disease in three causes, as a table splits a disease by
      // what changes the band. Each other cause has a name of its own.
      Presentation flu({
        bool named = true,
        List<String> otherCommonCauses = const [],
      }) => table(
        causes: [
          cause('flu_mild', name: named ? 'Flu' : null, band: care),
          cause('flu_risk', name: named ? 'Flu' : null, band: soon),
          cause('flu_old', name: named ? 'Flu' : null, band: today),
          cause('tb', band: soon, mustNotMiss: true),
          cause('asthma', band: soon),
          cause('croup', band: soon),
        ],
        questions: [question('q_flu'), question('q_out')],
        evidence: [
          row({'q_flu': 'yes'}, supports: ['flu_risk', 'flu_old']),
          row({'q_out': 'yes'}, rulesOut: ['tb', 'asthma', 'croup']),
          row({'q_out': 'no'}, rulesOut: ['asthma', 'croup']),
        ],
        otherCommonCauses: otherCommonCauses,
      );
      final p = flu();

      test('the first cause of each name: a second and a third cause of one '
          'disease never push another disease off', () {
        final o = outcomeOf(step(p, unsure: {'q_flu', 'q_out'}));
        expect(o.possibleCauseIds, ['tb', 'flu_mild', 'asthma']);
        // With a label of its own for each cause, flu fills the line.
        final apart = outcomeOf(
          step(flu(named: false), unsure: {'q_flu', 'q_out'}),
        );
        expect(apart.possibleCauseIds, ['tb', 'flu_mild', 'flu_risk']);
      });

      test('the cause kept for a name is the first in the engine\'s order: '
          'must-not-miss, then points, then file order', () {
        final o = outcomeOf(
          step(p, answers: {'q_flu': 'yes'}, unsure: {'q_out'}),
        );
        expect(o.possibleCauseIds, ['tb', 'flu_risk', 'asthma']);
      });

      test('two diseases left, one of them in three causes: two ids', () {
        final o = outcomeOf(
          step(p, answers: {'q_out': 'no'}, unsure: {'q_flu'}),
        );
        expect(o.possibleCauseIds, ['tb', 'flu_mild']);
      });

      test('none when every cause left is one disease, though three causes '
          'are left: one name would read as a conclusion (D3)', () {
        final o = outcomeOf(
          step(p, answers: {'q_out': 'yes'}, unsure: {'q_flu'}),
        );
        expect(o.possibleCauseIds, isEmpty);
        // The card is still built from all three.
        expect(o.band, today);
        expect(en(o.warningSigns), [
          'Sign flu_mild',
          'Sign flu_risk',
          'Sign flu_old',
        ]);
      });

      test('an other common cause is counted and never returned: with one '
          'disease left, that disease\'s first cause alone', () {
        final withOther = flu(otherCommonCauses: ['Allergy']);
        final o = outcomeOf(
          step(withOther, answers: {'q_out': 'yes'}, unsure: {'q_flu'}),
        );
        expect(o.possibleCauseIds, ['flu_mild']);
        final byPoints = outcomeOf(
          step(withOther, answers: {'q_out': 'yes', 'q_flu': 'yes'}),
        );
        expect(byPoints.possibleCauseIds, ['flu_risk']);
      });

      test('other common causes change no id where two names are left, and '
          'never add a fourth', () {
        for (final others in [
          ['Allergy'],
          ['Allergy', 'Smoke'],
        ]) {
          final withOthers = flu(otherCommonCauses: others);
          expect(
            outcomeOf(step(withOthers, unsure: {'q_flu', 'q_out'}))
                .possibleCauseIds,
            ['tb', 'flu_mild', 'asthma'],
          );
          expect(
            outcomeOf(
              step(withOthers, answers: {'q_out': 'no'}, unsure: {'q_flu'}),
            ).possibleCauseIds,
            ['tb', 'flu_mild'],
          );
        }
      });

      test('an other common cause under the name of the one disease left '
          'adds no name, so none', () {
        // The bundler refuses such a table; the engine still shows no
        // single name.
        final same = flu(otherCommonCauses: ['Flu']);
        final o = outcomeOf(
          step(same, answers: {'q_out': 'yes'}, unsure: {'q_flu'}),
        );
        expect(o.possibleCauseIds, isEmpty);
      });

      test('shared names and other common causes change the ids and nothing '
          'else: every question, band, service, test and warning sign is as '
          'with a label for each cause (T4)', () {
        String withoutIds(EngineStep s) =>
            describeStep(s).replaceAll(RegExp(r'causes=\[[^\]]*\] '), '');
        final plain = flu(named: false);
        final variants = [
          p,
          flu(otherCommonCauses: ['Allergy']),
          flu(named: false, otherCommonCauses: ['Allergy', 'Smoke']),
        ];
        const states = ['', 'yes', 'no', 'unsure'];
        var outcomes = 0;
        for (final a in states) {
          for (final b in states) {
            for (final shown in [0, 1, 2, 8]) {
              final answers = {
                if (a == 'yes' || a == 'no') 'q_flu': a,
                if (b == 'yes' || b == 'no') 'q_out': b,
              };
              final unsure = {
                if (a == 'unsure') 'q_flu',
                if (b == 'unsure') 'q_out',
              };
              final expected = step(
                plain,
                answers: answers,
                unsure: unsure,
                shown: shown,
              );
              if (expected is EngineOutcome) outcomes++;
              for (final variant in variants) {
                expect(
                  withoutIds(
                    step(
                      variant,
                      answers: answers,
                      unsure: unsure,
                      shown: shown,
                    ),
                  ),
                  withoutIds(expected),
                  reason: 'q_flu "$a", q_out "$b", $shown shown',
                );
              }
            }
          }
        }
        expect(outcomes, greaterThan(0));
        // The check is not empty: the ids themselves do differ.
        expect(
          describeStep(step(p, unsure: {'q_flu', 'q_out'})),
          isNot(describeStep(step(plain, unsure: {'q_flu', 'q_out'}))),
        );
      });
    });

    group('at the cap, when answers still possible could leave no cause, '
        'weighs the not-covered card (C10, C11, #52)', () {
      // The issue's example (#39): only viral (self_care at the OPD) is
      // left, and long_fever, which would rule it out, hasn't been asked.
      final fever = table(
        causes: [
          cause('dengue', band: today, mustNotMiss: true, test: 'Blood count'),
          cause('viral', band: care),
        ],
        questions: [question('bleeding'), question('long_fever')],
        evidence: [
          row({'bleeding': 'no'}, rulesOut: ['dengue']),
          row({'long_fever': 'yes'}, rulesOut: ['viral']),
        ],
        cap: 1,
      );
      const onlyViral = {'bleeding': 'no'};

      test('only viral left and long_fever not asked: the not-covered band, '
          'service and test, and both sets of warning signs', () {
        for (final notCoveredBand in [soon, today]) {
          final s = step(
            fever,
            answers: onlyViral,
            shown: 1,
            notCoveredBand: notCoveredBand,
            notCoveredService: 'general',
          );
          // Never NotCovered: a cause still fits.
          expect(s, isA<EngineOutcome>());
          final o = outcomeOf(s);
          expect(o.capped, isTrue);
          expect(o.band, notCoveredBand);
          expect(o.service, 'general');
          expect(o.likelyTest?.en, 'Not-covered test');
          expect(en(o.warningSigns), ['Sign viral', 'Not-covered sign']);
          expect(o.possibleCauseIds, isEmpty);
        }
      });

      test('no possible-cause ids while the not-covered card is weighed, '
          'whatever other common causes the table lists (D9)', () {
        // The same table with an other common cause. With one disease left
        // it would make a second name, and at the cap it must not: the
        // not-covered card names nothing.
        final withOther = table(
          causes: fever.differentials,
          questions: fever.questions,
          evidence: fever.evidence,
          cap: 1,
          otherCommonCauses: ['Another fever'],
        );
        final capped = outcomeOf(step(withOther, answers: onlyViral, shown: 1));
        expect(capped.capped, isTrue);
        expect(capped.possibleCauseIds, isEmpty);
        // Once long_fever is answered the cap no longer ends the interview,
        // and the one cause left is named beside the other common cause.
        final settled = outcomeOf(
          step(
            withOther,
            answers: {...onlyViral, 'long_fever': 'no'},
            shown: 1,
          ),
        );
        expect(settled.capped, isFalse);
        expect(settled.possibleCauseIds, ['viral']);
        // Every cause ruled out is still the not-covered card (rule 4).
        expect(
          step(
            withOther,
            answers: {...onlyViral, 'long_fever': 'yes'},
            shown: 1,
          ),
          isA<NotCovered>(),
        );
      });

      test('a not-covered band no more urgent: the lead cause keeps service '
          'and test, and the warning signs still add up', () {
        // Only dengue left, and bleeding could still rule it out: today beats
        // the not-covered see_doctor_soon.
        final o = outcomeOf(
          step(
            fever,
            answers: {'long_fever': 'yes'},
            shown: 1,
            notCoveredService: 'general',
          ),
        );
        expect(o.capped, isTrue);
        expect(o.band, today);
        expect(o.service, 'opd');
        expect(o.likelyTest?.en, 'Blood count');
        expect(en(o.warningSigns), ['Sign dengue', 'Not-covered sign']);

        // A tie keeps the causes' band, so the lead cause's service and test.
        final tie = outcomeOf(
          step(
            fever,
            answers: onlyViral,
            shown: 1,
            notCoveredBand: care,
            notCoveredService: 'general',
          ),
        );
        expect(tie.band, care);
        expect(tie.service, 'opd');
        expect(tie.likelyTest, isNull);
        expect(en(tie.warningSigns), ['Sign viral', 'Not-covered sign']);
      });

      test('causes on different bands too, and no possible causes even with '
          'two left (D9)', () {
        final p = table(
          causes: [
            cause('a', band: soon, service: 'clinic', test: 'Test a'),
            cause('b', band: care, service: 'home'),
          ],
          questions: [question('q1'), question('q2')],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q2': 'yes'}, rulesOut: ['b']),
          ],
          cap: 2,
        );
        final o = outcomeOf(
          step(p, shown: 2, notCoveredBand: today, notCoveredService: 'gen'),
        );
        expect(o.capped, isTrue);
        expect(o.band, today);
        expect(o.service, 'gen');
        expect(o.likelyTest?.en, 'Not-covered test');
        expect(en(o.warningSigns), ['Sign a', 'Sign b', 'Not-covered sign']);
        expect(o.possibleCauseIds, isEmpty);

        // The not-covered band less urgent: the causes' band and lead cause,
        // the not-covered card's signs, and still no possible causes.
        final less = outcomeOf(step(p, shown: 2, notCoveredBand: care));
        expect(less.band, soon);
        expect(less.service, 'clinic');
        expect(less.likelyTest?.en, 'Test a');
        expect(en(less.warningSigns), ['Sign a', 'Sign b', 'Not-covered sign']);
        expect(less.possibleCauseIds, isEmpty);
      });

      test(
        'a warning sign the not-covered card shares is listed once (D6)',
        () {
          final p = table(
            causes: [
              cause(
                'viral',
                band: care,
                signs: ['Fever past 3 days', 'Shared'],
              ),
            ],
            questions: [question('long_fever')],
            evidence: [
              row({'long_fever': 'yes'}, rulesOut: ['viral']),
            ],
            cap: 1,
          );
          final o = outcomeOf(
            step(p, shown: 1, notCoveredSigns: ['Shared', 'Not-covered sign']),
          );
          expect(en(o.warningSigns), [
            'Fever past 3 days',
            'Shared',
            'Not-covered sign',
          ]);
        },
      );

      test('follows a gate that is still open to a row that could rule out '
          'the last cause', () {
        final p = table(
          causes: [cause('a', band: care)],
          questions: [
            question('q_gate'),
            question('q_follow', askIf: {'q_gate': 'yes'}),
          ],
          evidence: [
            row({'q_follow': 'yes'}, rulesOut: ['a']),
          ],
          cap: 1,
        );
        final o = outcomeOf(step(p, shown: 1));
        expect(o.capped, isTrue);
        expect(o.band, soon);
        expect(en(o.warningSigns), ['Sign a', 'Not-covered sign']);
      });

      test('and to a row behind a chain of gates two deep (#55)', () {
        final p = table(
          causes: [cause('a', band: care)],
          questions: [
            question('g1'),
            question('g2', askIf: {'g1': 'yes'}),
            question('f', askIf: {'g2': 'yes'}),
          ],
          evidence: [
            row({'f': 'yes'}, rulesOut: ['a']),
          ],
          cap: 1,
        );
        for (final answers in [
          <String, String>{},
          {'g1': 'yes'},
          {'g1': 'yes', 'g2': 'yes'},
        ]) {
          final o = outcomeOf(step(p, answers: answers, shown: 1));
          expect(o.capped, isTrue, reason: '$answers');
          expect(o.band, soon, reason: '$answers');
          expect(en(o.warningSigns), [
            'Sign a',
            'Not-covered sign',
          ], reason: '$answers');
        }
      });

      test('and to rows that reach one gate twice with the same answer: a '
          'diamond, or a row naming its own question\'s gate (#55)', () {
        final cases = <String, Presentation>{
          'diamond': table(
            causes: [cause('a', band: care)],
            questions: [
              question('q_top'),
              question('q_left', askIf: {'q_top': 'yes'}),
              question('q_right', askIf: {'q_top': 'yes'}),
              question('f', askIf: {'q_left': 'yes', 'q_right': 'yes'}),
            ],
            evidence: [
              row({'f': 'yes'}, rulesOut: ['a']),
            ],
            cap: 1,
          ),
          'own gate': table(
            causes: [cause('a', band: care)],
            questions: [
              question('g'),
              question('f', askIf: {'g': 'yes'}),
            ],
            evidence: [
              row({'g': 'yes', 'f': 'yes'}, rulesOut: ['a']),
            ],
            cap: 1,
          ),
        };
        for (final MapEntry(key: name, value: p) in cases.entries) {
          final o = outcomeOf(step(p, shown: 1));
          expect(o.capped, isTrue, reason: name);
          expect(o.band, soon, reason: name);
          expect(en(o.warningSigns), [
            'Sign a',
            'Not-covered sign',
          ], reason: name);
        }
      });

      test('the review of #61: three self_care causes at the cap, two behind '
          'opposite answers to one gate, stay self_care (#55)', () {
        // No answers the buttons could give rule out all three: q1 needs
        // h: yes, q2 needs h: no. So nothing could change the shared band,
        // no question is open, and the cap isn't what ends it.
        final p = table(
          causes: [
            cause('a', band: care),
            cause('b', band: care),
            cause('c', band: care),
          ],
          questions: [
            question('h'),
            question('q1', askIf: {'h': 'yes'}),
            question('q2', askIf: {'h': 'no'}),
            question('q3'),
          ],
          evidence: [
            row({'q1': 'yes'}, rulesOut: ['a']),
            row({'q2': 'yes'}, rulesOut: ['b']),
            row({'q3': 'yes'}, rulesOut: ['c']),
          ],
          cap: 1,
        );
        final o = outcomeOf(
          step(
            p,
            shown: 1,
            notCoveredBand: today,
            notCoveredService: 'general',
          ),
        );
        expect(o.band, care);
        expect(o.service, 'opd');
        expect(o.likelyTest, isNull);
        expect(en(o.warningSigns), ['Sign a', 'Sign b', 'Sign c']);
        expect(o.possibleCauseIds, ['a', 'b', 'c']);
        expect(o.capped, isFalse);
      });

      group('not when answers still possible can\'t leave no cause: the cap '
          'ends as before', () {
        // Each table is capped with a and b left, a's band the most urgent,
        // and a not-covered band that would win if it were weighed.
        final cases =
            <String, (Presentation, Map<String, String>, Set<String>)>{
              'rows that contradict one another': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [question('q1')],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q1': 'no'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {},
                const {},
              ),
              'a cause no row rules out': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [question('q1')],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                  ],
                  cap: 1,
                ),
                const {},
                const {},
              ),
              'a row contradicted by an answer held': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [question('q1'), question('q2'), question('q3')],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q2': 'yes', 'q3': 'yes'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {'q3': 'no'},
                const {},
              ),
              'a row needing an unsure question': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [question('q1'), question('q2')],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q2': 'yes'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {},
                const {'q2'},
              ),
              'a row behind a gate answered otherwise': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [
                    question('q1'),
                    question('q_gate'),
                    question('q_follow', askIf: {'q_gate': 'yes'}),
                  ],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q_follow': 'yes'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {'q_gate': 'no'},
                const {},
              ),
              'a row behind a gate two levels up answered otherwise (#55)': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [
                    question('q1'),
                    question('q_top'),
                    question('q_mid', askIf: {'q_top': 'yes'}),
                    question('q_follow', askIf: {'q_mid': 'yes'}),
                  ],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q_follow': 'yes'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {'q_top': 'no'},
                const {},
              ),
              'rows behind opposite answers to one gate (#55, review of #61)': (
                table(
                  causes: [
                    cause('a', band: soon),
                    cause('b', band: care),
                  ],
                  questions: [
                    question('h'),
                    question('q1', askIf: {'h': 'yes'}),
                    question('q2', askIf: {'h': 'no'}),
                  ],
                  evidence: [
                    row({'q1': 'yes'}, rulesOut: ['a']),
                    row({'q2': 'yes'}, rulesOut: ['b']),
                  ],
                  cap: 1,
                ),
                const {},
                const {},
              ),
            };

        for (final MapEntry(key: name, value: (p, answers, unsure))
            in cases.entries) {
          test(name, () {
            final o = outcomeOf(
              step(
                p,
                answers: answers,
                unsure: unsure,
                shown: 1,
                notCoveredBand: today,
                notCoveredService: 'general',
              ),
            );
            expect(o.capped, isTrue);
            expect(o.band, soon);
            expect(o.service, 'opd');
            expect(en(o.warningSigns), ['Sign a', 'Sign b']);
            expect(o.possibleCauseIds, ['a', 'b']);
          });
        }
      });

      test('a stop the cap did not cause never weighs it', () {
        // long_fever answered no: nothing left could rule viral out.
        final o = outcomeOf(
          step(
            fever,
            answers: {...onlyViral, 'long_fever': 'no'},
            shown: 2,
            notCoveredBand: today,
          ),
        );
        expect(o.capped, isFalse);
        expect(o.band, care);
        expect(en(o.warningSigns), ['Sign viral']);
      });

      test('the card builder shows it as a capped outcome card: the '
          'not-covered service\'s facilities, no possible causes, not the '
          'not-covered card', () {
        final p = table(
          id: fever.id,
          causes: fever.differentials,
          questions: fever.questions,
          evidence: fever.evidence,
          cap: fever.questionCap,
          showPossibleCauses: true,
        );
        final content = bundle(
          [p],
          directory: [
            facility('f_opd', ['opd']),
            facility('f_general', ['general']),
          ],
          notCoveredService: 'general',
        );
        final o = outcomeOf(
          TableDifferentialEngine(content).next(
            EngineInput(
              presentationId: p.id,
              answers: onlyViral,
              ageBand: AgeBand.age18To64,
              sex: Sex.female,
              questionsShown: 1,
            ),
          ),
        );
        final card = ContentCardBuilder(content)
            .outcome(presentation: p, result: o, answers: onlyViral);
        expect(card.band, soon);
        expect(card.service, 'general');
        expect([for (final f in card.facilities) f.id], ['f_general']);
        expect(card.likelyTest?.en, 'Not-covered test');
        expect(en(card.warningSigns), ['Sign viral', 'Not-covered sign']);
        expect(card.possibleCauses, isEmpty);
        expect(card.capped, isTrue);
        expect(card.notCovered, isFalse);
      });
    });
  });

  group('the sample bundle', () {
    final engine = TableDifferentialEngine(sampleContent());

    EngineStep sample(
      Map<String, String> answers, {
      AgeBand ageBand = AgeBand.age18To64,
    }) => engine.next(
      EngineInput(
        presentationId: 'sample_fever',
        answers: answers,
        ageBand: ageBand,
        sex: Sex.male,
        questionsShown: answers.length,
      ),
    );

    test('screens first, then the must-not-miss rule-out', () {
      expect(asked(sample({})), 'q_screen_bleeding');
      expect(asked(sample({'q_screen_bleeding': 'no'})), 'q_days');
    });

    test('a short fever rules out the must-not-miss cause', () {
      final o = outcomeOf(
        sample({'q_screen_bleeding': 'no', 'q_days': 'under_3'}),
      );
      expect(o.band, care);
      expect(en(o.warningSigns), ['Sample warning B']);
      expect(o.possibleCauseIds, isEmpty);
    });

    test('a long fever opens the rash question', () {
      expect(
        asked(sample({'q_screen_bleeding': 'no', 'q_days': '3_plus'})),
        'q_rash',
      );
      final o = outcomeOf(
        sample({'q_screen_bleeding': 'no', 'q_days': '3_plus', 'q_rash': 'no'}),
      );
      expect(o.band, today);
      expect(o.service, 'opd');
      expect(o.likelyTest?.en, 'Sample test');
      expect(en(o.warningSigns), ['Sample warning A', 'Sample warning B']);
      expect(o.possibleCauseIds, ['cause_a', 'cause_b']);
    });

    test('a child keeps the cause for under-5s', () {
      final o = outcomeOf(
        sample({
          'q_screen_bleeding': 'no',
          'q_days': '3_plus',
          'q_rash': 'no',
        }, ageBand: AgeBand.under5),
      );
      expect(o.possibleCauseIds, ['cause_a', 'cause_b', 'cause_c']);
    });
  });
}
