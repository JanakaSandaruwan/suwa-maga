// The scenario format (support/scenario.dart): a well-formed file reads, and
// every malformed one is reported with its file and scenario, so the real
// scenarios fail loudly once content/scenarios/ exists.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'support/fixture_content.dart';
import 'support/scenario.dart';

const _full = '''
assessment:
  - id: full
    presentation: fever
    language: si
    age_band: under_5
    sex: male
    text: "una dawas dekak"
    extracted: {fever_days: 2_to_4_days}
    answers: {breathing_hard: "no", bleeding: "no"}
    not_sure: [drowsy]
    fixes: {fever_days: under_2_days}
    tags: [romanised_check]
    expect:
      band: see_doctor_today
      red_flag: none
      presentation: fever
      service: opd
      not_covered: false
      capped: true
      questions: [breathing_hard, bleeding]
extraction:
  - id: left_to_tools_eval
    language: en
''';

/// A scenario with [fields] in place of the minimal ones.
String _one(String fields) =>
    '''
assessment:
  - id: s1
$fields
''';

const _minimal = '''
    presentation: fever
    language: en
    age_band: 18_to_64
    sex: female
    expect: {band: self_care}''';

List<String> _errors(String yaml) =>
    parseScenarioFile(yaml, file: 'f.yaml').errors;

