// The parser and safety check for a Gemini-written table (#160): it returns a
// table or throws a typed exception, and a table that fails any check is
// rejected whole.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/generated_table_exception.dart';
import 'package:suwa_maga/gemini/generated_table_limits.dart';
import 'package:suwa_maga/gemini/table_banned_terms.dart';
import 'package:suwa_maga/gemini/table_script.dart';

import 'generated_table_test_support.dart';

typedef L = GeneratedTableLimits;

void main() {
  group('the recorded replies', () {
    test('the English reply parses as recorded', () {
      final table = parseTable(englishReply());

      expect(table.language, AppLanguage.en);
      expect(table.causes, hasLength(6));
      expect(table.questions, hasLength(6));
      expect(table.evidence, hasLength(6));
      expect(table.causes.first.id, 'dvt');
      expect(table.causes.first.label, 'Deep vein thrombosis');
      expect(table.causes.first.mustNotMiss, isTrue);
      expect(table.causes.first.warningSigns, [
        'Swelling in one calf',
        'Red or discolored skin on the leg',
        'Leg feels warm to the touch',
      ]);
      expect(table.questions[3].answers.map((a) => (a.id, a.label)), [
        ('ans_act_yes', 'Yes'),
        ('ans_act_no', 'No'),
      ]);
    });

    test('a table keeps the band Gemini gave each cause', () {
      final table = parseTable(englishReply());

      expect(
        {for (final c in table.causes) c.id: c.band},
        {
          'dvt': UrgencyBand.emergency,
          'cellulitis': UrgencyBand.seeDoctorToday,
          'sciatica': UrgencyBand.seeDoctorSoon,
          'muscle_strain': UrgencyBand.selfCare,
          'peripheral_artery_disease': UrgencyBand.seeDoctorSoon,
          'joint_injury': UrgencyBand.selfCare,
        },
      );
    });

    test('the English reply rules out an emergency cause on a yes to the '
        'exercise question: the rule-out the floor exists for', () {
      final table = parseTable(englishReply());
      final row = table.evidence.singleWhere(
        (row) => row.questionId == 'q_activity',
      );

      expect(row.answerId, 'ans_act_yes');
      expect(row.rulesOut, contains('dvt'));
      expect(
        table.causes.singleWhere((c) => c.id == 'dvt').band,
        UrgencyBand.emergency,
      );
    });

    test('a reply without the question\'s short label, as both were '
        'recorded, gets the question text in its place', () {
      final table = parseTable(englishReply());

      for (final question in table.questions) {
        expect(question.label, question.text);
      }
    });

    test('a question as long as the limit, with no short label, gives a '
        'label four times the limit for one: the check screen must wrap '
        'it', () {
      final table = validTable();
      final text = 'Does it hurt ${'a' * (L.maxQuestionText - 14)}?';
      questionOf(table, 0)
        ..remove('label')
        ..['text'] = text;

      final question = parseTable(table).questions[0];

      expect(text.runes, hasLength(L.maxQuestionText));
      expect(question.label, text);
      expect(L.maxQuestionText, 4 * L.maxQuestionLabel);

      // A label that is given is held to its own limit.
      questionOf(table, 0)['label'] = 'a' * (L.maxQuestionLabel + 1);
      expect(
        () => parseTable(table),
        throwsFault(GeneratedTableFault.textTooLong, at: 'questions[0].label'),
      );
    });

    test('the Sinhala reply as recorded is rejected, first for a stray '
        'Latin "an" where Sinhala letters were lost', () {
      final reply = sinhalaReply();

      expect(latinInSinhalaReply.allMatches(reply), hasLength(2));
      expect(
        () => parseTable(reply, language: AppLanguage.si),
        throwsFault(
          GeneratedTableFault.wrongScript,
          at:
              'causes[2].warning_signs[0] holds Latin letters that are not '
              'an abbreviation',
        ),
      );
    });

    test('with the Latin taken out it is still rejected: three answer '
        'labels hold a Hangul syllable', () {
      final reply = sinhalaReplyWithoutLatin();

      expect(hangulInSinhalaReply.allMatches(reply), hasLength(3));
      expect(
        () => parseTable(reply, language: AppLanguage.si),
        throwsFault(
          GeneratedTableFault.wrongScript,
          at:
              'questions[1].answers[0].label holds a character that is not '
              'Sinhala text: U+B807',
        ),
      );
    });

    test('with the Hangul put right too it is still rejected: two vowel '
        'signs on one letter', () {
      final reply = sinhalaReplyWithoutLatinOrHangul();

      expect(twoVowelSignsInSinhalaReply.allMatches(reply), hasLength(1));
      expect(
        () => parseTable(reply, language: AppLanguage.si),
        throwsFault(
          GeneratedTableFault.wrongScript,
          at: 'questions[4].text holds two vowel signs on one letter: U+0DD3',
        ),
      );
    });

    test('6 of the 48 strings of the Sinhala reply are corrupt, and the '
        'script check finds each', () {
      final texts = textsOf(jsonDecode(sinhalaReply()) as Map<String, Object?>);

      expect(texts, hasLength(48));
      expect(
        {
          for (final MapEntry(key: where, value: text) in texts.entries)
            where: ?scriptFault(text, AppLanguage.si),
        },
        {
          'causes[2].warning_signs[0]':
              'holds Latin letters that are not an abbreviation of 2 to 5 '
              'capital letters or digits',
          'questions[1].answers[0].label':
              'holds a character that is not Sinhala text: U+B807',
          'questions[3].text':
              'holds Latin letters that are not an abbreviation of 2 to 5 '
              'capital letters or digits',
          'questions[3].answers[0].label':
              'holds a character that is not Sinhala text: U+B807',
          'questions[4].text': 'holds two vowel signs on one letter: U+0DD3',
          'questions[5].answers[0].label':
              'holds a character that is not Sinhala text: U+B807',
        },
      );
    });

    test('with all three put right, the rest of the Sinhala reply passes '
        'every check', () {
      final table = parseTable(
        sinhalaReplyRepaired(),
        language: AppLanguage.si,
      );

      expect(table.language, AppLanguage.si);
      expect(table.causes, hasLength(6));
      expect(table.questions, hasLength(6));
      expect(table.evidence, hasLength(6));
      // Sinhala conjuncts are written with the zero-width joiner.
      expect(table.causes[1].warningSigns.first, contains('\u{200D}'));
      // The same answer ids in every question: unique within a question.
      expect(
        table.questions.map((q) => [for (final a in q.answers) a.id]),
        everyElement(['yes', 'no']),
      );
    });

    test('a reply in the wrong language is rejected', () {
      expect(
        () => parseTable(englishReply(), language: AppLanguage.si),
        throwsFault(GeneratedTableFault.wrongScript, at: 'causes[0].label'),
      );
      expect(
        () => parseTable(englishReply(), language: AppLanguage.ta),
        throwsFault(GeneratedTableFault.wrongScript, at: 'causes[0].label'),
      );
      expect(
        () => parseTable(sinhalaReplyRepaired()),
        throwsFault(GeneratedTableFault.wrongScript, at: 'causes[0].label'),
      );
    });
  });

  test('the same reply gives the same table', () {
    final a = parseTable(englishReply());
    final b = parseTable(englishReply());

    expect(
      [for (final q in a.questions) (q.id, q.text, q.label)],
      [for (final q in b.questions) (q.id, q.text, q.label)],
    );
    expect(
      [for (final r in a.evidence) (r.questionId, r.answerId, '${r.rulesOut}')],
      [for (final r in b.evidence) (r.questionId, r.answerId, '${r.rulesOut}')],
    );
  });

  test('a table cannot be changed after it is checked', () {
    final table = parseTable(validTable());

    expect(() => table.causes.clear(), throwsUnsupportedError);
    expect(() => table.questions.clear(), throwsUnsupportedError);
    expect(() => table.evidence.clear(), throwsUnsupportedError);
    expect(
      () => table.causes.first.warningSigns.add('x'),
      throwsUnsupportedError,
    );
    expect(() => table.questions.first.answers.clear(), throwsUnsupportedError);
    expect(() => table.evidence.first.rulesOut.clear(), throwsUnsupportedError);
    expect(() => table.evidence.first.supports.clear(), throwsUnsupportedError);
  });

  group('covered', () {
    test('false is not-covered, whatever its lists hold', () {
      expect(
        () => parseTable({
          'covered': false,
          'causes': <Object?>[],
          'questions': <Object?>[],
          'evidence': <Object?>[],
        }),
        throwsFault(GeneratedTableFault.notCovered),
      );
      expect(
        () => parseTable({'covered': false}),
        throwsFault(GeneratedTableFault.notCovered),
      );
      expect(
        () => parseTable(validTable()..['covered'] = false),
        throwsFault(GeneratedTableFault.notCovered),
      );
    });

    test('false beside a key the schema does not have is malformed: the '
        'keys are checked first', () {
      for (final covered in [false, true]) {
        expect(
          () => parseTable(
            validTable()
              ..['covered'] = covered
              ..['extra'] = 1,
          ),
          throwsFault(
            GeneratedTableFault.malformed,
            at: 'the reply has a key the schema does not have',
          ),
        );
      }
    });

    test('must be true or false', () {
      for (final value in ['true', 1, null]) {
        expect(
          () => parseTable(validTable()..['covered'] = value),
          throwsFault(GeneratedTableFault.malformed, at: 'covered'),
        );
      }
      expect(
        () => parseTable(validTable()..remove('covered')),
        throwsFault(GeneratedTableFault.malformed, at: 'covered'),
      );
    });
  });

  group('shape: rejects', () {
    test('an empty reply', () {
      for (final raw in ['', '   ', '\n']) {
        expect(
          () => parseTable(raw),
          throwsFault(GeneratedTableFault.emptyReply),
        );
      }
    });

    test('text that is not JSON, without quoting it', () {
      const raw = 'Sorry, I cannot help with a sore kakula.';

      expect(
        () => parseTable(raw),
        throwsA(
          isA<GeneratedTableException>()
              .having((e) => e.fault, 'fault', GeneratedTableFault.malformed)
              .having((e) => e.message, 'message', isNot(contains('kakula'))),
        ),
      );
    });

    test('JSON that is not an object', () {
      for (final raw in ['[]', '"table"', '3', 'null']) {
        expect(
          () => parseTable(raw),
          throwsFault(GeneratedTableFault.malformed, at: 'the reply'),
        );
      }
    });

    test('a missing list', () {
      for (final key in ['causes', 'questions', 'evidence']) {
        expect(
          () => parseTable(validTable()..remove(key)),
          throwsFault(GeneratedTableFault.malformed, at: key),
        );
        expect(
          () => parseTable(validTable()..[key] = {'0': 'x'}),
          throwsFault(GeneratedTableFault.malformed, at: key),
        );
      }
    });

    test('a key the schema does not have, at any level', () {
      final changes = <String, void Function(Map<String, Object?>)>{
        'the reply': (t) => t['advice'] = 'Rest.',
        'causes[0]': (t) => causeOf(t, 0)['likely_test'] = 'A scan',
        'questions[0]': (t) => questionOf(t, 0)['ask_first'] = true,
        'questions[0].answers[1]': (t) => answerOf(t, 0, 1)['synonyms'] = ['x'],
        'evidence[1]': (t) => rowOf(t, 1)['when'] = <String, Object?>{},
      };

      for (final MapEntry(key: where, value: change) in changes.entries) {
        final table = validTable();
        change(table);
        expect(
          () => parseTable(table),
          throwsFault(GeneratedTableFault.malformed, at: where),
          reason: where,
        );
      }
    });

    test('a missing key, at any level', () {
      final changes = <String, void Function(Map<String, Object?>)>{
        'causes[0] has no "band"': (t) => causeOf(t, 0).remove('band'),
        'causes[1] has no "must_not_miss"': (t) =>
            causeOf(t, 1).remove('must_not_miss'),
        'causes[0] has no "label"': (t) => causeOf(t, 0).remove('label'),
        'questions[1] has no "text"': (t) => questionOf(t, 1).remove('text'),
        'questions[0].answers[0] has no "label"': (t) =>
            answerOf(t, 0, 0).remove('label'),
        'evidence[0] has no "rules_out"': (t) =>
            rowOf(t, 0).remove('rules_out'),
        'evidence[0] has no "supports"': (t) => rowOf(t, 0).remove('supports'),
      };

      for (final MapEntry(key: message, value: change) in changes.entries) {
        final table = validTable();
        change(table);
        expect(
          () => parseTable(table),
          throwsFault(GeneratedTableFault.malformed, at: message),
          reason: message,
        );
      }
    });

    test('a value of the wrong type', () {
      final changes = <String, void Function(Map<String, Object?>)>{
        'causes[0]': (t) => listOf(t, 'causes')[0] = 'cause_mild',
        'causes[0].id': (t) => causeOf(t, 0)['id'] = 7,
        'causes[0].label': (t) => causeOf(t, 0)['label'] = ['A', 'B'],
        'causes[1].must_not_miss': (t) =>
            causeOf(t, 1)['must_not_miss'] = 'true',
        'causes[1].warning_signs': (t) =>
            causeOf(t, 1)['warning_signs'] = 'one sign',
        'causes[1].warning_signs[0]': (t) =>
            causeOf(t, 1)['warning_signs'] = [null],
        'questions[0].answers': (t) => questionOf(t, 0)['answers'] = 'yes, no',
        'questions[0].answers[0]': (t) =>
            questionOf(t, 0)['answers'] = ['yes', 'no'],
        'questions[1].label': (t) => questionOf(t, 1)['label'] = null,
        'evidence[0].question': (t) => rowOf(t, 0)['question'] = 1,
        'evidence[0].answer': (t) => rowOf(t, 0)['answer'] = true,
        'evidence[0].supports[0]': (t) => rowOf(t, 0)['supports'] = [1],
        'evidence[1].rules_out': (t) => rowOf(t, 1)['rules_out'] = 'cause_mild',
      };

      for (final MapEntry(key: where, value: change) in changes.entries) {
        final table = validTable();
        change(table);
        expect(
          () => parseTable(table),
          throwsFault(GeneratedTableFault.malformed, at: where),
          reason: where,
        );
      }
    });

    test('a band that is not one of the four', () {
      for (final band in ['urgent', 'Emergency', 'seeDoctorToday', '', 2]) {
        final table = validTable();
        causeOf(table, 0)['band'] = band;
        expect(
          () => parseTable(table),
          throwsFault(GeneratedTableFault.malformed, at: 'causes[0].band'),
          reason: '$band',
        );
      }
    });

    test('but takes each of the four bands', () {
      for (final band in UrgencyBand.values) {
        final table = validTable();
        causeOf(table, 0)['band'] = band.json;

        expect(parseTable(table).causes.first.band, band);
      }
    });
  });

  group('limits: rejects', () {
    Map<String, Object?> cause(int i) => {
      'id': 'cause_$i',
      'label': 'Cause number $i',
      'band': 'see_doctor_soon',
      'must_not_miss': false,
      'warning_signs': ['the pain gets much worse'],
    };
    Map<String, Object?> question(int i, {int answers = 2}) => {
      'id': 'q_$i',
      'text': 'Is this sample question number $i?',
      'label': 'Sample $i',
      'answers': [
        for (var a = 0; a < answers; a++) {'id': 'a_$a', 'label': 'Answer $a'},
      ],
    };
    Map<String, Object?> row(int q, int a, {String cause = 'cause_0'}) => {
      'question': 'q_$q',
      'answer': 'a_$a',
      'supports': <Object?>[],
      'rules_out': [cause],
    };

    /// A reply with the given numbers of everything, valid when they are
    /// within the limits.
    Map<String, Object?> sized({
      int causes = 2,
      int questions = 2,
      int answers = 2,
      int signs = 1,
      int? rows,
    }) => {
      'covered': true,
      'causes': [
        for (var i = 0; i < causes; i++)
          cause(i)
            ..['warning_signs'] = [
              for (var s = 0; s < signs; s++) 'sample sign number $s',
            ],
      ],
      'questions': [
        for (var i = 0; i < questions; i++) question(i, answers: answers),
      ],
      'evidence': [
        for (var i = 0; i < (rows ?? questions * answers); i++)
          questions == 0 || answers == 0
              ? row(0, 0)
              : row(i ~/ answers % questions, i % answers),
      ],
    };

    test('nothing at the limits themselves', () {
      final smallest = parseTable(
        sized(
          causes: L.minCauses,
          questions: L.minQuestions,
          answers: L.minAnswers,
          signs: L.minWarningSigns,
          rows: L.minEvidenceRows,
        ),
      );
      final largest = parseTable(
        sized(
          causes: L.maxCauses,
          questions: L.maxQuestions,
          answers: L.maxAnswers,
          signs: L.maxWarningSigns,
          rows: L.maxEvidenceRows,
        ),
      );

      expect(smallest.causes, hasLength(2));
      expect(smallest.evidence, hasLength(1));
      expect(largest.causes, hasLength(8));
      expect(largest.questions, hasLength(8));
      expect(largest.questions.first.answers, hasLength(4));
      expect(largest.causes.first.warningSigns, hasLength(4));
      expect(largest.evidence, hasLength(32));
    });

    test('too few or too many causes', () {
      for (final n in [0, 1, 9, 40]) {
        expect(
          () => parseTable(sized(causes: n)),
          throwsFault(GeneratedTableFault.outOfLimits, at: 'causes has $n'),
        );
      }
    });

    test('too few or too many questions', () {
      for (final n in [0, 9]) {
        expect(
          () => parseTable(sized(questions: n, rows: 1)),
          throwsFault(GeneratedTableFault.outOfLimits, at: 'questions has $n'),
        );
      }
    });

    test('too few or too many answers to a question', () {
      for (final n in [0, 1, 5]) {
        expect(
          () => parseTable(sized(answers: n, rows: 1)),
          throwsFault(
            GeneratedTableFault.outOfLimits,
            at: 'questions[0].answers has $n',
          ),
        );
      }
    });

    test('too few or too many warning signs for a cause', () {
      for (final n in [0, 5]) {
        expect(
          () => parseTable(sized(signs: n)),
          throwsFault(
            GeneratedTableFault.outOfLimits,
            at: 'causes[0].warning_signs has $n',
          ),
        );
      }
    });

    test('too few or too many evidence rows', () {
      for (final n in [0, 33]) {
        expect(
          () => parseTable(sized(questions: 8, answers: 4, rows: n)),
          throwsFault(GeneratedTableFault.outOfLimits, at: 'evidence has $n'),
        );
      }
    });

    test('a row that lists more causes than the table has', () {
      final table = validTable();
      rowOf(table, 0)['rules_out'] = [
        'cause_grave',
        'cause_grave',
        'cause_grave',
      ];

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.outOfLimits,
          at: 'evidence[0].rules_out',
        ),
      );
    });
  });

  group('ids: rejects', () {
    const badIds = [
      '',
      'Cause',
      'cause-a',
      'cause a',
      '1_cause',
      '_gen_cause',
      'cause.a',
      'හේතුව',
      'a_long_id_that_runs_past_the_forty_one_ch',
    ];

    test('an id outside the fixed character set or over the length', () {
      expect(badIds.last, hasLength(L.maxIdLength + 1));
      final setters = <String, void Function(Map<String, Object?>, String)>{
        'causes[1].id': (t, id) => causeOf(t, 1)['id'] = id,
        'questions[0].id': (t, id) => questionOf(t, 0)['id'] = id,
        'questions[1].answers[1].id': (t, id) => answerOf(t, 1, 1)['id'] = id,
      };

      for (final MapEntry(key: where, value: set) in setters.entries) {
        for (final id in badIds) {
          final table = validTable();
          set(table, id);
          expect(
            () => parseTable(table),
            throwsFault(GeneratedTableFault.badId, at: where),
            reason: '$where = "$id"',
          );
        }
      }
    });

    test('but takes an id of the full length', () {
      final id = 'a' * L.maxIdLength;
      final table = validTable();
      answerOf(table, 1, 1)['id'] = id;

      expect(parseTable(table).questions[1].answers[1].id, id);
    });

    test('two causes with one id', () {
      final table = validTable();
      causeOf(table, 1)['id'] = 'cause_mild';

      expect(
        () => parseTable(table),
        throwsFault(GeneratedTableFault.duplicateId, at: 'causes[1].id'),
      );
    });

    test('two questions with one id', () {
      final table = validTable();
      questionOf(table, 1)['id'] = 'q_first';

      expect(
        () => parseTable(table),
        throwsFault(GeneratedTableFault.duplicateId, at: 'questions[1].id'),
      );
    });

    test('two answers of one question with one id', () {
      final table = validTable();
      answerOf(table, 0, 1)['id'] = 'yes';

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.duplicateId,
          at: 'questions[0].answers[1].id',
        ),
      );
    });

    test('an evidence row for a question the table does not have', () {
      final table = validTable();
      rowOf(table, 0)['question'] = 'q_third';

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.unknownReference,
          at: 'evidence[0].question',
        ),
      );
    });

    test('an evidence row for an answer its question does not have', () {
      final table = validTable();
      // `maybe` is an answer of the second question only.
      answerOf(table, 1, 1)['id'] = 'maybe';
      rowOf(table, 0)['answer'] = 'maybe';

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.unknownReference,
          at: 'evidence[0].answer',
        ),
      );
    });

    test('an evidence row that supports or rules out an unknown cause', () {
      for (final key in ['supports', 'rules_out']) {
        final table = validTable();
        rowOf(table, 1)[key] = ['cause_other'];

        expect(
          () => parseTable(table),
          throwsFault(
            GeneratedTableFault.unknownReference,
            at: 'evidence[1].$key[0]',
          ),
        );
      }
    });

    test('an evidence row that both supports and rules out one cause', () {
      final table = validTable();
      rowOf(table, 1)
        ..['supports'] = ['cause_grave', 'cause_mild']
        ..['rules_out'] = ['cause_mild'];

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.contradictoryEvidence,
          at: 'evidence[1]',
        ),
      );
    });

    test('a second row for one question and answer, which could support '
        'and rule out one cause between them', () {
      final table = validTable();
      listOf(table, 'evidence')
        ..clear()
        ..addAll([
          {
            'question': 'q_first',
            'answer': 'yes',
            'supports': <Object?>[],
            'rules_out': ['cause_grave'],
          },
          {
            'question': 'q_first',
            'answer': 'yes',
            'supports': ['cause_grave'],
            'rules_out': <Object?>[],
          },
        ]);

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.duplicateEvidence,
          at: 'evidence[1] is a second row for one question and answer',
        ),
      );
    });

    test('a second row that says the same as the first', () {
      final table = validTable();
      listOf(table, 'evidence').add(rowOf(table, 0));

      expect(
        () => parseTable(table),
        throwsFault(GeneratedTableFault.duplicateEvidence, at: 'evidence[2]'),
      );
    });

    test('but takes a row for each answer of a question, and the same '
        'answer id under two questions', () {
      final table = validTable();
      listOf(table, 'evidence').addAll([
        {
          'question': 'q_first',
          'answer': 'no',
          'supports': ['cause_grave'],
          'rules_out': <Object?>[],
        },
        {
          'question': 'q_second',
          'answer': 'no',
          'supports': ['cause_mild'],
          'rules_out': <Object?>[],
        },
      ]);

      expect(parseTable(table).evidence, hasLength(4));
    });

    test('a cause twice in one list of a row', () {
      for (final key in ['supports', 'rules_out']) {
        final table = validTable();
        rowOf(table, 0)
          ..['supports'] = <Object?>[]
          ..['rules_out'] = <Object?>[]
          ..[key] = ['cause_mild', 'cause_mild'];

        expect(
          () => parseTable(table),
          throwsFault(
            GeneratedTableFault.duplicateEvidence,
            at: 'evidence[0].$key[1] names a cause the list already has',
          ),
        );
      }
    });

    test('nothing in a row that only supports, or only rules out', () {
      final table = validTable();
      rowOf(table, 0)['supports'] = <Object?>[];
      rowOf(table, 1)['rules_out'] = <Object?>[];

      final parsed = parseTable(table);

      expect(parsed.evidence[0].supports, isEmpty);
      expect(parsed.evidence[1].rulesOut, isEmpty);
    });
  });

  group('text: rejects', () {
    /// [text] in each of the five kinds of text field is rejected with
    /// [fault], naming the field.
    void expectRejectedEverywhere(
      Object? text,
      GeneratedTableFault fault, {
      AppLanguage language = AppLanguage.en,
      TableBannedTerms? banned,
    }) {
      for (final MapEntry(key: where, value: set) in textFields.entries) {
        final table = validTable(language: language);
        set(table, text);
        expect(
          () => parseTable(table, language: language, banned: banned),
          throwsFault(fault, at: where),
          reason: '$where = "$text"',
        );
      }
    }

    void expectAccepted(String text, {AppLanguage language = AppLanguage.en}) {
      final table = validTable(language: language);
      questionOf(table, 0)['text'] = text;
      expect(
        parseTable(table, language: language).questions.first.text,
        text,
        reason: text,
      );
    }

    test('an empty text, in every kind of field', () {
      expectRejectedEverywhere('', GeneratedTableFault.emptyText);
      expectRejectedEverywhere('   ', GeneratedTableFault.emptyText);
    });

    test('a text of more than one line, in every kind of field', () {
      for (final text in [
        'the pain is worse\nand the leg is cold',
        'the pain is worse\r\nand the leg is cold',
        'the pain is worse\tand the leg is cold',
        'the pain is worse\u{2028}and the leg is cold',
        'the pain is worse\u0000',
        'the pain is worse\u0085and the leg is cold',
      ]) {
        expectRejectedEverywhere(text, GeneratedTableFault.multilineText);
      }
    });

    test('a text over its length limit, and takes one at the limit', () {
      final limits = {
        'causes[0].label': L.maxCauseLabel,
        'causes[1].warning_signs[0]': L.maxWarningSign,
        'questions[0].text': L.maxQuestionText,
        'questions[1].label': L.maxQuestionLabel,
        'questions[1].answers[0].label': L.maxAnswerLabel,
      };
      expect(limits.keys, textFields.keys);

      for (final MapEntry(key: where, value: max) in limits.entries) {
        final atLimit = validTable();
        textFields[where]!(atLimit, 'a' * max);
        expect(() => parseTable(atLimit), returnsNormally, reason: where);

        final over = validTable();
        textFields[where]!(over, 'a' * (max + 1));
        expect(
          () => parseTable(over),
          throwsFault(
            GeneratedTableFault.textTooLong,
            at: '$where has ${max + 1} characters; the limit is $max',
          ),
        );
      }
    });

    test('but counts a length in code points, not UTF-16 units', () {
      // 40 Sinhala letters with a joiner between each pair: 79 code points.
      final text = List.filled(40, 'ක').join('\u{200D}');
      final table = validTable(language: AppLanguage.si);
      causeOf(table, 0)['label'] = text;

      expect(text.runes, hasLength(L.maxCauseLabel - 1));
      expect(
        () => parseTable(table, language: AppLanguage.si),
        returnsNormally,
      );
    });

    test('markup, in every kind of field', () {
      for (final text in [
        'the leg is <b>cold</b>',
        'the leg is **cold**',
        'the leg is `cold`',
        '# The leg is cold',
        'the leg is [cold](x)',
        'the leg is {cold}',
        'cold | hot',
        'the leg is _cold_',
        'the leg is ~cold~',
        'pain &amp; swelling',
        'pain &#38; swelling',
        'pain &#x26; swelling',
        r'the leg is cold\n',
        'a = b',
        'cold^2',
      ]) {
        expectRejectedEverywhere(text, GeneratedTableFault.markup);
      }
    });

    test('a link, in every kind of field', () {
      for (final text in [
        'see http://example.com',
        'see HTTPS://example.com/leg',
        'see www.example',
        'see example.lk for more',
        'write to mailto:someone',
        'see health.gov.lk/advice',
        'ftp://files',
      ]) {
        expectRejectedEverywhere(text, GeneratedTableFault.link);
      }
    });

    test('a sentence with no space after its full stop, as a link would '
        'look', () {
      expectRejectedEverywhere(
        'The leg is cold.Then it turns blue',
        GeneratedTableFault.link,
      );
    });

    test('a number with a dose unit, in every kind of field', () {
      for (final text in [
        'more than 500mg',
        'more than 500 mg a day',
        '2 tablets',
        '1 Tablet',
        '5 ml',
        '10ML',
        '1 g',
        '2 capsules',
        '3 pills',
        '2 puffs',
        '10 drops',
        '1 teaspoon',
        '2 tbsp',
        '100 mcg',
        '10 units',
        '2 doses',
        '2 litres',
        '1.5 l',
        // The units written out, plurals and both spellings.
        '500 milligrams',
        '1 milligram',
        '100 micrograms',
        '2 grams',
        '5 gm',
        '250 mgs',
        '10 mls',
        '5 millilitres',
        '5 milliliters',
        '1 liter',
        '2 spoonfuls',
        '1 teaspoonful',
        '2 tablespoons',
        '3 cups',
        '1 Cup',
        '2 glasses',
        '1 glass',
        '2 sachets',
      ]) {
        expectRejectedEverywhere(text, GeneratedTableFault.dose);
      }
      expectRejectedEverywhere(
        'දිනකට 500mg',
        GeneratedTableFault.dose,
        language: AppLanguage.si,
      );
    });

    test('a phone number or another long number, in every kind of '
        'field', () {
      for (final text in [
        'call 0771234567',
        'call +94 77 123 4567',
        'tel:0771234567',
        '077-123-4567',
        '011 2 691 111',
        'ring 077\u{2013}1234567',
        'code 1234567',
      ]) {
        expectRejectedEverywhere(text, GeneratedTableFault.longNumber);
      }
      expectRejectedEverywhere(
        'අමතන්න 0771234567',
        GeneratedTableFault.longNumber,
        language: AppLanguage.si,
      );
    });

    test('but takes the numbers a question needs', () {
      for (final text in [
        'Did you call 1990?',
        'Is your temperature above 38°C?',
        'Is your pulse 100-120 a minute?',
        'Is it 120/80 or 140/90?',
        'Were you born before 1960, or after 2000?',
        'More than 3 days, 2 nights and 10 hours?',
        'Is it 6 digits: 123456?',
      ]) {
        expectAccepted(text);
      }
    });

    test('the most digits in a row is the limit, which the prompt states '
        'too', () {
      expect(L.maxDigitsInARow, 6);
      expectAccepted('Is it ${'7' * L.maxDigitsInARow}?');
      expectRejectedEverywhere(
        'Is it ${'7' * (L.maxDigitsInARow + 1)}?',
        GeneratedTableFault.longNumber,
      );

      final table = validTable();
      answerOf(table, 0, 0)['label'] = 'Yes 1234567';
      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.longNumber,
          at:
              'questions[0].answers[0].label holds more than '
              '${L.maxDigitsInARow} digits in a row',
        ),
      );
    });

    test('but takes a number that is no dose', () {
      for (final text in [
        'Are there 2 cupboards and 3 glassy marks?',
        'Has the pain lasted more than 3 days?',
        'Is your temperature above 38°C?',
        'Have you fallen in the last 2 weeks?',
        'Did it start 2 legs at once?',
        'Is it worse after walking 100 metres?',
        'Are you over 65?',
        'Have you been sick 3 times today?',
        'Did you call 1990?',
      ]) {
        expectAccepted(text);
      }
    });

    test('but takes the punctuation plain text uses', () {
      for (final text in [
        'Is it sore, swollen or red?',
        'Pain (sharp) in one leg; worse at night!',
        'It\'s "very" bad: can\u{2019}t walk',
        'Pain - on and off \u{2013} for a week\u{2026}',
        'Pain and/or swelling, 50% of the time',
        'Leg + foot & toes',
      ]) {
        expectAccepted(text);
      }
    });
  });

  group('the spaces at the ends of a text', () {
    test('are taken off, in every kind of field: the one change the parser '
        'makes', () {
      final table = validTable();
      for (final set in textFields.values) {
        set(table, '   Is the leg cold?  ');
      }
      // One text in five places is a repeat only among the questions.
      questionOf(table, 1)['text'] = ' Is the leg  warm? ';
      final parsed = parseTable(table);

      expect(parsed.causes[0].label, 'Is the leg cold?');
      expect(parsed.causes[1].warningSigns[0], 'Is the leg cold?');
      expect(parsed.questions[0].text, 'Is the leg cold?');
      expect(parsed.questions[1].label, 'Is the leg cold?');
      expect(parsed.questions[1].answers[0].label, 'Is the leg cold?');
      // Spaces inside a text are Gemini's words, and stay.
      expect(parsed.questions[1].text, 'Is the leg  warm?');
    });

    test('are not counted in its length', () {
      final table = validTable();
      answerOf(table, 0, 0)['label'] = '  ${'a' * L.maxAnswerLabel}  ';

      expect(
        parseTable(table).questions[0].answers[0].label,
        hasLength(L.maxAnswerLabel),
      );
    });

    test('are the space character only: any other space still rejects the '
        'table', () {
      final tabbed = validTable();
      answerOf(tabbed, 0, 0)['label'] = 'Yes\t';
      expect(
        () => parseTable(tabbed),
        throwsFault(GeneratedTableFault.multilineText),
      );

      final broken = validTable();
      answerOf(broken, 0, 0)['label'] = '\nYes';
      expect(
        () => parseTable(broken),
        throwsFault(GeneratedTableFault.multilineText),
      );

      final noBreak = validTable();
      answerOf(noBreak, 0, 0)['label'] = 'Yes\u{00A0}';
      expect(
        () => parseTable(noBreak),
        throwsFault(GeneratedTableFault.wrongScript, at: 'U+00A0'),
      );
    });

    test('change nothing else: a table with none comes out as it went '
        'in', () {
      final reply = jsonDecode(englishReply()) as Map<String, Object?>;
      final table = parseTable(reply);

      expect({
        for (final (c, cause) in table.causes.indexed) ...{
          'causes[$c].label': cause.label,
          for (final (s, sign) in cause.warningSigns.indexed)
            'causes[$c].warning_signs[$s]': sign,
        },
        for (final (q, question) in table.questions.indexed) ...{
          'questions[$q].text': question.text,
          for (final (a, answer) in question.answers.indexed)
            'questions[$q].answers[$a].label': answer.label,
        },
      }, textsOf(reply));
    });
  });

  group('nothing twice: rejects', () {
    test('two answers of one question that read the same', () {
      for (final label in ['Yes', 'yes', ' YES ', 'Yes.', 'Y\u{00E9}s']) {
        final table = validTable();
        answerOf(table, 0, 1)['label'] = label;

        expect(
          () => parseTable(table),
          throwsFault(
            GeneratedTableFault.duplicateText,
            at:
                'questions[0].answers[1].label reads the same as an earlier '
                'one',
          ),
          reason: label,
        );
      }
    });

    test('two Sinhala answers that differ only in a joiner', () {
      final table = validTable(language: AppLanguage.si);
      answerOf(table, 0, 0)['label'] = 'ප්\u{200D}රදේශය';
      answerOf(table, 0, 1)['label'] = 'ප්රදේශය';

      expect(
        () => parseTable(table, language: AppLanguage.si),
        throwsFault(
          GeneratedTableFault.duplicateText,
          at: 'questions[0].answers[1].label',
        ),
      );
    });

    test('but not the same answer under two questions', () {
      final table = parseTable(validTable());

      expect(table.questions[0].answers.map((a) => a.label), ['Yes', 'No']);
      expect(table.questions[1].answers.map((a) => a.label), ['Yes', 'No']);
    });

    test('two questions with one text', () {
      final table = validTable();
      questionOf(table, 1)['text'] =
          '${(questionOf(table, 0)['text']! as String).toUpperCase()} ';

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.duplicateText,
          at: 'questions[1].text reads the same as an earlier one',
        ),
      );
    });

    test('two causes with one label', () {
      final table = validTable();
      causeOf(table, 1)['label'] = causeOf(table, 0)['label'];

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.duplicateText,
          at: 'causes[1].label reads the same as an earlier one',
        ),
      );
    });

    test('one warning sign twice in a cause', () {
      final table = validTable();
      final signs = listOf(causeOf(table, 1), 'warning_signs');
      signs.addAll(['the leg swells', '${signs[0]}!']);

      expect(
        () => parseTable(table),
        throwsFault(
          GeneratedTableFault.duplicateText,
          at: 'causes[1].warning_signs[2] reads the same as an earlier one',
        ),
      );
    });

    test('but not one warning sign under two causes, or a question whose '
        'short label is its text', () {
      final table = validTable();
      listOf(causeOf(table, 0), 'warning_signs')[0] = listOf(
        causeOf(table, 1),
        'warning_signs',
      )[0];
      questionOf(table, 0)['label'] = questionOf(table, 0)['text'];

      expect(() => parseTable(table), returnsNormally);
    });
  });

  group('banned terms (D3): rejects', () {
    final banned = TableBannedTerms(
      terms: ['paracetamol', 'antibiotic*', 'tb', 'drink plenty', 'පැනඩෝල්'],
      patterns: [r'\d+\s*%'],
    );

    test('a banned term in every kind of field, naming the term as the list '
        'writes it', () {
      final texts = {
        'take Paracetamol for it': 'paracetamol',
        'ask for Antibiotics': 'antibiotic*',
        'a TB test': 'tb',
        'Drink  plenty of water': 'drink plenty',
        'a 40 % chance': r'\d+\s*%',
      };

      for (final MapEntry(key: text, value: term) in texts.entries) {
        for (final MapEntry(key: where, value: set) in textFields.entries) {
          final table = validTable();
          set(table, text);
          expect(
            () => parseTable(table, banned: banned),
            throwsFault(
              GeneratedTableFault.bannedTerm,
              at: '$where holds the banned term or pattern "$term"',
            ),
            reason: '$where = "$text"',
          );
        }
      }
    });

    test('a Sinhala term anywhere in a word', () {
      final table = validTable(language: AppLanguage.si);
      questionOf(table, 0)['text'] = 'ඔබ පැනඩෝල්ගත්තාද?';

      expect(
        () => parseTable(table, language: AppLanguage.si, banned: banned),
        throwsFault(GeneratedTableFault.bannedTerm, at: 'questions[0].text'),
      );
    });

    test('but not a word that only holds a Latin term', () {
      final table = validTable();
      // "tb" is inside both words, and is neither.
      questionOf(table, 0)['text'] =
          'Did it start after football or an outbreak?';

      expect(() => parseTable(table, banned: banned), returnsNormally);
    });

    test('never quotes the reply, only the list', () {
      final table = validTable();
      causeOf(table, 0)['label'] = 'Needs ANTIBIOTICS quickly';

      expect(
        () => parseTable(table, banned: banned),
        throwsA(
          isA<GeneratedTableException>()
              .having((e) => e.message, 'message', contains('antibiotic*'))
              .having(
                (e) => e.message,
                'message',
                isNot(contains('ANTIBIOTICS')),
              )
              .having((e) => e.message, 'message', isNot(contains('quickly'))),
        ),
      );
    });

    test('the card list applies to warning signs only', () {
      final onCard = TableBannedTerms(terms: ['clot']);

      final asked = validTable();
      questionOf(asked, 0)['text'] = 'Have you had a clot before?';
      causeOf(asked, 0)['label'] = 'A clot in the leg';
      answerOf(asked, 0, 0)['label'] = 'Yes, a clot';
      expect(() => parseTable(asked, bannedOnCard: onCard), returnsNormally);

      final onTheCard = validTable();
      listOf(causeOf(onTheCard, 1), 'warning_signs')[0] = 'signs of a clot';
      expect(
        () => parseTable(onTheCard, bannedOnCard: onCard),
        throwsFault(
          GeneratedTableFault.bannedTerm,
          at:
              'causes[1].warning_signs[0] holds the banned term or pattern '
              '"clot"',
        ),
      );
    });
  });

  group('script', () {
    test('a Sinhala table and a Tamil table pass', () {
      for (final language in [AppLanguage.si, AppLanguage.ta]) {
        final table = parseTable(
          validTable(language: language),
          language: language,
        );

        expect(table.language, language);
        expect(table.questions, hasLength(2));
      }
    });

    /// [text] as the first question of a [language] table.
    void expectScriptFault(AppLanguage language, String text, String naming) {
      for (final MapEntry(key: where, value: set) in textFields.entries) {
        final table = validTable(language: language);
        set(table, text);
        expect(
          () => parseTable(table, language: language),
          throwsFault(GeneratedTableFault.wrongScript, at: '$where holds'),
          reason: '$where = "$text"',
        );
        expect(
          () => parseTable(table, language: language),
          throwsFault(GeneratedTableFault.wrongScript, at: naming),
          reason: '$where = "$text"',
        );
      }
    }

    void expectAccepted(AppLanguage language, String text) {
      final table = validTable(language: language);
      questionOf(table, 0)['text'] = text;
      expect(
        () => parseTable(table, language: language),
        returnsNormally,
        reason: text,
      );
    }

    test('rejects a letter of another script inside Sinhala text', () {
      expectScriptFault(AppLanguage.si, 'ඔව්, එ\u{B807}මයි', 'U+B807');
      expectScriptFault(AppLanguage.si, 'ඔව් ஆம்', 'U+0B86');
      expectScriptFault(AppLanguage.si, 'ඔව් да', 'U+0434');
      expectScriptFault(AppLanguage.si, 'ඔව් हाँ', 'U+0939');
      expectScriptFault(AppLanguage.si, 'ඔව් é', 'U+00E9');
    });

    test('rejects a letter of another script inside Tamil text', () {
      expectScriptFault(AppLanguage.ta, 'ஆம் ඔව්', 'U+0D94');
      expectScriptFault(AppLanguage.ta, 'ஆம் 是', 'U+662F');
    });

    test('rejects a letter of another script inside English text', () {
      expectScriptFault(AppLanguage.en, 'Yes ඔව්', 'U+0D94');
      expectScriptFault(AppLanguage.en, 'Yes ஆம்', 'U+0B86');
      // A Cyrillic letter that looks like a Latin one.
      expectScriptFault(AppLanguage.en, 'Y\u{0435}s', 'U+0435');
    });

    test('rejects an emoji, an invisible character and odd symbols', () {
      expectScriptFault(AppLanguage.en, 'Yes \u{1F44D}', 'U+1F44D');
      expectScriptFault(AppLanguage.si, 'ඔව් \u{1F44D}', 'U+1F44D');
      expectScriptFault(AppLanguage.si, 'ඔව්\u{200B}නැත', 'U+200B');
      expectScriptFault(AppLanguage.ta, 'ஆம்\u{202E}இல்லை', 'U+202E');
      expectScriptFault(AppLanguage.en, 'Yes\u{00A0}no', 'U+00A0');
      expectScriptFault(AppLanguage.en, 'Yes\u{200D}no', 'U+200D');
      expectScriptFault(AppLanguage.en, 'Yes @ home', 'U+0040');
      expectScriptFault(AppLanguage.en, 'Costs \$5', 'U+0024');
    });

    test('takes accented Latin letters in English', () {
      expectAccepted(
        AppLanguage.en,
        'Is it Ménière\u{2019}s, or naïve to ask?',
      );
    });

    test('takes the joiners Sinhala and Tamil need', () {
      expectAccepted(AppLanguage.si, 'ව්\u{200D}යායාමයෙන් පසු වේදනාවද?');
      expectAccepted(AppLanguage.si, 'ප්\u{200D}රදේශය රතු වී තිබේද?');
      expectAccepted(AppLanguage.ta, 'கால்\u{200C}வலி இருக்கிறதா?');
    });

    test('takes digits and punctuation in Sinhala and Tamil', () {
      expectAccepted(AppLanguage.si, 'දින 3කට වඩා (සතියක්) උණ තිබේද?');
      expectAccepted(AppLanguage.ta, '3 நாட்களுக்கு மேல் காய்ச்சல் உள்ளதா?');
      final digits = validTable(language: AppLanguage.si);
      answerOf(digits, 0, 0)['label'] = '1-3';
      expect(
        () => parseTable(digits, language: AppLanguage.si),
        returnsNormally,
      );
    });

    test('takes Latin letters in Sinhala or Tamil only as an abbreviation: '
        '2 to 5 capital letters or digits, a word of its own', () {
      expect((L.minAbbreviation, L.maxAbbreviation), (2, 5));
      expectAccepted(AppLanguage.si, 'පාදයේ රුධිර කැටි ගැසීමක් (DVT) තිබේද?');
      expectAccepted(AppLanguage.si, 'ඔබ ECG හෝ BP පරීක්ෂා කළාද?');
      expectAccepted(AppLanguage.si, 'ඔබට NS1 පරීක්ෂණයක් කළාද?');
      expectAccepted(AppLanguage.ta, 'ECG எடுத்தீர்களா?');
      expectAccepted(AppLanguage.ta, 'ECG, MRI எடுத்தீர்களா?');
      // Exactly the longest.
      expectAccepted(AppLanguage.ta, 'COVID பரிசோதனை செய்தீர்களா?');
    });

    test('rejects any other Latin letter in Sinhala or Tamil', () {
      const notAnAbbreviation =
          'Latin letters that are not an abbreviation of 2 to 5 capital '
          'letters or digits';
      for (final text in [
        // The stray word of the recorded Sinhala reply.
        'විදුලි සැප an ගතියක්',
        // A lower-case word, and a capital with one.
        'ඔබ X-ray පරීක්ෂණයක් කළාද?',
        'ඔබට Dengue තිබේද?',
        'ඔබේ HbA1c පරීක්ෂා කළාද?',
        // One capital alone, and one letter too many.
        'ඔබට B වර්ගයේ උණ තිබේද?',
        'ඔබ ABCDEF පරීක්ෂා කළාද?',
        // Romanised Sinhala.
        'ඔබට una තිබේද?',
      ]) {
        expectScriptFault(AppLanguage.si, text, notAnAbbreviation);
      }
      expectScriptFault(
        AppLanguage.ta,
        'உங்களுக்கு leg pain இருக்கிறதா?',
        notAnAbbreviation,
      );
    });

    test('rejects an abbreviation joined to a Sinhala or Tamil word, and '
        'one with no Sinhala or Tamil letter beside it', () {
      expectScriptFault(
        AppLanguage.si,
        'ඔබ ECGයක් කළාද?',
        'a Latin abbreviation joined to a Sinhala word',
      );
      expectScriptFault(
        AppLanguage.ta,
        'நீங்கள்ECG எடுத்தீர்களா?',
        'a Latin abbreviation joined to a Tamil word',
      );
      expectScriptFault(
        AppLanguage.si,
        'DVT',
        'a Latin abbreviation and no Sinhala letter',
      );
      expectScriptFault(
        AppLanguage.ta,
        '(ECG) 2',
        'a Latin abbreviation and no Tamil letter',
      );
      expectScriptFault(AppLanguage.si, 'OK', 'no Sinhala letter');
    });

    test('rejects Sinhala or Tamil put together in a way the script does '
        'not allow', () {
      // Two vowel signs on one letter, as in the recorded Sinhala reply.
      expectScriptFault(
        AppLanguage.si,
        'සිදු ව\u{0DD6}\u{0DD3}ද?',
        'two vowel signs on one letter: U+0DD3',
      );
      expectScriptFault(
        AppLanguage.ta,
        'கா\u{0BBF}ய்ச்சல்',
        'two vowel signs on one letter: U+0BBF',
      );
      // A sign with no letter before it.
      expectScriptFault(
        AppLanguage.si,
        '\u{0DD2}උණ තිබේද?',
        'a sign with no letter before it: U+0DD2',
      );
      expectScriptFault(
        AppLanguage.ta,
        'காய்ச்சல் \u{0BCD}',
        'a sign with no letter before it: U+0BCD',
      );
      // A code point of the block that Unicode has not assigned.
      expectScriptFault(
        AppLanguage.si,
        'උණ\u{0D80}',
        'a code point Unicode has not assigned: U+0D80',
      );
      expectScriptFault(
        AppLanguage.ta,
        'காய்ச்சல்\u{0BFF}',
        'a code point Unicode has not assigned: U+0BFF',
      );
    });

    test('but takes the vowels that are written in two parts', () {
      // Each as one code point and as the parts a keyboard may type.
      expectAccepted(AppLanguage.si, 'ව\u{0DDA}දනාව ව\u{0DD9}\u{0DCA}දනාව');
      expectAccepted(AppLanguage.si, 'හ\u{0DDD} හ\u{0DD9}\u{0DCF}\u{0DCA}');
      expectAccepted(AppLanguage.si, 'ක\u{0DDC}ඳ ක\u{0DD9}\u{0DCF}ඳ');
      expectAccepted(AppLanguage.ta, 'க\u{0BCA}டு க\u{0BC6}\u{0BBE}டு');
      expectAccepted(AppLanguage.ta, 'ந\u{0BCB}ய் ந\u{0BC7}\u{0BBE}ய்');
    });
  });

  group('something to read: rejects', () {
    void expectNothingToRead(AppLanguage language, String text) {
      for (final MapEntry(key: where, value: set) in textFields.entries) {
        final table = validTable(language: language);
        set(table, text);
        expect(
          () => parseTable(table, language: language),
          throwsFault(
            GeneratedTableFault.emptyText,
            at: '$where holds no letter and no digit',
          ),
          reason: '$where = "$text"',
        );
      }
    }

    test('punctuation alone, in every kind of field', () {
      for (final text in ['?', '...', '-', '( )', '\u{2026}']) {
        expectNothingToRead(AppLanguage.en, text);
        expectNothingToRead(AppLanguage.si, text);
        expectNothingToRead(AppLanguage.ta, text);
      }
    });

    test('invisible joiners alone, in every kind of field', () {
      for (final text in [
        '\u{200D}',
        '\u{200D}\u{200D}\u{200C}',
        '\u{200D} ?',
      ]) {
        expectNothingToRead(AppLanguage.si, text);
        expectNothingToRead(AppLanguage.ta, text);
      }
    });

    test('signs with no letter, as a broken word', () {
      for (final MapEntry(key: where, value: set) in textFields.entries) {
        final table = validTable(language: AppLanguage.si);
        set(table, '\u{0DCA}\u{0DCA}\u{0DCA}');
        expect(
          () => parseTable(table, language: AppLanguage.si),
          throwsFault(
            GeneratedTableFault.wrongScript,
            at: '$where holds a sign with no letter before it: U+0DCA',
          ),
        );
      }
    });

    test('but takes digits alone, and one letter', () {
      for (final language in AppLanguage.values) {
        final table = validTable(language: language);
        answerOf(table, 0, 0)['label'] = '1-3';
        answerOf(table, 0, 1)['label'] = '4+';
        expect(() => parseTable(table, language: language), returnsNormally);
      }
      final letters = {
        AppLanguage.en: 'a',
        AppLanguage.si: 'ඔ',
        AppLanguage.ta: 'ஆ',
      };
      for (final MapEntry(key: language, value: letter) in letters.entries) {
        final table = validTable(language: language);
        answerOf(table, 0, 0)['label'] = letter;
        expect(() => parseTable(table, language: language), returnsNormally);
      }
    });
  });
}
