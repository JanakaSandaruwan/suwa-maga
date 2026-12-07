// The scenario harness on its own fixtures (T18): the scenarios in
// fixtures/ over the fixture bundle in support/fixture_content.dart, test
// text only. Over the real content, the part files in
// app/test/scenarios/content/ run each scenario of content/scenarios/, and
// content_scenarios_test.dart scores routing across them all.
import 'dart:io';

import 'support/fixture_content.dart';
import 'support/scenario.dart';
import 'support/suite.dart';

void main() {
  final repo = repoRoot();
  final content = fixtureContent(model: readModelSpec(repo));
  final set = readScenarioFolder(
    Directory('${repo.path}/app/test/scenarios/fixtures'),
    label: (path) => repoPath(repo, path),
  ).checkedAgainst(content);

  defineScenarioSuite(
    name: 'fixtures',
    set: set,
    content: content,
    banned: readBannedTerms(repo),
  );
}