void main() {
  test('a file with every field reads, and the extraction list is left '
      'to tools/eval', () {
    final set = parseScenarioFile(_full, file: 'full.yaml');

    expect(set.errors, isEmpty);
    final s = set.scenarios.single;
    expect(s.id, 'full');
    expect(s.file, 'full.yaml');
    expect(s.presentation, 'fever');
    expect(s.language, AppLanguage.si);
    expect(s.ageBand, AgeBand.under5);
    expect(s.sex, Sex.male);
    expect(s.text, 'una dawas dekak');
    expect(s.extracted, {'fever_days': '2_to_4_days'});
    expect(s.answers, {'breathing_hard': 'no', 'bleeding': 'no'});
    expect(s.notSure, {'drowsy'});
    expect(s.fixes, {'fever_days': 'under_2_days'});
    expect(s.tags, {'romanised_check'});
    expect(s.expect.band, UrgencyBand.seeDoctorToday);
    expect(s.expect.redFlag, noRedFlag);
    expect(s.expect.presentation, 'fever');
    expect(s.expect.service, 'opd');
    expect(s.expect.notCovered, isFalse);
    expect(s.expect.capped, isTrue);
    expect(s.expect.questions, ['breathing_hard', 'bleeding']);
    expect(s.script, 'romanised');
    expect(idProblems(s, fixtureContent()), isEmpty);
  });

  test('band emergency is the emergency card, with a rule or no red_flag, '
      'and the outcome card in the emergency band with red_flag none', () {
    /// (expects the emergency card, expects the emergency-band outcome card)
    (bool, bool) read(String fields) {
      final set = parseScenarioFile(
        _one(_minimal.replaceFirst('band: self_care', fields)),
        file: 'f.yaml',
      );
      expect(set.errors, isEmpty, reason: fields);
      final s = set.scenarios.single;
      return (s.expectsEmergencyCard, s.expectsEmergencyOutcome);
    }

    expect(read('band: emergency'), (true, false));
    expect(read('band: emergency, red_flag: rf_x'), (true, false));
    expect(read('band: emergency, red_flag: none'), (false, true));
    expect(read('band: emergency, red_flag: none, service: etu'), (
      false,
      true,
    ));
    expect(read('band: emergency, red_flag: none, not_covered: true'), (
      false,
      true,
    ));
    expect(read('band: see_doctor_today'), (false, false));
    expect(read('band: self_care, red_flag: none'), (false, false));
  });

  test('a file with only an extraction list has no assessment scenarios '
      'and no errors', () {
    final set = parseScenarioFile(
      'extraction:\n  - id: e\n',
      file: 'eval.yaml',
    );

    expect(set.scenarios, isEmpty);
    expect(set.errors, isEmpty);
  });

  group('a malformed file is an error naming the file', () {
    final cases = {
      'not YAML': ('assessment: [', 'not valid YAML'),
      'empty': ('', 'expected a map'),
      'a list': ('- id: a', 'expected a map'),
      'an unknown top-level key': ('assesment: []', 'unknown key "assesment"'),
      'assessment not a list': ('assessment: {id: a}', 'must be a list'),
    };
    for (final MapEntry(key: name, value: (yaml, message)) in cases.entries) {
      test(name, () {
        final errors = _errors(yaml);
        expect(errors, hasLength(1));
        expect(errors.single, startsWith('f.yaml'));
        expect(errors.single, contains(message));
      });
    }
  });

  group('a malformed scenario is an error naming the file and scenario', () {
    final cases = {
      'an item that is not a map': (
        'assessment:\n  - just text\n',
        'f.yaml, assessment item 1: expected a map',
      ),
      'no id': ('assessment:\n  - presentation: fever\n', '"id" must be text'),
      'an unknown key': (
        _one('$_minimal\n    answer: {}'),
        'unknown key "answer"',
      ),
      'no language': (
        _one(_minimal.replaceFirst('    language: en\n', '')),
        '"language" must be text',
      ),
      'an unknown language': (
        _one(_minimal.replaceFirst('language: en', 'language: fr')),
        '"language" has an unknown value "fr"',
      ),
      'an unknown age band': (
        _one(_minimal.replaceFirst('18_to_64', '18_to_65')),
        '"age_band" has an unknown value',
      ),
      'an unknown sex': (
        _one(_minimal.replaceFirst('sex: female', 'sex: f')),
        '"sex" has an unknown value',
      ),
      'neither presentation nor text': (
        _one(_minimal.replaceFirst('presentation: fever', 'tags: []')),
        'give "presentation", or "text"',
      ),
      'extracted without text': (
        _one('$_minimal\n    extracted: {fever_days: 2_to_4_days}'),
        '"extracted" needs "text"',
      ),
      'answers that are not a map': (
        _one('$_minimal\n    answers: [fever_days]'),
        '"answers" must map question ids to answer ids',
      ),
      'a question both answered and not sure': (
        _one(
          '$_minimal\n    answers: {bleeding: "no"}\n    not_sure: [bleeding]',
        ),
        'bleeding is both answered and "not_sure"',
      ),
      'no expect': (
        _one(_minimal.replaceFirst('expect: {band: self_care}', 'tags: []')),
        '"expect" must be a map',
      ),
      'no band': (
        _one(_minimal.replaceFirst('band: self_care', 'capped: true')),
        '"expect.band" is required',
      ),
      'an unknown band': (
        _one(_minimal.replaceFirst('self_care', 'see_doctor_now')),
        '"expect.band" has an unknown value "see_doctor_now"',
      ),
      'an unknown expect key': (
        _one(
          _minimal.replaceFirst('band: self_care', 'band: self_care, card: x'),
        ),
        'unknown key "expect.card"',
      ),
      'a red flag on a band that is not emergency': (
        _one(
          _minimal.replaceFirst(
            'band: self_care',
            'band: self_care, red_flag: rf_x',
          ),
        ),
        'so "expect.band" must be emergency',
      ),
      'the not-covered card as the emergency card': (
        _one(
          _minimal.replaceFirst(
            'band: self_care',
            'band: emergency, not_covered: true',
          ),
        ),
        'never the emergency card',
      ),
      'the not-covered card as the emergency card for a rule': (
        _one(
          _minimal.replaceFirst(
            'band: self_care',
            'band: emergency, red_flag: rf_x, not_covered: true',
          ),
        ),
        'never the emergency card',
      ),
      'capped not true or false': (
        _one(
          _minimal.replaceFirst(
            'band: self_care',
            'band: self_care, capped: 3',
          ),
        ),
        '"expect.capped" must be true or false',
      ),
      'questions not a list': (
        _one(
          _minimal.replaceFirst(
            'band: self_care',
            'band: self_care, questions: a',
          ),
        ),
        '"expect.questions" must be a list',
      ),
    };
    for (final MapEntry(key: name, value: (yaml, message)) in cases.entries) {
      test(name, () {
        final set = parseScenarioFile(yaml, file: 'f.yaml');
        expect(set.scenarios, isEmpty, reason: 'the bad scenario is dropped');
        expect(set.errors, hasLength(1), reason: set.errors.join('\n'));
        expect(set.errors.single, startsWith('f.yaml, '));
        expect(set.errors.single, contains(message));
      });
    }

    test('one bad scenario leaves the good ones in the file', () {
      final set = parseScenarioFile('''
assessment:
  - id: good
$_minimal
  - id: bad
$_minimal
    colour: red
''', file: 'f.yaml');

      expect(set.scenarios.map((s) => s.id), ['good']);
      expect(set.errors.single, 'f.yaml, bad: unknown key "colour"');
    });
  });

  group('ids are checked against the content bundle', () {
    final content = fixtureContent();
    List<String> problems(String fields) => parseScenarioFile(
      _one(fields),
      file: 'f.yaml',
    ).checkedAgainst(content).errors;

    test('a scenario with known ids passes', () {
      expect(problems(_minimal), isEmpty);
    });

    final cases = {
      'an unknown presentation': (
        _minimal.replaceFirst('presentation: fever', 'presentation: rash'),
        'unknown presentation "rash"',
      ),
      'a question not in the bank': (
        '$_minimal\n    answers: {wheeze: "no"}',
        'answers: question "wheeze" is not in the bank',
      ),
      'an answer the question does not have': (
        '$_minimal\n    answers: {fever_days: 3_days}',
        'answers: "3_days" is not an answer to "fever_days"',
      ),
      'a bad fix': (
        '$_minimal\n    fixes: {bleeding: maybe}',
        'fixes: "maybe" is not an answer to "bleeding"',
      ),
      'a bad extracted answer': (
        '$_minimal\n    text: hot\n    extracted: {nope: "yes"}',
        'extracted: question "nope" is not in the bank',
      ),
      'a not-sure question not in the bank': (
        '$_minimal\n    not_sure: [phlegm]',
        'not_sure: question "phlegm" is not in the bank',
      ),
      'an expected question not in the bank': (
        _minimal.replaceFirst(
          'band: self_care',
          'band: self_care, questions: [wheeze]',
        ),
        'expect.questions: question "wheeze" is not in the bank',
      ),
      'an unknown red flag': (
        _minimal.replaceFirst(
          'band: self_care',
          'band: emergency, red_flag: rf_nope',
        ),
        'expect.red_flag: unknown rule "rf_nope"',
      ),
    };
    for (final MapEntry(key: name, value: (fields, message)) in cases.entries) {
      test(name, () {
        final errors = problems(fields);
        expect(errors, hasLength(1), reason: errors.join('\n'));
        expect(errors.single, 'f.yaml, s1: $message');
      });
    }

    test('the open prompt may answer any presentation\'s questions', () {
      expect(
        problems(
          '${_minimal.replaceFirst('presentation: fever', 'text: cough')}\n'
          '    extracted: {cough_weeks: under_1_week}',
        ),
        isEmpty,
      );
    });
  });

  test('a folder is read in path order, nested files included, and an id '
      'used twice is an error that drops both', () {
    final dir = Directory.systemTemp.createTempSync('t18_scenarios_');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory('${dir.path}/fever').createSync();
    File('${dir.path}/fever/b.yaml').writeAsStringSync(_one(_minimal));
    File('${dir.path}/a.yml')
        .writeAsStringSync(_one(_minimal).replaceFirst('s1', 's0'));
    File('${dir.path}/fever/c.yaml').writeAsStringSync(_one(_minimal));
    File('${dir.path}/notes.txt').writeAsStringSync('not a scenario');

    final set = readScenarioFolder(
      dir,
      label: (path) => path.substring(dir.path.length + 1),
    );

    expect(set.files, ['a.yml', 'fever/b.yaml', 'fever/c.yaml']);
    expect(set.scenarios.map((s) => s.id), ['s0']);
    expect(set.errors, [
      's1: the id is used more than once (fever/b.yaml, fever/c.yaml)',
    ]);
  });

  test('the script tag follows tools/eval', () {
    expect(scriptOf(null, AppLanguage.si), 'buttons');
    expect(scriptOf('fever two days', AppLanguage.en), 'english');
    expect(scriptOf('una dawas dekak', AppLanguage.si), 'romanised');
    expect(scriptOf('ලේ වමනය', AppLanguage.si), 'native');
    expect(scriptOf('இருமல்', AppLanguage.ta), 'native');
    expect(scriptOf('since morning ලේ වමනය', AppLanguage.si), 'code_mixed');
  });
}
