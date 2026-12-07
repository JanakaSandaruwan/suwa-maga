// The assessment scenarios in content/scenarios/ (T05 to T07), run through
// the app over the real content bundle (T18): everything that is about the
// set as a whole. The test for each scenario is in content/part_K_test.dart;
// content/content_scenarios.dart says how the files share the scenarios.
// The format and what fails are in support/scenario.dart.
//
// - Always: the part files in content/ are parts 1 to N, and the code of
//   each is its one call, so between them they run every scenario once.
// - No content/scenarios/: skipped, saying so. fixture_scenarios_test.dart
//   runs the same suite on fixtures.
// - content/scenarios/ there: every file must be well formed, whatever else.
// - No assessment scenarios in it (say, only tools/eval's `extraction:`
//   lists): the run is skipped, saying so. It is never a pass.
// - No app/assets/content.json: nobody has built the bundle here, so the
//   scenarios can't run and that part is skipped, saying how to build it.
//   CI builds it before the app's tests, so there every scenario runs.
// - Otherwise routing is scored across every scenario; an id the bundle
//   doesn't have fails, and so do a set with no red-flag scenario and a
//   red-flag rule that no red-flag scenario fires (R1). Only this file asks
//   for a scenario for every rule: a part file sees a quarter of the
//   scenarios, which need not fire every rule.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'content/content_scenarios.dart';
import 'support/suite.dart';

const _name = contentScenariosName;

/// The code of part [part]'s file: its import and its one call, each a whole
/// line. A part file may hold nothing else but comments, so nothing in it
/// can keep its scenarios from running: not a call that is only in a
/// comment, not `@Skip` or any other annotation, not a `skip:` argument.
List<String> _partCode(int part) => [
  "import 'content_scenarios.dart';",
  'void main() => contentScenariosPart($part);',
];

/// The lines of [source] that are code: not blank, and not a `//` comment.
List<String> _codeLines(String source) => [
  for (final line in const LineSplitter().convert(source))
    if (line.trim().isNotEmpty && !line.trimLeft().startsWith('//'))
      line.trimRight(),
];

void main() {
  final repo = repoRoot();

  test('$_name: the part files in content/ run every scenario once', () {
    final folder = Directory('${repo.path}/app/test/scenarios/content');
    final code = {
      for (final file in folder.listSync().whereType<File>())
        if (file.path.endsWith('_test.dart'))
          file.uri.pathSegments.last: _codeLines(file.readAsStringSync()),
    };
    // Each test file there is one part, no part is missing or run twice, and
    // a part file's code is its import and its call.
    expect(
      code,
      {
        for (var part = 1; part <= contentScenarioParts; part++)
          partFileName(part): _partCode(part),
      },
      reason:
          'app/test/scenarios/content/ must hold ${partFileName(1)} to '
          '${partFileName(contentScenarioParts)} and no other test file, and '
          'besides comments a part file must hold only its import and its '
          'call, each on one line. Anything else there (an annotation such '
          'as @Skip, a skip: argument, a call that is only in a comment) '
          'could stop that part\'s scenarios running while this test passed.',
    );

    // The parts share any list out whole: every item in exactly one part.
    for (final length in [0, 1, contentScenarioParts + 1, 1000]) {
      final all = [for (var i = 0; i < length; i++) i];
      final dealt = [
        for (var part = 1; part <= contentScenarioParts; part++)
          ...inPart(all, part),
      ];
      expect(dealt..sort(), all, reason: 'a set of $length scenarios');
    }
  });

  switch (ContentScenarios.read(repo)) {
    case ContentScenariosNotReady(:final found, :final why):
      if (found != null) defineWellFormedTest(name: _name, set: found);
      test('$_name: run through the app', () {}, skip: why);
    case final ContentBundleUnreadable unreadable:
      test('$_name: the content bundle reads', () => fail(unreadable.message));
    case ContentScenariosReady(:final set, :final content):
      defineWellFormedTest(name: _name, set: set);
      defineRoutingTest(name: _name, set: set, content: content);
  }
}
