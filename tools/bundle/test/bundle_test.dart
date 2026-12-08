import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga_bundle/bundle.dart';

import 'support.dart';

void main() {
  group('the sample content', () {
    test('builds with no error or warning, and the app reads it back', () {
      final r = run(fixture());
      expect(r.report.all, isEmpty);
      final bundle = expectBundle(r);

      expect(bundle.presentations.map((p) => p.id), [
        'sample_cough',
        'sample_fever',
      ], reason: 'in file-name order');
      expect(bundle.redFlags.rules.map((rule) => rule.id), [
        'rf_sample_bleeding',
        'rf_sample_child_days',
      ]);
      expect(bundle.redFlags.rules.last.ageBands, {AgeBand.under5});
      expect(bundle.notCovered.band, UrgencyBand.seeDoctorSoon);
      expect(bundle.tips.single.published, DateTime(2026, 11, 14));
      expect(bundle.tipTopics.single.id, 'sample_topic');
    });

    test('merges answer labels and synonyms from the vocabulary', () {
      final p = expectBundle(run(fixture())).presentation('sample_fever')!;
      final days = p.question('q_days')!;
      expect(days.answers.map((a) => a.id), ['under_3', '3_plus']);
      expect(days.answer('under_3')!.label.en, 'Under 3 days');
      expect(days.answer('under_3')!.label.si, '[si] Under 3 days');
      expect(days.answer('under_3')!.synonyms, {
        'en': ['two days'],
        'romanised': ['deka'],
      });
      expect(days.answer('3_plus')!.synonyms, isEmpty);
      expect(p.question('q_rash')!.answer('yes')!.label.ta, '[ta] Yes');
    });

    test('resolves warning-sign and test ids into their text', () {
      final p = expectBundle(run(fixture())).presentation('sample_fever')!;
      final b = p.differential('cause_b')!;
      expect(b.likelyTest!.en, 'Sample test');
      expect(b.warningSigns.map((s) => s.en), [
        'Sample warning B',
        'Sample warning A',
      ]);
      expect(
        p.question('q_days')!.watchFor.single.si,
        '[si] Sample warning to watch for',
      );
    });

    test('copies a shared question into each presentation that lists it, '
        'with that presentation\'s ask_first and ask_if', () {
      final bundle = expectBundle(run(fixture()));
      final inFever = bundle
          .presentation('sample_fever')!
          .question('q_screen_bleeding')!;
      final inCough = bundle
          .presentation('sample_cough')!
          .question('q_screen_bleeding')!;
      for (final q in [inFever, inCough]) {
        expect(q.text.en, 'Sample screening question?');
        expect(q.answers.map((a) => a.id), ['yes', 'no']);
        expect(q.watchFor.single.en, 'Sample shared warning');
      }
      expect(inFever.askFirst, isTrue);
      expect(inFever.askIf, isEmpty);
      expect(inCough.askFirst, isFalse);
      expect(inCough.askIf, {'q_cough_kind': 'wet'});
    });

    test('carries show_possible_causes through, false when it is missing', () {
      final docs = fixture();
      fever(docs)['show_possible_causes'] = true;
      final bundle = expectBundle(run(docs));
      expect(bundle.presentation('sample_fever')!.showPossibleCauses, isTrue);
      expect(cough(docs).containsKey('show_possible_causes'), isFalse);
      expect(bundle.presentation('sample_cough')!.showPossibleCauses, isFalse);
      final json =
          (run(fixture()).bundle!['presentations'] as List).first as Map;
      expect(json['show_possible_causes'], isFalse);
    });

    test('reads applies_to [all] as everyone', () {
      final p = expectBundle(run(fixture())).presentation('sample_cough')!;
      expect(p.differential('cough_a')!.ageBands, isEmpty);
      expect(p.differential('cough_a')!.sexes, isEmpty);
      final c = expectBundle(run(fixture()))
          .presentation('sample_fever')!
          .differential('cause_c')!;
      expect(c.ageBands, {AgeBand.under5});
      expect(c.sexes, {Sex.female, Sex.male});
    });

    test(
      'gives the same content the same version, and changed content a new one',
      () {
        final first = run(fixture()).bundle!['content_version'] as String;
        expect(first, matches(RegExp(r'^[0-9a-f]{16}$')));
        expect(run(fixture()).bundle!['content_version'], first);
        final docs = fixture();
        cause(docs, 'cause_a')['band'] = 'emergency';
        expect(run(docs).bundle!['content_version'], isNot(first));
      },
    );

    test('copies model.yaml unchanged', () {
      final docs = fixture();
      final r = run(docs);
      expect(r.bundle!['model'], doc(fixture(), 'model/model.yaml'));
      final model = expectBundle(r).model!;
      expect(model.version, 'sample-0');
      expect(model.prompt, 'Sample prompt.\n');
      expect(model.responseSchema['required'], ['answers']);
    });

    test('reads the directory: district from the file name, quoted fields', () {
      final bundle = expectBundle(run(fixture()));
      final opd = bundle.directory.first;
      expect(opd.id, 'sample_opd');
      expect(opd.district, 'sample_district');
      expect(opd.serviceTypes, ['opd', 'clinic']);
      expect(opd.services.en, 'Sample services, with a comma');
      expect(opd.free, isTrue);
      expect(opd.synthetic, isTrue);
      expect(opd.lastUpdated, DateTime(2026, 12, 1));
      expect(bundle.directory.last.mapsUrl, isNull);
    });
  });

  group('fails on an unreviewed file (T2)', () {
    for (final file in [
      'pathways/sample_fever.yaml',
      'redflags.yaml',
      'not-covered.yaml',
    ]) {
      for (final (name, reviewer) in [
        ('missing', null),
        ('blank', '  '),
        ('only invisible characters', '\u200B\u200D\u00AD'),
      ]) {
        test('$file with reviewed_by $name', () {
          final docs = fixture();
          doc(docs, file)['reviewed_by'] = reviewer;
          expectError(run(docs, allowIncomplete: true), [
            'content/$file: reviewed_by',
            'not reviewed',
            '"Not clinically reviewed: M1 prototype, drafted from <source>"',
            '(T2)',
          ]);
        });
      }
    }
  });

  group('fails on text missing a language (L1)', () {
    test('a cause label', () {
      final docs = fixture();
      (cause(docs, 'cause_a')['label'] as Map).remove('si');
      expectError(run(docs), [
        'differentials[cause_a].label',
        'no si text (L1)',
      ]);
    });

    test('an answer label in the vocabulary', () {
      final docs = fixture();
      final yes =
          (doc(docs, 'vocabulary/common.yaml')['answers'] as Map)['yes'] as Map;
      (yes['label'] as Map)['ta'] = ' ';
      expectError(run(docs), [
        'vocabulary/common.yaml: answers.yes.label',
        'no ta text (L1)',
      ]);
    });

    test('a warning sign', () {
      final docs = fixture();
      (byId(fever(docs), 'warning_signs', 'ws_a')['text'] as Map).remove('en');
      expectError(run(docs), ['warning_signs[ws_a].text', 'no en text (L1)']);
    });

    test('a red-flag reason', () {
      final docs = fixture();
      (byId(doc(docs, 'redflags.yaml'), 'rules', 'rf_sample_bleeding')['reason']
              as Map)['si'] =
          '';
      expectError(run(docs), [
        'rules[rf_sample_bleeding].reason',
        'no si text (L1)',
      ]);
    });

    test('a question with no text at all', () {
      final docs = fixture();
      question(docs, 'q_days').remove('text');
      expectError(run(docs), [
        'questions[q_days].text',
        'needs text in en, si and ta (L1)',
      ]);
    });

    test('a tip', () {
      final docs = fixture();
      final tip = byId(
        doc(docs, 'tips/sample_topic.yaml'),
        'tips',
        'sample_tip',
      );
      (tip['summary'] as Map).remove('ta');
      expectError(run(docs), ['tips[sample_tip].summary', 'no ta text (L1)']);
    });

    test('a directory row', () {
      final docs = fixture();
      directoryRows(docs).first['name_si'] = ' ';
      expectError(run(docs), ['row 1 (sample_opd).name_si', 'no si text (L1)']);
    });

    for (final (name, blank) in [
      ('a zero-width space', '\u200B'),
      ('a zero-width joiner and non-joiner', '\u200D\u200C'),
      ('a byte order mark and a space', '\uFEFF '),
      ('punctuation', '...'),
    ]) {
      test('text of only $name', () {
        final docs = fixture();
        (cause(docs, 'cause_a')['label'] as Map)['si'] = blank;
        expectError(run(docs), [
          'differentials[cause_a].label',
          'no si text (L1)',
        ]);
      });
    }

    test('a directory row of only invisible characters', () {
      final docs = fixture();
      directoryRows(docs).first['hours_ta'] = '\u200C\u200D';
      expectError(run(docs), [
        'row 1 (sample_opd).hours_ta',
        'no ta text (L1)',
      ]);
    });

    test('a synonym of only invisible characters', () {
      final docs = fixture();
      final yes =
          (doc(docs, 'vocabulary/common.yaml')['answers'] as Map)['yes'] as Map;
      yes['synonyms'] = {
        'en': ['yeah', '\u200B'],
      };
      expectError(run(docs), [
        'answers.yes.synonyms.en[1]',
        'expected a word or phrase',
      ]);
    });

    test('a language that is not en, si or ta', () {
      final docs = fixture();
      (cause(docs, 'cause_a')['label'] as Map)['fr'] = 'Cause A';
      expectError(run(docs), [
        'differentials[cause_a].label.fr',
        'unknown language',
      ]);
    });
  });

  group('fails on a cause without', () {
    for (final (key, fragment) in [
      ('band', 'needs a band (D4)'),
      ('service', 'needs a service type'),
      ('likely_test', 'every cause names a likely test (D4)'),
      ('warning_signs', 'at least one warning sign (D6)'),
    ]) {
      test(key, () {
        final docs = fixture();
        cause(docs, 'cause_b').remove(key);
        expectError(run(docs), ['differentials[cause_b].$key', fragment]);
      });
    }

    test('any warning sign, from an empty list (D6)', () {
      final docs = fixture();
      cause(docs, 'cause_b')['warning_signs'] = <Object?>[];
      expectError(run(docs), ['differentials[cause_b].warning_signs', '(D6)']);
    });

    test('a known band', () {
      final docs = fixture();
      cause(docs, 'cause_b')['band'] = 'urgent';
      expectError(run(docs), [
        'differentials[cause_b].band',
        'unknown band "urgent"',
      ]);
    });
  });

  group('fails on an unknown id', () {
    test('a cause in an evidence row', () {
      final docs = fixture();
      (listIn(fever(docs), 'evidence').first as Map)['rules_out'] = ['cause_x'];
      expectError(run(docs), [
        'evidence[0].rules_out',
        'unknown cause "cause_x"',
      ]);
    });

    test('a question in an evidence row', () {
      final docs = fixture();
      (listIn(fever(docs), 'evidence').first as Map)['when'] = {
        'q_nowhere': 'yes',
      };
      expectError(run(docs), [
        'evidence[0].when.q_nowhere',
        'not in this presentation\'s questions',
      ]);
    });

    test('another presentation\'s question, in an evidence row', () {
      final docs = fixture();
      (listIn(fever(docs), 'evidence').first as Map)['when'] = {
        'q_cough_kind': 'dry',
      };
      expectError(run(docs), [
        'evidence[0].when.q_cough_kind',
        'not in this presentation\'s questions',
      ]);
    });

    test('an answer that is not its question\'s, in an evidence row', () {
      final docs = fixture();
      (listIn(fever(docs), 'evidence').first as Map)['when'] = {
        'q_days': 'yes',
      };
      expectError(run(docs), [
        'evidence[0].when.q_days',
        '"yes" is not an answer of "q_days"',
      ]);
    });

    test('a question in ask_if', () {
      final docs = fixture();
      question(docs, 'q_rash')['ask_if'] = {'q_nowhere': 'yes'};
      expectError(run(docs), [
        'questions[q_rash].ask_if.q_nowhere',
        'not in this presentation\'s questions',
      ]);
    });

    test('an answer in ask_if', () {
      final docs = fixture();
      question(docs, 'q_rash')['ask_if'] = {'q_days': 'yes'};
      expectError(run(docs), [
        'questions[q_rash].ask_if.q_days',
        '"yes" is not an answer of "q_days"',
      ]);
    });

    test('a question in a red-flag rule', () {
      final docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_child_days',
      )['when'] = {
        'q_nowhere': 'yes',
      };
      expectError(run(docs), [
        'rules[rf_sample_child_days].when.q_nowhere',
        'unknown question "q_nowhere"',
      ]);
    });

    test('an answer in a red-flag rule', () {
      final docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_child_days',
      )['when'] = {
        'q_days': 'yes',
      };
      expectError(run(docs), [
        'rules[rf_sample_child_days].when.q_days',
        '"yes" is not an answer of "q_days"',
      ]);
    });

    test('an answer with no label in the vocabulary', () {
      final docs = fixture();
      question(docs, 'q_days')['answers'] = ['under_3', '3_plus', 'unsure'];
      expectError(run(docs), [
        'questions[q_days].answers',
        'answer "unsure" has no label in content/vocabulary/',
      ]);
    });

    test('a warning sign', () {
      final docs = fixture();
      cause(docs, 'cause_a')['warning_signs'] = ['ws_nowhere'];
      expectError(run(docs), [
        'differentials[cause_a].warning_signs',
        'unknown warning sign "ws_nowhere"',
      ]);
    });

    test('a test', () {
      final docs = fixture();
      cause(docs, 'cause_a')['likely_test'] = 't_nowhere';
      expectError(run(docs), [
        'differentials[cause_a].likely_test',
        'unknown test "t_nowhere"',
      ]);
    });

    test('a question listed by id that nothing defines', () {
      final docs = fixture();
      listIn(fever(docs), 'questions').add({'id': 'q_nowhere'});
      expectError(run(docs), [
        'questions[q_nowhere]',
        'unknown question "q_nowhere"',
      ]);
    });

    test('a misspelt key', () {
      final docs = fixture();
      cause(docs, 'cause_a')['must_not_mis'] = true;
      expectError(run(docs), [
        'differentials[cause_a].must_not_mis',
        'unknown key',
      ]);
    });

    test('a presentation id that is not its file name', () {
      final docs = fixture();
      fever(docs)['presentation'] = 'fever';
      expectError(run(docs), [
        'sample_fever.yaml: presentation',
        'must match the file name',
      ]);
    });
  });

  group('ids are defined once', () {
    test('a question defined in two presentations', () {
      final docs = fixture();
      listIn(cough(docs), 'questions').add({...question(docs, 'q_days')});
      // Files are read in name order, so sample_cough's comes first.
      expectError(run(docs), [
        'sample_fever.yaml: questions[q_days]',
        'already defined in content/pathways/sample_cough.yaml',
      ]);
    });

    test('a shared question defined again in a presentation', () {
      final docs = fixture();
      final shared = byId(
        doc(docs, 'redflags.yaml'),
        'questions',
        'q_screen_bleeding',
      );
      listIn(fever(docs), 'questions')
        ..removeWhere((q) => (q as Map)['id'] == 'q_screen_bleeding')
        ..add({...shared, 'ask_first': true});
      expectError(run(docs), [
        'questions[q_screen_bleeding]',
        'already defined in content/redflags.yaml',
        'list only its id here',
      ]);
    });

    test('a question listed by id that another presentation defines', () {
      final docs = fixture();
      listIn(cough(docs), 'questions').add({'id': 'q_days'});
      expectError(run(docs), [
        'sample_cough.yaml: questions[q_days]',
        'defined once, in content/redflags.yaml',
      ]);
    });

    test('an answer value labelled in two vocabulary files', () {
      final docs = fixture();
      final common =
          doc(docs, 'vocabulary/common.yaml')['answers']
              as Map<String, Object?>;
      (doc(docs, 'vocabulary/sample_cough.yaml')['answers']
              as Map<String, Object?>)['yes'] =
          common['yes'];
      expectError(run(docs), [
        'vocabulary/sample_cough.yaml: answers.yes',
        'already has a label in content/vocabulary/common.yaml',
      ]);
    });

    test('a warning sign defined in two files', () {
      final docs = fixture();
      listIn(
        cough(docs),
        'warning_signs',
      ).add({'id': 'ws_a', 'text': text('Another A')});
      expectError(run(docs), [
        'sample_fever.yaml: warning_signs[ws_a]',
        'already defined in content/pathways/sample_cough.yaml',
      ]);
    });

    test('two causes with the same label in one language', () {
      final docs = fixture();
      (cause(docs, 'cause_b')['label'] as Map)['ta'] = '[ta] Sample cause A';
      expectError(run(docs), [
        'differentials[cause_b].label',
        'the ta label is the same as cause "cause_a"',
      ]);
    });
  });

  group('the names in the possible-causes line (D9)', () {
    // cause_b and cause_c take cause_a's label: one disease, three causes.
    void oneName(Map<String, Object?> docs) {
      for (final id in ['cause_b', 'cause_c']) {
        cause(docs, id)['label'] = text('Sample cause A');
      }
    }

    test('two causes of one disease share one label, the same in every '
        'language', () {
      final docs = fixture();
      cause(docs, 'cause_b')['label'] = text('Sample cause A');
      final p = expectBundle(run(docs)).presentation('sample_fever')!;
      expect(
        p.differential('cause_b')!.label,
        p.differential('cause_a')!.label,
      );
      expect(
        p.differential('cause_c')!.label,
        isNot(p.differential('cause_a')!.label),
      );
    });

    test('fails on two labels the same in two languages and not the third', () {
      final docs = fixture();
      cause(docs, 'cause_b')['label'] = {
        ...text('Sample cause A'),
        'ta': '[ta] Sample cause B',
      };
      expectError(run(docs), [
        'sample_fever.yaml: differentials[cause_b].label',
        'the en label is the same as cause "cause_a"\'s',
        'but the ta label is not written the same '
            '("[ta] Sample cause B", "[ta] Sample cause A")',
        'causes of one disease share one name, the same in en, si and ta',
      ]);
    });

    test('fails on two labels that differ only in how they are written, which '
        'the app would show as two names', () {
      final docs = fixture();
      cause(docs, 'cause_b')['label'] = {
        ...text('Sample cause A'),
        'en': 'sample  cause a',
      };
      expectError(run(docs), [
        'differentials[cause_b].label',
        'the en label is the same as cause "cause_a"\'s',
        'but the en label is not written the same '
            '("sample  cause a", "Sample cause A")',
      ]);
    });

    test('the switch may be off where every cause has one name', () {
      final docs = fixture();
      oneName(docs);
      expectBundle(run(docs));
    });

    test('fails on the switch on where every cause has one name', () {
      final docs = fixture();
      oneName(docs);
      fever(docs)['show_possible_causes'] = true;
      expectError(run(docs), [
        'sample_fever.yaml: show_possible_causes',
        'is on, but no card could show two names',
        'two or three different names, never one (D9)',
      ]);
    });

    test('fails on the switch on where the second name is only in the '
        'emergency band, which shows none', () {
      final docs = fixture();
      cause(docs, 'cause_b')['label'] = text('Sample cause A');
      cause(docs, 'cause_c')
        ..['band'] = 'emergency'
        ..['service'] = 'etu';
      fever(docs)['show_possible_causes'] = true;
      expectError(run(docs), [
        'show_possible_causes',
        'is on, but no card could show two names',
      ]);

      // The same table with the second name outside the emergency band.
      cause(docs, 'cause_c')
        ..['band'] = 'see_doctor_soon'
        ..['service'] = 'opd';
      expectBundle(run(docs));
    });

    test('fails on the switch on where no one person has two names', () {
      // cause_a and cause_b are one disease, for children under 5; cause_c
      // is another, for people of 65 and over.
      final docs = fixture();
      cause(docs, 'cause_b')['label'] = text('Sample cause A');
      for (final id in ['cause_a', 'cause_b']) {
        cause(docs, id)['applies_to'] = {
          'age_bands': ['under_5'],
        };
      }
      cause(docs, 'cause_c')['applies_to'] = {
        'age_bands': ['65_plus'],
      };
      fever(docs)['show_possible_causes'] = true;
      expectError(run(docs), [
        'show_possible_causes',
        'is on, but no card could show two names',
      ]);

      // Men of 65 and over are a second group, so still no two names; with
      // cause_c for everyone, a child under 5 has two.
      cause(docs, 'cause_c')['applies_to'] = {
        'age_bands': ['65_plus'],
        'sex': ['male'],
      };
      expectError(run(docs), ['is on, but no card could show two names']);
      cause(docs, 'cause_c').remove('applies_to');
      expectBundle(run(docs));
    });

    test('the switch may be on with one name and an other common cause', () {
      final docs = fixture();
      oneName(docs);
      fever(docs)['show_possible_causes'] = true;
      fever(docs)['other_common_causes'] = [text('Sample other cause')];
      final p = expectBundle(run(docs)).presentation('sample_fever')!;
      expect(p.showPossibleCauses, isTrue);
      expect(p.otherCommonCauses.single.en, 'Sample other cause');
    });

    test('carries other_common_causes through in file order, none when it is '
        'missing', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        text('Sample other cause'),
        text('Another sample cause'),
      ];
      final bundle = expectBundle(run(docs));
      final p = bundle.presentation('sample_fever')!;
      expect(p.otherCommonCauses.map((c) => c.en), [
        'Sample other cause',
        'Another sample cause',
      ]);
      expect(p.otherCommonCauses.first.si, '[si] Sample other cause');
      expect(p.otherCommonCauses.first.ta, '[ta] Sample other cause');
      expect(bundle.presentation('sample_cough')!.otherCommonCauses, isEmpty);
      final json = (run(fixture()).bundle!['presentations'] as List)
          .cast<Map<String, Object?>>();
      for (final presentation in json) {
        expect(presentation.containsKey('other_common_causes'), isFalse);
      }
    });

    test('fails on an other common cause missing a language (L1)', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        text('Sample other cause')..remove('ta'),
      ];
      expectError(run(docs), [
        'sample_fever.yaml: other_common_causes[0]',
        'no ta text (L1)',
      ]);
    });

    test('fails on an other common cause with the name of a cause in the '
        'table', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        text('Sample other cause'),
        text('Sample cause B'),
      ];
      expectError(run(docs), [
        'sample_fever.yaml: other_common_causes[1]',
        'the en name is the same as cause "cause_b"\'s label',
        'under a name no cause has in any language (D9)',
      ]);
    });

    test('fails on an other common cause with a cause\'s name in one language '
        'only, however it is written', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        {...text('Sample other cause'), 'si': '[SI]  sample cause c'},
      ];
      expectError(run(docs), [
        'other_common_causes[0]',
        'the si name is the same as cause "cause_c"\'s label',
      ]);
    });

    test('fails on two other common causes with one name', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        text('Sample other cause'),
        {...text('Another sample cause'), 'ta': '[ta] Sample other cause'},
      ];
      expectError(run(docs), [
        'other_common_causes[1]',
        'the ta name is the same as other_common_causes[0]\'s',
      ]);
    });

    test('fails on more than two other common causes', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        for (final n in ['one', 'two', 'three']) text('Sample other $n'),
      ];
      expectError(run(docs), [
        'sample_fever.yaml: other_common_causes',
        'lists 3: at most 2',
      ]);
    });

    test('fails on an other common cause that is more than a name', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [
        {...text('Sample other cause'), 'band': 'self_care'},
      ];
      expect(run(docs).bundle, isNull);
      expect(
        errorsOf(run(docs)),
        contains(contains('sample_fever.yaml: other_common_causes[0]')),
      );
    });
  });

  group('screening questions and gates', () {
    test(
      'fails when ask_first questions alone reach the question cap (C11)',
      () {
        final docs = fixture();
        fever(docs)['question_cap'] = 1;
        expectError(run(docs), [
          'sample_fever.yaml: question_cap',
          '1 screening questions (ask_first) alone reach the cap of 1',
        ]);
        fever(docs)['question_cap'] = 2;
        expectBundle(run(docs));
      },
    );

    test(
      'fails when an ask_first question waits on one that is not ask_first',
      () {
        final docs = fixture();
        question(docs, 'q_rash')['ask_first'] = true;
        expectError(run(docs), [
          'questions[q_rash].ask_if.q_days',
          'screening question "q_rash" (ask_first) waits on "q_days", which is not ask_first',
        ]);
        question(docs, 'q_days')['ask_first'] = true;
        expectBundle(run(docs));
      },
    );

    test('fails on an ask_if loop', () {
      final docs = fixture();
      question(docs, 'q_days')['ask_if'] = {'q_rash': 'yes'};
      expectError(run(docs), [
        'ask_if loops back on itself',
        'q_days → q_rash → q_days',
      ]);
    });

    test('fails on a question that waits on itself', () {
      final docs = fixture();
      question(docs, 'q_rash')['ask_if'] = {'q_rash': 'yes'};
      expectError(run(docs), [
        'questions[q_rash].ask_if.q_rash',
        'cannot wait on its own answer',
      ]);
    });

    group('a question that can rule out a cause behind ask_if gates', () {
      Map<String, Object?> yesNo(String id, [Map<String, String>? askIf]) => {
        'id': id,
        'text': text('Sample $id?'),
        'label': text(id),
        'answers': ['yes', 'no'],
        'ask_if': ?askIf,
      };

      test('two gates deep, gets no warning: the engine follows gates to any '
          'depth (#55)', () {
        final docs = fixture();
        listIn(fever(docs), 'questions').addAll([
          yesNo('q_gate_one'),
          yesNo('q_gate_two', {'q_gate_one': 'yes'}),
          yesNo('q_deep', {'q_gate_two': 'yes'}),
        ]);
        listIn(fever(docs), 'evidence').add({
          'when': {'q_deep': 'yes'},
          'rules_out': ['cause_c'],
        });
        final r = run(docs);
        expectBundle(r);
        expect(warningsOf(r), isEmpty);
      });

      test('warns when its way needs one gate answered two ways, which only '
          'extraction can open', () {
        // q_deep waits on q_left and q_right; q_left waits on q_top: yes,
        // q_right on q_top: no.
        final docs = fixture();
        final right = yesNo('q_right', {'q_top': 'no'});
        listIn(fever(docs), 'questions').addAll([
          yesNo('q_top'),
          yesNo('q_left', {'q_top': 'yes'}),
          right,
          yesNo('q_deep', {'q_left': 'yes', 'q_right': 'yes'}),
        ]);
        listIn(fever(docs), 'evidence').add({
          'when': {'q_deep': 'yes'},
          'rules_out': ['cause_c'],
        });
        final r = run(docs);
        expectBundle(r);
        expect(warningsOf(r), [
          allOf(
            contains('questions[q_deep]'),
            contains('no chain of button answers opens it'),
            contains('"q_top" answered both "yes" and "no"'),
          ),
        ]);

        // Both gates on q_top: yes, a diamond, and the way opens.
        right['ask_if'] = {'q_top': 'yes'};
        expect(warningsOf(run(docs)), isEmpty);
      });
    });
  });

  group('fails on banned card text (D3)', () {
    test('a warning sign naming a medicine', () {
      final docs = fixture();
      byId(fever(docs), 'warning_signs', 'ws_a')['text'] = text(
        'Take Samplomycins now',
      );
      expectError(run(docs), [
        'warning_signs[ws_a].text',
        'the en text names a medicine ("samplomycin*")',
      ]);
    });

    test('a likely test naming a condition', () {
      final docs = fixture();
      byId(fever(docs), 'tests', 't_sample')['text'] = text(
        'Test for samplitis',
      );
      expectError(run(docs), [
        'tests[t_sample].text',
        'names a condition ("samplitis")',
      ]);
    });

    test('a red-flag reason giving a dose', () {
      final docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_bleeding',
      )['reason'] = text(
        'took 500mg',
      );
      expectError(run(docs), [
        'rules[rf_sample_bleeding].reason',
        'gives a dose ("500mg")',
      ]);
    });

    test('the not-covered card giving fluid advice', () {
      final docs = fixture();
      byId(
        doc(docs, 'not-covered.yaml'),
        'warning_signs',
        'ws_not_covered',
      )['text'] = text(
        'Drink plenty, and rest',
      );
      expectError(run(docs), [
        'not-covered.yaml: warning_signs[ws_not_covered].text',
        'gives diet or fluid advice',
      ]);
    });

    test('a watch_for sign stating a conclusion', () {
      final docs = fixture();
      byId(fever(docs), 'warning_signs', 'ws_days')['text'] = text(
        '80% of the time this is serious',
      );
      expectError(run(docs), [
        'warning_signs[ws_days].text',
        'states a conclusion ("80%")',
      ]);
    });

    test('only in the language it is in', () {
      final docs = fixture();
      byId(fever(docs), 'warning_signs', 'ws_a')['text'] = {
        'en': 'Sample warning A',
        'si': '[si] Sample warning A',
        'ta': '[ta] samplomycin',
      };
      expectError(run(docs), ['the ta text names a medicine']);
    });

    test('but a cause label may name a condition (D9)', () {
      final docs = fixture();
      cause(docs, 'cause_a')['label'] = text('Samplitis');
      expectBundle(run(docs));
    });

    test('a cause label stating a conclusion', () {
      final docs = fixture();
      cause(docs, 'cause_a')['label'] = text('Diagnosed samplitis');
      expectError(run(docs), [
        'differentials[cause_a].label',
        'states a conclusion ("diagnos*")',
      ]);
    });

    test('a cause label naming a medicine', () {
      final docs = fixture();
      cause(docs, 'cause_a')['label'] = text('Samplomycin reaction');
      expectError(run(docs), [
        'differentials[cause_a].label',
        'names a medicine',
      ]);
    });

    test('and an other common cause may name a condition (D9)', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [text('Samplitis')];
      final p = expectBundle(run(docs)).presentation('sample_fever')!;
      expect(p.otherCommonCauses.single.en, 'Samplitis');
    });

    test('an other common cause stating a conclusion', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [text('Diagnosed samplitis')];
      expectError(run(docs), [
        'sample_fever.yaml: other_common_causes[0]',
        'states a conclusion ("diagnos*")',
      ]);
    });

    test('an other common cause naming a medicine', () {
      final docs = fixture();
      fever(docs)['other_common_causes'] = [text('Samplomycin reaction')];
      expectError(run(docs), ['other_common_causes[0]', 'names a medicine']);
    });

    test('the names in the possible-causes line are the only card text that '
        'may name a condition: beside them, a warning sign, a likely test, a '
        'red-flag reason and the not-covered card still fail', () {
      // One pathway whose cause label and other common cause both name the
      // condition, which is allowed; the same word in any other text a card
      // shows is not.
      Map<String, Object?> named() {
        final docs = fixture();
        cause(docs, 'cause_a')['label'] = text('Samplitis');
        fever(docs)['other_common_causes'] = [text('Another samplitis')];
        return docs;
      }

      expectBundle(run(named()));

      final edits = <String, void Function(Map<String, Object?>)>{
        'sample_fever.yaml: warning_signs[ws_a].text': (docs) =>
            byId(fever(docs), 'warning_signs', 'ws_a')['text'] = text(
              'Samplitis',
            ),
        'sample_fever.yaml: tests[t_sample].text': (docs) =>
            byId(fever(docs), 'tests', 't_sample')['text'] = text('Samplitis'),
        'redflags.yaml: rules[rf_sample_bleeding].reason': (docs) => byId(
          doc(docs, 'redflags.yaml'),
          'rules',
          'rf_sample_bleeding',
        )['reason'] = text('Samplitis'),
        'not-covered.yaml: warning_signs[ws_not_covered].text': (docs) => byId(
          doc(docs, 'not-covered.yaml'),
          'warning_signs',
          'ws_not_covered',
        )['text'] = text('Samplitis'),
      };
      for (final MapEntry(key: where, value: edit) in edits.entries) {
        final docs = named();
        edit(docs);
        expectError(run(docs), [where, 'names a condition ("samplitis")']);
      }
    });

    test('a tip giving fluid advice, though a tip may name a condition', () {
      final docs = fixture();
      final tip = byId(
        doc(docs, 'tips/sample_topic.yaml'),
        'tips',
        'sample_tip',
      );
      tip['title'] = text('Avoiding samplitis');
      expectBundle(run(docs));
      tip['body'] = text('Drink plenty of water');
      expectError(run(docs), [
        'tips[sample_tip].body',
        'gives diet or fluid advice',
      ]);
    });

    test('not question text, which may ask about a condition', () {
      final docs = fixture();
      question(docs, 'q_rash')['text'] = text(
        'Have you been told you have samplitis?',
      );
      expectBundle(run(docs));
    });
  });

  group('red flags', () {
    for (final (name, pattern) in [
      ('spaces', '  '),
      ('punctuation', '?!'),
      ('a zero-width joiner', '\u200D'),
    ]) {
      test('fail on a pattern of only $name, which can never match (R3)', () {
        final docs = fixture();
        final rule = byId(
          doc(docs, 'redflags.yaml'),
          'rules',
          'rf_sample_bleeding',
        );
        (rule['patterns'] as Map)['si'] = ['[si] sample bleeding', pattern];
        expectError(run(docs), [
          'rules[rf_sample_bleeding].patterns.si[1]',
          'no letter or digit, so it can never match (R3)',
        ]);
      });
    }

    test('warn on text patterns in only some languages (R3)', () {
      final docs = fixture();
      final rule = byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_bleeding',
      );
      (rule['patterns'] as Map)
        ..remove('ta')
        ..remove('romanised');
      final r = run(docs);
      expectBundle(r);
      expect(warningsOf(r), [
        allOf(
          contains('rules[rf_sample_bleeding].patterns'),
          contains('no ta, romanised patterns'),
          contains('(R3)'),
        ),
      ]);
    });

    test('fail on a rule with neither answers nor patterns', () {
      final docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_child_days',
      ).remove('when');
      expectError(run(docs), [
        'rules[rf_sample_child_days]',
        'needs answers (when) or text patterns',
      ]);
    });

    test('fail on a rule whose only patterns can never match', () {
      final docs = fixture();
      final rule = byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_bleeding',
      );
      rule.remove('when');
      rule['patterns'] = {
        'en': ['...'],
      };
      expectError(run(docs), [
        'rules[rf_sample_bleeding]',
        'needs answers (when) or text patterns',
      ]);
    });

    test('fail when there are none (R1)', () {
      final docs = fixture();
      doc(docs, 'redflags.yaml')['rules'] = <Object?>[];
      expectError(run(docs), [
        'redflags.yaml: rules',
        'no red-flag rules (R1)',
      ]);
    });

    test('may name a question from any presentation', () {
      final docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_child_days',
      )['when'] = {
        'q_cough_kind': 'wet',
      };
      expectBundle(run(docs));
    });
  });

  group('the not-covered card', () {
    test('fails with no warning signs (C10, D6)', () {
      final docs = fixture();
      doc(docs, 'not-covered.yaml')['warning_signs'] = <Object?>[];
      expectError(run(docs), [
        'not-covered.yaml: warning_signs',
        'at least one warning sign (C10, D6)',
      ]);
    });

    test('fails with no band or service', () {
      for (final key in ['band', 'service']) {
        final docs = fixture();
        doc(docs, 'not-covered.yaml').remove(key);
        expectError(run(docs), ['not-covered.yaml: $key', 'missing']);
      }
    });

    test('resolves its optional likely test', () {
      final docs = fixture();
      doc(docs, 'not-covered.yaml')['likely_test'] = 't_sample';
      expect(expectBundle(run(docs)).notCovered.likelyTest!.en, 'Sample test');
    });
  });

  group('the directory', () {
    test('fails when no row offers a cause\'s service', () {
      final docs = fixture();
      directoryRows(docs).first['service_types'] = 'clinic';
      expectError(run(docs), [
        'differentials[cough_a].service',
        'no directory row offers service "opd"',
      ]);
    });

    test('fails when no row offers the not-covered card\'s service', () {
      final docs = fixture();
      doc(docs, 'not-covered.yaml')['service'] = 'etu';
      directoryRows(docs).last['service_types'] = 'opd';
      expectError(run(docs), [
        'not-covered.yaml: service',
        'no directory row offers service "etu"',
      ]);
    });

    test('may offer a service no card names', () {
      final bundle = expectBundle(run(fixture()));
      expect(bundle.directory.first.serviceTypes, contains('clinic'));
    });

    test('fails when no row offers etu, the emergency card\'s service', () {
      final docs = fixture();
      directoryRows(docs).last['service_types'] = 'opd';
      expectError(run(docs), [
        'content/directory/',
        'no directory row offers "etu"',
      ]);
    });

    test('fails on a bad date, flag, link or column', () {
      var docs = fixture();
      directoryRows(docs).first['last_updated'] = '2026-02-30';
      expectError(run(docs), ['row 1 (sample_opd).last_updated', 'YYYY-MM-DD']);

      docs = fixture();
      directoryRows(docs).first['free'] = 'yes';
      expectError(run(docs), [
        'row 1 (sample_opd).free',
        'expected true or false',
      ]);

      docs = fixture();
      directoryRows(docs).first['maps_url'] = 'http://maps.example.invalid';
      expectError(run(docs), ['row 1 (sample_opd).maps_url', 'https://']);

      docs = fixture();
      (doc(docs, 'directory/sample_district.csv')['columns'] as List).add(
        'phone',
      );
      expectError(run(docs), [
        'sample_district.csv: header',
        'unknown column "phone"',
      ]);
    });
  });

  group('fails on a service the card has no label for (D4)', () {
    const fix =
        'needs outcome_service_clinic in app/lib/l10n/app_en.arb, '
        'app_si.arb and app_ta.arb';

    test('on a cause', () {
      final docs = fixture();
      byId(cough(docs), 'differentials', 'cough_b')['service'] = 'clinic';
      expectError(run(docs), [
        'sample_cough.yaml: differentials[cough_b].service',
        'the card has no label for service "clinic": one of opd, etu',
        fix,
      ]);
    });

    test('on the not-covered card', () {
      final docs = fixture();
      doc(docs, 'not-covered.yaml')['service'] = 'clinic';
      expectError(run(docs), [
        'not-covered.yaml: service',
        'the card has no label for service "clinic"',
        fix,
      ]);
    });

    test('etu is one of them, so a cause may send a patient there', () {
      final docs = fixture();
      cause(docs, 'cause_a')['service'] = 'etu';
      expectBundle(run(docs));
    });

    test('the card services are the ones the app has labels for', () {
      final labelled = RegExp(r'^outcome_service_([a-z0-9_]+)$');
      for (final lang in ['en', 'si', 'ta']) {
        final arb = jsonDecode(
          File('../../app/lib/l10n/app_$lang.arb').readAsStringSync(),
        ) as Map<String, Object?>;
        final services = {
          for (final key in arb.keys)
            if (labelled.firstMatch(key) case final m?) m[1]!,
        }..remove('other');
        expect(services, cardServices, reason: 'app_$lang.arb');
      }
      final screen = File('../../app/lib/features/outcome/outcome_screen.dart')
          .readAsStringSync();
      for (final service in cardServices) {
        expect(
          screen,
          contains("'$service' => l10n.outcome_service_$service"),
          reason: 'OutcomeScreen shows the $service label',
        );
      }
    });
  });

  group('the model spec', () {
    test('fails when model.yaml is missing', () {
      final docs = fixture()..remove('model/model.yaml');
      expectError(run(docs), [
        'model/model.yaml',
        'the extraction prompt and schema (C5)',
      ]);
    });

    for (final key in ['version', 'prompt', 'response_schema']) {
      test('fails when it lacks $key', () {
        final docs = fixture();
        doc(docs, 'model/model.yaml').remove(key);
        expectError(run(docs), ['model/model.yaml: $key', 'missing']);
      });
    }
  });

  group('content that is not all there yet', () {
    test('is an error by default', () {
      final docs = fixture()
        ..remove('redflags.yaml')
        ..remove('pathways/sample_cough.yaml');
      final r = run(docs);
      expectError(r, ['redflags.yaml', 'the red-flag list (R1)']);
      expectError(r, [
        'pathways/sample_cough.yaml',
        'the sample_cough presentation (C9)',
      ]);
    });

    test('with allowIncomplete, is a notice, and nothing is written', () {
      final docs = fixture()
        ..removeWhere((path, _) => path != 'banned-terms.yaml');
      final r = run(docs, allowIncomplete: true);
      expect(errorsOf(r), isEmpty);
      expect(r.complete, isFalse);
      expect(r.bundle, isNull);
      expect(
        noticesOf(r),
        containsAll([
          contains('redflags.yaml'),
          contains('not-covered.yaml'),
          contains('pathways/sample_fever.yaml'),
          contains('model/model.yaml'),
          contains('directory/'),
        ]),
      );
    });

    test('with allowIncomplete, still checks everything that is there', () {
      final docs = fixture()..remove('model/model.yaml');
      cause(docs, 'cause_a').remove('band');
      final r = run(docs, allowIncomplete: true);
      expectError(r, ['differentials[cause_a].band', '(D4)']);
    });

    test('with allowIncomplete, lets a pathway list a shared question before '
        'redflags.yaml is there', () {
      final docs = fixture()..remove('redflags.yaml');
      final r = run(docs, allowIncomplete: true);
      expect(errorsOf(r), isEmpty);
      expect(
        noticesOf(r),
        contains(contains('question "q_screen_bleeding" is not defined here')),
      );
    });

    test('with allowIncomplete, lets a red flag name a question from a pathway '
        'that is not there yet, but not once every pathway is', () {
      var docs = fixture()..remove('pathways/sample_fever.yaml');
      var r = run(docs, allowIncomplete: true);
      expect(errorsOf(r), isEmpty);
      expect(
        noticesOf(r),
        contains(contains('rules[rf_sample_child_days].when.q_days')),
      );

      docs = fixture();
      byId(
        doc(docs, 'redflags.yaml'),
        'rules',
        'rf_sample_child_days',
      )['when'] = {
        'q_nowhere': 'yes',
      };
      r = run(docs, allowIncomplete: true);
      expectError(r, ['unknown question "q_nowhere"']);
    });

    test('with allowIncomplete, lets a cause use a warning sign that '
        'redflags.yaml defines before it is there', () {
      final docs = fixture()..remove('redflags.yaml');
      cause(docs, 'cause_a')['warning_signs'] = ['ws_shared'];
      final r = run(docs, allowIncomplete: true);
      expect(errorsOf(r), isEmpty);
      expect(
        noticesOf(r),
        contains(
          allOf(
            contains('differentials[cause_a].warning_signs'),
            contains('unknown warning sign "ws_shared"'),
            contains('content/redflags.yaml not there'),
          ),
        ),
      );
      expectError(run(docs), ['unknown warning sign "ws_shared"']);
    });

    test('with allowIncomplete, lets a cause use a test that another '
        'pathway defines before it is there', () {
      final docs = fixture()..remove('pathways/sample_cough.yaml');
      cause(docs, 'cause_a')['likely_test'] = 't_cough';
      final r = run(docs, allowIncomplete: true);
      expect(errorsOf(r), isEmpty);
      expect(
        noticesOf(r),
        contains(
          allOf(
            contains('differentials[cause_a].likely_test'),
            contains('unknown test "t_cough"'),
            contains('content/pathways/sample_cough.yaml not there'),
          ),
        ),
      );
      expectError(run(docs), ['unknown test "t_cough"']);
    });

    test('with allowIncomplete, still fails on an unknown warning sign or '
        'test once every file that could define it is there', () {
      var docs = fixture()..remove('model/model.yaml');
      cause(docs, 'cause_a')['warning_signs'] = ['ws_nowhere'];
      expectError(run(docs, allowIncomplete: true), [
        'unknown warning sign "ws_nowhere"',
      ]);

      docs = fixture()..remove('model/model.yaml');
      cause(docs, 'cause_a')['likely_test'] = 't_nowhere';
      expectError(run(docs, allowIncomplete: true), [
        'unknown test "t_nowhere"',
      ]);
    });

    test('with allowIncomplete, still fails on an unreviewed file while '
        'another is not there', () {
      final docs = fixture()..remove('redflags.yaml');
      cause(docs, 'cause_a')['warning_signs'] = ['ws_shared'];
      fever(docs)['reviewed_by'] = null;
      expectError(run(docs, allowIncomplete: true), [
        'sample_fever.yaml: reviewed_by',
        'not reviewed',
      ]);
    });

    test(
      'with allowIncomplete, lets an answer wait for vocabulary/common.yaml',
      () {
        final docs = fixture()..remove('vocabulary/common.yaml');
        final r = run(docs, allowIncomplete: true);
        expect(errorsOf(r), isEmpty);
        expect(noticesOf(r), contains(contains('answer "yes" has no label')));
        expectError(run(fixture()..remove('vocabulary/common.yaml')), [
          'answer "yes" has no label',
        ]);
      },
    );

    test('never lets the banned-terms list be missing', () {
      final docs = fixture()..remove('banned-terms.yaml');
      expectError(run(docs, allowIncomplete: true), [
        'banned-terms.yaml',
        'missing',
      ]);
    });
  });

  test('the C9 presentations are the ones a full build needs', () {
    expect(c9Presentations, {'fever', 'cough_breathing'});
    expect(emergencyService, 'etu');
    expect(cardServices, {'opd', 'etu'});
  });
}
