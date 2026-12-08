// No typed sentence in an `extraction:` list of content/scenarios/ fires a
// red-flag rule for its own age band (E3, V3; T63, #137). tools/eval sends
// those sentences to Gemini. In the app a typed sentence that fires a rule
// gives the emergency card and never reaches the model, so one that fires
// is a sentence the eval measures and the app never sends.
// support/extraction.dart says what is read and what fails.
//
// - Always: the check itself, on the fixtures in extraction_fixtures/ over
//   the fixture bundle's red-flag rules. A sentence that fires makes it
//   fail, naming the scenario, the rule and the file.
// - No content/scenarios/: skipped, saying so.
// - content/scenarios/ there: every `extraction:` list must read, whatever
//   else.
// - No app/assets/content.json: nobody has built the bundle here, so there
//   are no rules to run the sentences against and that test is skipped,
//   saying how to build it. CI builds it before the app's tests.
// - Otherwise every typed sentence is run through the app's matcher,
//   ContentRedFlagMatcher over the bundle's rules, with its scenario's age
//   band. The test prints how many sentences it read and from which files,
//   so a file that stops loading shows in the log. With no typed sentence at
//   all it fails: a check of nothing is never a pass.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'support/extraction.dart';
import 'support/fixture_content.dart';
import 'support/suite.dart';

const _name = 'content/scenarios';

/// The fixture scenario files of this test, from the repo's root.
const _fixtures = 'app/test/scenarios/extraction_fixtures';

/// Fails, listing everything wrong, unless [check] passes. The test of
/// `content/scenarios/` and the tests of the check on fixtures both go
/// through this, so what fails a fixture here fails the real sentences.
void _expectNoSentenceFires(ExtractionRedFlagCheck check) {
  if (check.failures.isEmpty) return;
  fail(
    [
      check.summary,
      ...check.failures,
      if (check.fired.isNotEmpty)
        'A typed sentence that fires a red-flag rule gives the emergency '
            'card and never reaches the model (E3), so it is not an '
            'extraction scenario: tools/eval would measure a sentence the '
            'app never sends. Reword it so that no pattern matches, or take '
            'the scenario out of the "extraction:" list. The rules for those '
            'lists are at the top of content/scenarios/extraction/'
            'english.yaml.',
    ].join('\n'),
  );
}

/// A matcher for the failure [_expectNoSentenceFires] raises, by its message.
Matcher _failsSaying(Object? message) =>
    throwsA(isA<TestFailure>().having((f) => f.message, 'message', message));

/// One extraction scenario with [fields], as a scenario file.
String _one(String fields) =>
    '''
extraction:
  - id: e1
$fields
''';

