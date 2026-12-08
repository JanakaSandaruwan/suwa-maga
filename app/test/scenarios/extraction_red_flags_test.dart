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
//   else. And every file under content/scenarios/extraction/ must be read
//   and have an `extraction:` list with at least one scenario (T68, #147):
//   a file there that nothing reads, or one whose list is gone, fails both
//   tests below by name. No number of files or sentences is written here,
//   so a smaller set still passes when a file is deleted or moved out of
//   that folder, when scenarios are taken out of a list that keeps one, or
//   when a typed scenario is made spoken. The diff, and the count for each
//   file in the printed line, show those.
// - No app/assets/content.json: nobody has built the bundle here, so there
//   are no rules to run the sentences against and that test is skipped,
//   saying how to build it. CI builds it before the app's tests.
// - Otherwise every typed sentence is run through the app's matcher,
//   ContentRedFlagMatcher over the bundle's rules, with its scenario's age
//   band. The test prints how many sentences it read, from which files, and
//   the content version of the bundle whose rules it ran. Those rules are
//   the ones in app/assets/content.json on disk: a bundle built before a
//   pattern was added to content/redflags.yaml runs the old patterns, and
//   the version in the line, beside the one tools/bundle prints, shows it.
//   With no typed sentence at all it fails: a check of nothing is never a
//   pass.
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

/// One typed extraction scenario that fires no rule, as a scenario file.
final _typed = _one('    text: "fever for two days"\n    age_band: 18_to_64');

