// The conversion of a checked Gemini-written table to the engine's
// `Presentation` (#160): the id prefix, the screening questions and the floor.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/gemini/generated_presentation.dart';
import 'package:suwa_maga/gemini/generated_table.dart';
import 'package:suwa_maga/gemini/generated_table_exception.dart';

import '../fakes/fakes.dart';
import 'generated_table_test_support.dart';

const _label = LocalizedText(en: 'Label', si: '[si] Label', ta: '[ta] Label');
const _hint = LocalizedText(en: 'Hint', si: '[si] Hint', ta: '[ta] Hint');

/// The sample bundle's `ask_first` questions, as #161 would pass them.
List<Question> _screening(ContentBundle content) => [
  for (final q in content.presentations.first.questions)
    if (q.askFirst) q,
];

final _sampleContent = sampleContent();
final _sampleScreening = _screening(_sampleContent);

Presentation _convert(
  GeneratedTable table, {
  UrgencyBand floor = UrgencyBand.seeDoctorToday,
  String service = 'opd',
  List<Question>? screening,
  LocalizedText? hint,
}) => generatedPresentation(
  table,
  floor: floor,
  service: service,
  screening: screening ?? _sampleScreening,
  label: _label,
  hint: hint,
);

/// Every id a bundle holds: presentations, causes, questions, answers,
/// red-flag rules and the ids their `when` names.
Set<String> _reviewedIds(ContentBundle content) => {
  for (final p in content.presentations) ...[
    p.id,
    for (final d in p.differentials) d.id,
    for (final q in p.questions) ...[
      q.id,
      for (final a in q.answers) a.id,
      ...q.askIf.keys,
      ...q.askIf.values,
    ],
    for (final row in p.evidence) ...[
      ...row.when.keys,
      ...row.when.values,
      ...row.supports,
      ...row.rulesOut,
    ],
  ],
  for (final rule in content.redFlags.rules) ...[
    rule.id,
    ...rule.when.keys,
    ...rule.when.values,
  ],
};

/// Every id [presentation] holds that came from the generated table: all of
/// them but the screening questions'.
Set<String> _generatedIds(Presentation presentation) => {
  presentation.id,
  for (final d in presentation.differentials) d.id,
  for (final q in presentation.questions)
    if (!q.askFirst) ...[q.id, for (final a in q.answers) a.id],
  for (final row in presentation.evidence) ...[
    ...row.when.keys,
    ...row.when.values,
    ...row.supports,
    ...row.rulesOut,
  ],
};

