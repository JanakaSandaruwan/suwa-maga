// The clinician's scenarios in content/scenarios/ (T05 to T07), run through
// the app over the real content bundle (T18). The format and what fails are
// in support/scenario.dart.
//
// - No content/scenarios/ yet: skipped, saying so. fixture_scenarios_test.dart
//   runs the same suite on fixtures meanwhile.
// - content/scenarios/ there: every file must be well formed, whatever else.
// - No app/assets/content.json: the scenarios can't run, so that part is
//   skipped, saying so. tools/bundle writes it, and while content/ is still
//   incomplete it writes nothing (#46). Once it is there, every scenario runs
//   and an id the bundle doesn't have fails.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'support/scenario.dart';
import 'support/suite.dart';

const _name = 'content/scenarios';

void main() {
  final repo = repoRoot();
  final folder = Directory('${repo.path}/content/scenarios');
  if (!folder.existsSync()) {
    test(
      _name,
      () {},
      skip:
          'content/scenarios/ does not exist yet; T05, T06 and T07 add it. '
          'The same suite runs on fixtures in fixture_scenarios_test.dart, '
          'and this file picks the real scenarios up when they land.',
    );
    return;
  }

  final set = readScenarioFolder(
    folder,
    label: (path) => repoPath(repo, path),
  );
  final bundle = File('${repo.path}/app/assets/content.json');
  if (!bundle.existsSync()) {
    test('$_name: every scenario file is well formed', () {
      expect(set.errors, isEmpty, reason: set.errors.join('\n'));
    });
    test(
      '$_name: run through the app',
      () {},
      skip:
          'There is no app/assets/content.json, so the ${set.scenarios.length} '
          'scenarios in ${set.files.length} files were checked for shape '
          'only. Run tools/bundle to write it; it writes nothing until '
          'content/ is complete (#46).',
    );
    return;
  }

  final ContentBundle content;
  try {
    content = ContentBundle.fromJson(
      jsonDecode(bundle.readAsStringSync()) as Map<String, Object?>,
    );
  } catch (error) {
    test('$_name: the content bundle reads', () {
      fail('app/assets/content.json does not read: $error');
    });
    return;
  }

  defineScenarioSuite(
    name: _name,
    set: set.checkedAgainst(content),
    content: content,
    banned: readBannedTerms(repo),
  );
}