/// A `scenarios/` folder holding [files], each a path under it and what the
/// file says, in a temporary folder that goes when the test ends. It stands
/// for `content/scenarios/`: `scenarios/extraction/` is its folder of
/// extraction files.
Directory _scenarios(Map<String, String> files) {
  final root = Directory.systemTemp.createTempSync('extraction_folder_');
  addTearDown(() => root.deleteSync(recursive: true));
  for (final MapEntry(key: path, value: says) in files.entries) {
    File('${root.path}/scenarios/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(says);
  }
  return Directory('${root.path}/scenarios');
}

/// The folder of extraction files in [scenarios].
Directory _extractionIn(Directory scenarios) =>
    Directory('${scenarios.path}/extraction');

/// [scenarios] read as the test of `content/scenarios/` reads that folder:
/// every file under `scenarios/extraction/` must be an extraction file.
/// Files are named from `scenarios/` on.
ExtractionSentences _readScenarios(
  Directory scenarios, {
  bool extractionOnly = true,
}) => readExtractionFolder(
  scenarios,
  label: (path) => path.substring(scenarios.parent.path.length + 1),
  extractionOnly: extractionOnly ? _extractionIn(scenarios) : null,
);

/// The error for [file], under `scenarios/extraction/`, that nothing reads.
String _notRead(String file) =>
    'scenarios/extraction/$file: not read, because its name does not end in '
    '.yaml or .yml; every file under scenarios/extraction/ must be a '
    'scenario file';

/// The error for [file], under `scenarios/extraction/`, that is read and
/// has no extraction scenario.
String _noScenario(String file) =>
    'scenarios/extraction/$file: no "extraction" list with at least one '
    'scenario; every file under scenarios/extraction/ must have one';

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

    group('in the folder of extraction files, a file that is not read, or '
        'has no extraction list with a scenario, fails the check by name', () {
      test('a file renamed so that nothing reads it: fewer sentences are '
          'read, none fires, and the check fails', () {
        final scenarios = _scenarios({
          'extraction/english.yaml': _typed,
          'extraction/tamil.yaml': _typed,
        });
        final whole = ExtractionRedFlagCheck(_readScenarios(scenarios), rules);
        expect(whole.read.typed, hasLength(2));
        expect(whole.failures, isEmpty);
        _expectNoSentenceFires(whole);

        File('${scenarios.path}/extraction/tamil.yaml')
            .renameSync('${scenarios.path}/extraction/tamil.yaml.off');
        final check = ExtractionRedFlagCheck(_readScenarios(scenarios), rules);

        expect(check.read.typed, hasLength(1));
        expect(check.fired, isEmpty);
        expect(check.read.errors, [_notRead('tamil.yaml.off')]);
        expect(check.failures, [_notRead('tamil.yaml.off')]);
        expect(
          () => _expectNoSentenceFires(check),
          _failsSaying(
            allOf([
              contains('scenarios/extraction/tamil.yaml.off: not read'),
              contains('1 typed extraction sentence read from 1 file'),
              contains('0 fire a rule'),
            ]),
          ),
        );
      });

      test('every file there must end in .yaml or .yml and have an '
          'extraction list with a scenario, typed or spoken; a file '
          'elsewhere needs neither', () {
        final scenarios = _scenarios({
          'extraction/a_typed.yaml': _typed,
          // Its clip is outside the folder, as the rule asks: under it, a
          // clip is one more file that is not a scenario file.
          'extraction/b_spoken.yml': _one(
            '    audio: ../clips/clip.m4a\n    age_band: under_5',
          ),
          'clips/clip.m4a': 'a clip, for the test\n',
          // It would fire rf_breathing_hard: it is not read at all.
          'extraction/c_renamed.yaml.off': _one(
            '    text: "I cannot breathe"\n    age_band: 18_to_64',
          ),
          'extraction/d_no_list.yaml': 'assessment: []\n',
          'extraction/deeper/notes.txt': 'not a scenario file\n',
          'extraction/e_bare.yaml': 'extraction:\n',
          'extraction/f_empty.yaml': 'extraction: []\n',
          'extraction/g_misspelt.yaml': _typed.replaceFirst(
            'extraction:',
            'extractions:',
          ),
          // Named by its own error, and not a second time.
          'extraction/h_broken.yaml': 'extraction: {id: e1}\n',
          'fever/assessment.yaml': 'assessment: []\n',
          'fever/notes.md': 'not a scenario file\n',
        });
        const broken =
            'scenarios/extraction/h_broken.yaml: "extraction" must be a list';
        final got = _readScenarios(scenarios);

        expect(
          [for (final s in got.typed) s.file],
          ['scenarios/extraction/a_typed.yaml'],
        );
        expect(got.spoken, 1);
        expect(got.errors, [
          broken,
          _notRead('c_renamed.yaml.off'),
          _noScenario('d_no_list.yaml'),
          _notRead('deeper/notes.txt'),
          _noScenario('e_bare.yaml'),
          _noScenario('f_empty.yaml'),
          _noScenario('g_misspelt.yaml'),
        ]);
        final check = ExtractionRedFlagCheck(got, rules);
        expect(check.fired, isEmpty);
        expect(check.failures, got.errors);
        expect(
          () => _expectNoSentenceFires(check),
          _failsSaying(
            allOf([for (final error in got.errors) contains(error)]),
          ),
        );
        expect(
          extractionOnlyErrors(
            _extractionIn(scenarios),
            label: (path) => path.substring(scenarios.parent.path.length + 1),
          ),
          got.errors.skip(1),
        );

        // The rule is for the folder named, and for no other.
        expect(_readScenarios(scenarios, extractionOnly: false).errors, [
          broken,
        ]);

        // With only its two good files, the folder passes.
        for (final file in _extractionIn(
          scenarios,
        ).listSync(recursive: true).whereType<File>()) {
          if (!file.path.endsWith('a_typed.yaml') &&
              !file.path.endsWith('b_spoken.yml')) {
            file.deleteSync();
          }
        }
        final good = _readScenarios(scenarios);
        expect(good.errors, isEmpty);
        expect(good.typed, hasLength(1));
        expect(good.spoken, 1);
        _expectNoSentenceFires(ExtractionRedFlagCheck(good, rules));
      });

      test('a folder that is not there, or has no file in it, is an error: '
          'the rule would hold of nothing', () {
        const nothing =
            'scenarios/extraction/: no file in it, so no extraction scenario '
            'was read from it';
        final scenarios = _scenarios({'fever/both.yaml': _typed});

        expect(_readScenarios(scenarios).errors, [nothing]);
        _extractionIn(scenarios).createSync();
        expect(_readScenarios(scenarios).errors, [nothing]);
        Directory('${scenarios.path}/extraction/deeper').createSync();
        expect(_readScenarios(scenarios).errors, [nothing]);

        final check = ExtractionRedFlagCheck(_readScenarios(scenarios), rules);
        expect(check.read.typed, hasLength(1));
        expect(check.fired, isEmpty);
        expect(
          () => _expectNoSentenceFires(check),
          _failsSaying(contains(nothing)),
        );
      });
    });

    test('a check against a bundle names the bundle\'s content version, in '
        'its summary and in a failure', () {
      final bundle = fixtureContent();
      expect(bundle.contentVersion, isNotEmpty);
      final version = 'of content version ${bundle.contentVersion}';

      final clear = ExtractionRedFlagCheck.ofBundle(
        read('$_fixtures/clear'),
        bundle,
      );
      expect(clear.contentVersion, bundle.contentVersion);
      expect(clear.failures, isEmpty);
      expect(
        clear.summary,
        '2 typed extraction sentences read from 1 file and run through the '
        'red-flag matcher, each for its own age band, against '
        '${rules.length} rules $version: 0 fire a rule; 1 spoken scenario '
        'not run (nothing is typed); $_fixtures/clear/both_lists.yaml 2',
      );

      // The same rules, so the same sentences fire.
      final fires = ExtractionRedFlagCheck.ofBundle(read(_fixtures), bundle);
      expect(fires.fired, ExtractionRedFlagCheck(read(_fixtures), rules).fired);
      expect(fires.fired, hasLength(2));
      expect(
        () => _expectNoSentenceFires(fires),
        _failsSaying(
          contains('against ${rules.length} rules $version: 2 fire a rule'),
        ),
      );

      // Given rules alone, the summary names no version.
      final rulesAlone = ExtractionRedFlagCheck(
        read('$_fixtures/clear'),
        rules,
      );
      expect(rulesAlone.contentVersion, isNull);
      expect(rulesAlone.summary, isNot(contains('content version')));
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
  // content/scenarios/extraction/ holds extraction files and nothing else, so
  // a file there that is not read, or has no scenario, is one of the errors.
  final read = readExtractionFolder(
    folder,
    label: (path) => repoPath(repo, path),
    extractionOnly: Directory('${folder.path}/extraction'),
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
    final check = ExtractionRedFlagCheck.ofBundle(read, content);
    // In the log on every run: what was read, and which bundle's rules ran.
    debugPrint('$_name: ${check.summary}');
    _expectNoSentenceFires(check);
  });
}