void main() {
  final repo = repoRoot();

  group('the extraction red-flag check, on fixtures', () {
    final rules = fixtureContent().redFlags.rules;

    ExtractionSentences read(String folder) => readExtractionFolder(
      Directory('${repo.path}/$folder'),
      label: (path) => repoPath(repo, path),
    );

    test('a sentence that fires a red-flag rule fails the check, naming the '
        'scenario, the rule and the file', () {
      final check = ExtractionRedFlagCheck(read(_fixtures), rules);

      expect(check.read.errors, isEmpty);
      expect(check.fired, [
        '$_fixtures/fires/typed.yaml, fx_fires_cannot_breathe: fires '
            'rf_breathing_hard for age band 18_to_64 (en pattern "cannot '
            'breathe"): "I have a cough with phlegm and at night I cannot '
            'breathe"',
        '$_fixtures/fires/typed.yaml, fx_fires_le_vamane: fires '
            'rf_vomiting_blood for age band 65_plus (romanised pattern "le '
            'vamane"): "una dawas dekak, ude idan le vamane yanawa"',
      ]);
      expect(check.failures, check.fired);
      expect(
        () => _expectNoSentenceFires(check),
        _failsSaying(
          allOf([
            contains('$_fixtures/fires/typed.yaml, fx_fires_cannot_breathe'),
            contains('fires rf_breathing_hard'),
            contains('$_fixtures/fires/typed.yaml, fx_fires_le_vamane'),
            contains('fires rf_vomiting_blood'),
            contains('6 typed extraction sentences read from 2 files'),
            contains('2 fire a rule'),
            // The sentences that fire nothing, and the typed red flags of
            // the assessment lists, are not named.
            isNot(contains('fx_fires_clear')),
            isNot(contains('fx_clear')),
            isNot(contains('fx_assessment')),
          ]),
        ),
      );
    });

    test('sentences that fire nothing pass; an assessment list, a file '
        'without an extraction list and a spoken scenario are not run', () {
      final got = read('$_fixtures/clear');

      expect(got.errors, isEmpty);
      expect(
        [for (final s in got.typed) s.id],
        ['fx_clear_fever_days', 'fx_clear_romanised'],
      );
      expect(got.typed.first.file, '$_fixtures/clear/both_lists.yaml');
      expect(got.typed.first.ageBand, AgeBand.age18To64);
      expect(
        got.typed.first.text,
        'I have had a fever for three days and my body aches',
      );
      expect(got.typed.last.ageBand, AgeBand.age65Plus);
      expect(got.spoken, 1);
      expect(got.files, ['$_fixtures/clear/both_lists.yaml']);

      final check = ExtractionRedFlagCheck(got, rules);
      expect(check.fired, isEmpty);
      expect(check.failures, isEmpty);
      _expectNoSentenceFires(check);
      expect(
        check.summary,
        '2 typed extraction sentences read from 1 file and run through the '
        'red-flag matcher, each for its own age band, against '
        '${rules.length} rules: 0 fire a rule; 1 spoken scenario not run '
        '(nothing is typed); $_fixtures/clear/both_lists.yaml 2',
      );
    });

    test('a sentence is run for its own age band: it fails the check only '
        'where the rule applies (R5)', () {
      final adultsOnly = RedFlagRule(
        id: 'rf_chest_pain_adult',
        reason: fixtureText('chest pain'),
        patterns: const {
          'en': ['chest pain'],
        },
        ageBands: const {AgeBand.age18To64, AgeBand.age65Plus},
      );
      final got = parseExtractionFile('''
extraction:
  - {id: chest_under_5, age_band: under_5, text: "a cough, no chest pain"}
  - {id: chest_5_to_17, age_band: 5_to_17, text: "a cough, no chest pain"}
  - {id: chest_18_to_64, age_band: 18_to_64, text: "a cough, no chest pain"}
  - {id: chest_65_plus, age_band: 65_plus, text: "a cough, no chest pain"}
''', file: 'bands.yaml');

      expect(got.errors, isEmpty);
      expect(got.typed, hasLength(4));
      expect(ExtractionRedFlagCheck(got, [adultsOnly]).fired, [
        'bands.yaml, chest_18_to_64: fires rf_chest_pain_adult for age band '
            '18_to_64 (en pattern "chest pain"): "a cough, no chest pain"',
        'bands.yaml, chest_65_plus: fires rf_chest_pain_adult for age band '
            '65_plus (en pattern "chest pain"): "a cough, no chest pain"',
      ]);
    });

    test('a check of nothing is never a pass: no typed sentence, or no rule '
        'that reads text, fails', () {
      const noSentence =
          'no typed extraction sentence was read: nothing was checked';
      const noPattern =
          'no red-flag rule has a text pattern: no sentence could fire';
      final typed = read('$_fixtures/clear');
      final spokenOnly = parseExtractionFile(
        _one('    audio: clip.m4a\n    age_band: under_5'),
        file: 'spoken.yaml',
      );
      expect(spokenOnly.errors, isEmpty);
      expect(spokenOnly.spoken, 1);

      // Rules that fire on answers only: the matcher reads no text for them.
      final answersOnly = [
        for (final rule in rules)
          if (rule.patterns.isEmpty) rule,
      ];
      expect(answersOnly, isNotEmpty);

      for (final (check, failure) in [
        (
          ExtractionRedFlagCheck(const ExtractionSentences(), rules),
          noSentence,
        ),
        (ExtractionRedFlagCheck(spokenOnly, rules), noSentence),
        (ExtractionRedFlagCheck(typed, const []), noPattern),
        (ExtractionRedFlagCheck(typed, answersOnly), noPattern),
      ]) {
        expect(check.failures, [failure]);
        expect(
          () => _expectNoSentenceFires(check),
          _failsSaying(contains(failure)),
        );
      }
    });

    test('a file with no extraction list, or an empty one, has no sentences '
        'and no errors', () {
      for (final yaml in [
        'assessment:\n  - id: a\n',
        'assessment: []\nextraction:\n',
        'extraction: []\n',
      ]) {
        final got = parseExtractionFile(yaml, file: 'f.yaml');
        expect(got.typed, isEmpty, reason: yaml);
        expect(got.spoken, 0, reason: yaml);
        expect(got.errors, isEmpty, reason: yaml);
      }
    });

    group('what cannot be read is an error naming the file and the scenario, '
        'and fails the check', () {
      const band = '    age_band: 18_to_64';
      final cases = {
        'not YAML': ('extraction: [', 'f.yaml: not valid YAML: '),
        'empty': ('', 'f.yaml: expected a map with an '),
        'a list': ('- id: e1', 'f.yaml: expected a map with an '),
        'extraction not a list': (
          'extraction: {id: e1}',
          'f.yaml: "extraction" must be a list',
        ),
        'an item that is not a map': (
          'extraction:\n  - just text\n',
          'f.yaml, extraction item 1: expected a map',
        ),
        'no id': (
          'extraction:\n  - text: "fever"\n$band\n',
          'f.yaml, extraction item 1: "id" must be text',
        ),
        'neither text nor audio': (
          _one(band),
          'f.yaml, e1: give "text" or "audio"',
        ),
        'text that is a number': (
          _one('    text: 30\n$band'),
          'f.yaml, e1: "text" must be text',
        ),
        'blank text': (
          _one('    text: "  "\n$band'),
          'f.yaml, e1: "text" must be text',
        ),
        'no age band': (
          _one('    text: "fever"'),
          'f.yaml, e1: "age_band" must be text',
        ),
        'an unknown age band': (
          _one('    text: "fever"\n    age_band: 18_to_65'),
          'f.yaml, e1: "age_band" has an unknown value "18_to_65"',
        ),
      };
      for (final MapEntry(key: name, value: (yaml, message)) in cases.entries) {
        test(name, () {
          final got = parseExtractionFile(yaml, file: 'f.yaml');

          expect(got.typed, isEmpty);
          expect(got.errors, [startsWith(message)]);
          expect(
            ExtractionRedFlagCheck(got, rules).failures,
            contains(startsWith(message)),
          );
        });
      }

      test('one scenario that cannot be read does not hide the others', () {
        final got = parseExtractionFile('''
extraction:
  - {id: before, age_band: under_5, text: "fever"}
  - {id: broken, text: "I cannot breathe"}
  - {id: after, age_band: 18_to_64, text: "I cannot breathe"}
''', file: 'f.yaml');

        expect([for (final s in got.typed) s.id], ['before', 'after']);
        expect(got.errors, ['f.yaml, broken: "age_band" must be text']);
        final check = ExtractionRedFlagCheck(got, rules);
        expect(check.failures, [
          'f.yaml, broken: "age_band" must be text',
          'f.yaml, after: fires rf_breathing_hard for age band 18_to_64 (en '
              'pattern "cannot breathe"): "I cannot breathe"',
        ]);
        expect(
          check.summary,
          startsWith('2 typed extraction sentences read from 1 file and '),
        );
        expect(check.summary, endsWith(' rules: 1 fires a rule; f.yaml 2'));
      });
    });
  });

  final folder = Directory('${repo.path}/content/scenarios');
  const fires =
      '$_name: no typed extraction sentence fires a red-flag rule for its '
      'own age band (E3)';
  if (!folder.existsSync()) {
    test(
      fires,
      () {},
      skip:
          'content/scenarios/ does not exist, so there is no extraction list '
          'to read. The check runs on fixtures meanwhile.',
    );
    return;
  }
  final read = readExtractionFolder(
    folder,
    label: (path) => repoPath(repo, path),
  );

  test('$_name: every extraction list reads', () {
    expect(read.errors, isEmpty, reason: read.errors.join('\n'));
  });

  final bundle = File('${repo.path}/app/assets/content.json');
  if (!bundle.existsSync()) {
    test(
      fires,
      () {},
      skip:
          'There is no app/assets/content.json: nobody has built the content '
          'bundle here, so there are no red-flag rules to run the '
          '${read.typed.length} typed extraction sentences against. To run '
          'them, build it: cd tools/bundle && dart run bin/bundle.dart. CI '
          'builds it before the app\'s tests, so there every sentence is run.',
    );
    return;
  }

  test(fires, () {
    final ContentBundle content;
    try {
      content = ContentBundle.fromJson(
        jsonDecode(bundle.readAsStringSync()) as Map<String, Object?>,
      );
    } catch (error) {
      fail('app/assets/content.json does not read: $error');
    }
    final check = ExtractionRedFlagCheck(read, content.redFlags.rules);
    // In the log on every run, so a file that stops loading shows up.
    debugPrint('$_name: ${check.summary}');
    _expectNoSentenceFires(check);
  });
}
