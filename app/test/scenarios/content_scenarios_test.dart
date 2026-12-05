// The clinician's scenarios in content/scenarios/ (T05 to T07), run through
// the app over the real content bundle (T18). The format and what fails are
// in support/scenario.dart.
//
// - No content/scenarios/ yet: skipped, saying so. fixture_scenarios_test.dart
//   runs the same suite on fixtures meanwhile.
// - content/scenarios/ there: every file must be well formed, whatever else.
// - No assessment scenarios in it yet (say, only tools/eval's `extraction:`
//   lists): the run is skipped, saying so. It is never a pass.
// - No app/assets/content.json: the scenarios can't run, so that part is
//   skipped, saying so. tools/bundle writes it, and while content/ is still
//   incomplete it writes nothing (#46).
// - Otherwise every scenario runs; an id the bundle doesn't have fails, and
//   so does a set with no red-flag scenario.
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
  final set = folder.existsSync()
      ? readScenarioFolder(folder, label: (path) => repoPath(repo, path))
      : null;
  final bundle = File('${repo.path}/app/assets/content.json');

  if (notReadyToRun(set, hasBundle: bundle.existsSync()) case final why?) {
    if (set != null) {
      test('$_name: every scenario file is well formed', () {
        expect(set.errors, isEmpty, reason: set.errors.join('\n'));
      });
    }
    test('$_name: run through the app', () {}, skip: why);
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
    set: set!.checkedAgainst(content),
    content: content,
    banned: readBannedTerms(repo),
  );
}