void main() {
  final content = _sampleContent;
  final screening = _sampleScreening;

  test('the sample bundle has a screening question and a red-flag rule on '
      'it, for the tests below', () {
    expect(screening.map((q) => q.id), ['q_screen_bleeding']);
    expect(content.redFlags.rules.first.when, {'q_screen_bleeding': 'yes'});
  });

  group('ids', () {
    /// A reply whose every id is one the sample bundle already uses: the
    /// screening question and its answers, a cause, a red-flag rule.
    GeneratedTable tableWithReviewedIds() {
      final reply = validTable();
      causeOf(reply, 0)['id'] = 'cause_a';
      causeOf(reply, 1)['id'] = 'cause_b';
      questionOf(reply, 0)['id'] = 'q_screen_bleeding';
      questionOf(reply, 1)['id'] = 'q_days';
      answerOf(reply, 1, 0)['id'] = 'under_3';
      answerOf(reply, 1, 1)['id'] = 'yes';
      rowOf(reply, 0)
        ..['question'] = 'q_screen_bleeding'
        ..['answer'] = 'yes'
        ..['supports'] = ['cause_a']
        ..['rules_out'] = ['cause_b'];
      rowOf(reply, 1)
        ..['question'] = 'q_days'
        ..['answer'] = 'under_3'
        ..['supports'] = ['cause_b']
        ..['rules_out'] = ['cause_a'];
      return parseTable(reply);
    }

    test('every generated id carries the prefix, in the evidence too', () {
      for (final reply in [englishReply(), jsonEncode(validTable())]) {
        final presentation = _convert(parseTable(reply));

        expect(
          _generatedIds(presentation),
          everyElement(startsWith(generatedIdPrefix)),
        );
      }
    });

    test('an id keeps what Gemini wrote after the prefix', () {
      final presentation = _convert(parseTable(englishReply()));

      expect(presentation.id, '_gen_table');
      expect(presentation.differentials.first.id, '_gen_dvt');
      expect(presentation.question('_gen_q_activity'), isNotNull);
      expect(
        presentation.question('_gen_q_activity')!.answers.map((a) => a.id),
        ['_gen_ans_act_yes', '_gen_ans_act_no'],
      );
      expect(
        presentation.evidence
            .singleWhere((row) => row.when.containsKey('_gen_q_activity'))
            .when,
        {'_gen_q_activity': '_gen_ans_act_yes'},
      );
    });

    test('the evidence still names questions, answers and causes of the '
        'converted table', () {
      final presentation = _convert(parseTable(englishReply()));

      expect(presentation.evidence, hasLength(6));
      for (final row in presentation.evidence) {
        final MapEntry(key: question, value: answer) = row.when.entries.single;
        expect(presentation.question(question)?.answer(answer), isNotNull);
        for (final cause in [...row.supports, ...row.rulesOut]) {
          expect(presentation.differential(cause), isNotNull);
        }
      }
    });

    test('no generated id can equal a reviewed id of the sample bundle, even '
        'when Gemini writes the very same ids', () {
      final reviewed = _reviewedIds(content);
      final table = tableWithReviewedIds();
      // Gemini's own ids are all reviewed ones here.
      expect(reviewed, containsAll([for (final c in table.causes) c.id]));
      expect(reviewed, containsAll([for (final q in table.questions) q.id]));
      expect(
        reviewed,
        containsAll({
          for (final q in table.questions)
            for (final a in q.answers) a.id,
        }),
      );

      final generated = _generatedIds(_convert(table));

      expect(generated.intersection(reviewed), isEmpty);
      expect(reviewed, everyElement(isNot(startsWith(generatedIdPrefix))));
    });

    test('nor an id the bundler would ever accept', () {
      // The rule in tools/bundle/lib/src/read.dart: every id in the content
      // bundle starts with a lower-case letter or a digit.
      final bundlerId = RegExp(r'^[a-z0-9][a-z0-9_]*$');

      expect(bundlerId.hasMatch(generatedIdPrefix), isFalse);
      expect(
        _generatedIds(_convert(tableWithReviewedIds())),
        everyElement(isNot(matches(bundlerId))),
      );
      for (final id in _reviewedIds(content)) {
        expect(id, matches(bundlerId));
      }
    });

    test(
      'nor an id of the real content bundle',
      skip: File('assets/content.json').existsSync()
          ? false
          : 'app/assets/content.json is not built: run tools/bundle',
      () {
        final real = ContentBundle.fromJson(
          jsonDecode(File('assets/content.json').readAsStringSync())
              as Map<String, Object?>,
        );
        final reviewed = _reviewedIds(real);

        expect(reviewed, isNotEmpty);
        expect(reviewed, everyElement(isNot(startsWith(generatedIdPrefix))));
      },
    );

    test('Gemini cannot write the prefix itself', () {
      final reply = validTable();
      questionOf(reply, 0)['id'] = '${generatedIdPrefix}q';

      expect(
        () => parseTable(reply),
        throwsFault(GeneratedTableFault.badId, at: 'questions[0].id'),
      );
    });

    test('a generated question with a screening question\'s id and answer '
        'fires no red-flag rule', () {
      final matcher = ContentRedFlagMatcher(content.redFlags.rules);
      final presentation = _convert(tableWithReviewedIds());
      final generated = presentation.questions.singleWhere(
        (q) => q.id == '${generatedIdPrefix}q_screen_bleeding',
      );

      for (final ageBand in AgeBand.values) {
        // The reviewed pair fires the rule.
        expect(
          matcher.matchAnswers({'q_screen_bleeding': 'yes'}, ageBand: ageBand),
          isNotNull,
        );
        // No answer to the generated question does, alone or with every
        // other generated answer.
        for (final answer in generated.answers) {
          expect(
            matcher.matchAnswers({generated.id: answer.id}, ageBand: ageBand),
            isNull,
          );
        }
        expect(
          matcher.matchAnswers({
            for (final q in presentation.questions)
              if (!q.askFirst) q.id: q.answers.first.id,
          }, ageBand: ageBand),
          isNull,
        );
      }
    });

    test('nor takes the screening question\'s place: both are in the table, '
        'the reviewed one first', () {
      final presentation = _convert(tableWithReviewedIds());

      expect(
        presentation.question('q_screen_bleeding'),
        same(screening.single),
      );
      expect(presentation.questions.map((q) => q.id), [
        'q_screen_bleeding',
        '_gen_q_screen_bleeding',
        '_gen_q_days',
      ]);
      expect(presentation.questions.map((q) => q.askFirst), [
        true,
        false,
        false,
      ]);
    });
  });

  group('screening questions', () {
    test('come first, unchanged, before every generated question', () {
      final presentation = _convert(parseTable(englishReply()));

      expect(presentation.questions, hasLength(1 + 6));
      expect(presentation.questions.first, same(screening.single));
      expect(
        presentation.questions.skip(1).map((q) => q.askFirst),
        everyElement(isFalse),
      );
    });

    test('keep their order when there are several', () {
      Question ask(String id) => Question(
        id: id,
        text: _label,
        label: _label,
        answers: const [
          AnswerOption(id: 'yes', label: _label),
          AnswerOption(id: 'no', label: _label),
        ],
        askFirst: true,
      );
      final several = [ask('fits'), ask('bleeding'), ask('chest_pain')];

      final presentation = _convert(
        parseTable(validTable()),
        screening: several,
      );

      expect(presentation.questions.take(3), several);
      expect(presentation.questionCap, 3 + 2);
    });

    test('may be none', () {
      final presentation = _convert(parseTable(validTable()), screening: []);

      expect(presentation.questions.map((q) => q.id), [
        '_gen_q_first',
        '_gen_q_second',
      ]);
    });
  });

  group('the floor', () {
    test('raises every less urgent band to it and leaves the more urgent '
        'ones', () {
      final table = parseTable(englishReply());
      final own = {for (final c in table.causes) '_gen_${c.id}': c.band};

      for (final floor in UrgencyBand.values) {
        final presentation = _convert(table, floor: floor);

        for (final cause in presentation.differentials) {
          expect(
            cause.band.index,
            lessThanOrEqualTo(floor.index),
            reason: '${cause.id} with the floor at ${floor.json}',
          );
          expect(cause.band, own[cause.id]!.moreUrgent(floor));
        }
      }
    });

    test('at see_doctor_today: the English reply\'s bands', () {
      final presentation = _convert(parseTable(englishReply()));

      expect(
        {for (final c in presentation.differentials) c.id: c.band},
        {
          '_gen_dvt': UrgencyBand.emergency,
          '_gen_cellulitis': UrgencyBand.seeDoctorToday,
          '_gen_sciatica': UrgencyBand.seeDoctorToday,
          '_gen_muscle_strain': UrgencyBand.seeDoctorToday,
          '_gen_peripheral_artery_disease': UrgencyBand.seeDoctorToday,
          '_gen_joint_injury': UrgencyBand.seeDoctorToday,
        },
      );
    });

    test('at self_care changes no band: there is nothing less urgent', () {
      final table = parseTable(englishReply());
      final presentation = _convert(table, floor: UrgencyBand.selfCare);

      expect(
        [for (final c in presentation.differentials) c.band],
        [for (final c in table.causes) c.band],
      );
    });

    test('leaves the table\'s own bands as Gemini gave them', () {
      final table = parseTable(englishReply());
      _convert(table, floor: UrgencyBand.emergency);

      expect(table.causes.last.band, UrgencyBand.selfCare);
    });

    test('gives every cause the service passed in', () {
      for (final service in ['opd', 'etu']) {
        final presentation = _convert(
          parseTable(englishReply()),
          service: service,
        );

        expect(
          presentation.differentials.map((c) => c.service),
          everyElement(service),
        );
      }
    });
  });

  group('the rest of the presentation', () {
    final table = parseTable(englishReply());
    final presentation = _convert(table);

    test('says in words that Gemini wrote it and nobody reviewed it', () {
      expect(presentation.reviewedBy, generatedReviewedBy);
      expect(presentation.reviewedBy, contains('Not reviewed'));
      expect(presentation.reviewedBy, contains('written by Gemini'));
      expect(presentation.reviewedBy, contains('No clinician'));
      expect(presentation.reviewedBy, contains('no translator'));
    });

    test('keeps the possible-causes line off and names no test (D9)', () {
      expect(presentation.showPossibleCauses, isFalse);
      expect(
        presentation.differentials.map((c) => c.likelyTest),
        everyElement(isNull),
      );
    });

    test('puts each generated string in all three languages, word for '
        'word', () {
      LocalizedText all(String text) =>
          LocalizedText(en: text, si: text, ta: text);

      for (final (i, cause) in table.causes.indexed) {
        final converted = presentation.differentials[i];
        expect(converted.label, all(cause.label));
        expect(converted.warningSigns, cause.warningSigns.map(all));
        expect(converted.mustNotMiss, cause.mustNotMiss);
        expect(converted.ageBands, isEmpty);
        expect(converted.sexes, isEmpty);
      }
      for (final (i, question) in table.questions.indexed) {
        final converted = presentation.questions[screening.length + i];
        expect(converted.text, all(question.text));
        expect(converted.label, all(question.label));
        expect(
          converted.answers.map((a) => a.label),
          question.answers.map((a) => all(a.label)),
        );
        expect(converted.answers.map((a) => a.synonyms), everyElement(isEmpty));
        expect(converted.askIf, isEmpty);
        expect(converted.watchFor, isEmpty);
      }
    });

    test('keeps a question\'s short label when the reply gave one', () {
      final converted = _convert(parseTable(validTable()));

      expect(converted.question('_gen_q_first')!.label.en, 'After a fall');
      expect(
        converted.question('_gen_q_first')!.text.en,
        'Did the pain start after a fall?',
      );
    });

    test('caps the questions at their number, screening included', () {
      expect(presentation.questionCap, screening.length + 6);
    });

    test('takes the home-screen texts passed in', () {
      expect(presentation.label, _label);
      expect(presentation.hint, _label, reason: 'the label when left out');
      expect(_convert(table, hint: _hint).hint, _hint);
    });

    test('is the same every time (T4)', () {
      String describe(Presentation p) => jsonEncode({
        'id': p.id,
        'cap': p.questionCap,
        'causes': [
          for (final c in p.differentials)
            [c.id, c.label.en, c.band.json, c.service, c.mustNotMiss],
        ],
        'questions': [
          for (final q in p.questions)
            [q.id, q.text.en, for (final a in q.answers) a.id],
        ],
        'evidence': [
          for (final row in p.evidence) [row.when, row.supports, row.rulesOut],
        ],
      });

      expect(
        describe(_convert(parseTable(englishReply()))),
        describe(presentation),
      );
    });
  });

  group('refuses, as the caller\'s mistake,', () {
    final table = parseTable(validTable());
    Question reviewed(
      String id, {
      bool askFirst = true,
      Map<String, String> askIf = const {},
      String answer = 'yes',
    }) => Question(
      id: id,
      text: _label,
      label: _label,
      answers: [
        AnswerOption(id: answer, label: _label),
        const AnswerOption(id: 'no', label: _label),
      ],
      askFirst: askFirst,
      askIf: askIf,
    );

    test('a blank service', () {
      expect(() => _convert(table, service: ' '), throwsArgumentError);
    });

    test('a question that is not a screening question', () {
      expect(
        () => _convert(table, screening: [reviewed('q_days', askFirst: false)]),
        throwsArgumentError,
      );
    });

    test('a screening question listed twice', () {
      expect(
        () => _convert(table, screening: [reviewed('fits'), reviewed('fits')]),
        throwsArgumentError,
      );
    });

    test('a reviewed id that carries the generated prefix', () {
      expect(
        () => _convert(table, screening: [reviewed('_gen_fits')]),
        throwsArgumentError,
      );
      expect(
        () =>
            _convert(table, screening: [reviewed('fits', answer: '_gen_yes')]),
        throwsArgumentError,
      );
    });

    test('a screening question that waits on one not passed in, which the '
        'engine could never ask', () {
      expect(
        () => _convert(
          table,
          screening: [
            reviewed('vomit_count', askIf: {'vomits': 'yes'}),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => _convert(
          table,
          screening: [
            reviewed('vomits'),
            reviewed('vomit_count', askIf: {'vomits': 'yes'}),
          ],
        ),
        returnsNormally,
      );
    });
  });
}
