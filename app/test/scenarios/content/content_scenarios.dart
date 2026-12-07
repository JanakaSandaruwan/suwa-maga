/// The scenarios in `content/scenarios/`, run through the app over the real
/// content bundle (T18), and how the test files share them.
///
/// `flutter test` runs each test file in its own process, half as many at a
/// time as the machine has cores, and one file on one core. With every
/// scenario in one file, the app's tests waited minutes for that one core
/// (T48, #101). So:
///
/// | File | What it runs |
/// | --- | --- |
/// | `../content_scenarios_test.dart` | Everything about the set as a whole: every scenario file is well formed, the part files below run every scenario, and routing across **all** the scenarios. The acceptance thresholds, and a scenario for every red-flag rule, are asked for only there, never of a part. |
/// | `part_1_test.dart` to `part_N_test.dart`, N being [contentScenarioParts] | One test for each scenario of that part, with every per-scenario check. |
///
/// A scenario's part comes from its place in the set ([inPart]), so a
/// scenario added to `content/scenarios/` lands in a part with no change
/// here, and the long interviews are dealt evenly.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import '../support/banned_terms.dart';
import '../support/scenario.dart';
import '../support/suite.dart';

/// What every test of these scenarios is named after.
const contentScenariosName = 'content/scenarios';

/// How many part files share the scenarios. Four parts and
/// `../content_scenarios_test.dart` make five long files, which a ten-core
/// laptop runs all at once. Six parts were slower there: seven long files,
/// so two waited for a core (T48, #101).
///
/// To change it, add or remove `part_K_test.dart` files to match:
/// `../content_scenarios_test.dart` fails until this folder holds exactly
/// parts 1 to this number.
const contentScenarioParts = 4;

/// The name of part [part]'s test file, in this folder.
String partFileName(int part) => 'part_${part}_test.dart';

/// The items of [all] that part [part] (from 1 to [parts]) takes: those
/// whose place in [all], counted from 0, is `part - 1` modulo [parts]. Each
/// item is in exactly one part.
List<T> inPart<T>(List<T> all, int part, {int parts = contentScenarioParts}) {
  RangeError.checkValueInInterval(part, 1, parts, 'part');
  return [
    for (final (i, item) in all.indexed)
      if (i % parts == part - 1) item,
  ];
}

/// `content/scenarios/` and the content bundle, as they are on disk. Every
/// content scenario test file reads them through this, so they all see the
/// same scenarios in the same order.
sealed class ContentScenarios {
  const ContentScenarios();

  static ContentScenarios read(Directory repo) {
    final folder = Directory('${repo.path}/content/scenarios');
    final found = folder.existsSync()
        ? readScenarioFolder(folder, label: (path) => repoPath(repo, path))
        : null;
    final bundle = File('${repo.path}/app/assets/content.json');
    if (notReadyToRun(found, hasBundle: bundle.existsSync()) case final why?) {
      return ContentScenariosNotReady(why, found: found);
    }
    final ContentBundle content;
    try {
      content = ContentBundle.fromJson(
        jsonDecode(bundle.readAsStringSync()) as Map<String, Object?>,
      );
    } catch (error) {
      return ContentBundleUnreadable(error);
    }
    return ContentScenariosReady(
      found!.checkedAgainst(content),
      content,
      banned: readBannedTerms(repo),
    );
  }
}

/// The scenarios can't run yet: there are none, or nobody has built the
/// bundle here. Skipped, saying [why]; never a pass.
final class ContentScenariosNotReady extends ContentScenarios {
  const ContentScenariosNotReady(this.why, {this.found});

  final String why;

  /// What `content/scenarios/` holds, or null when it doesn't exist. Its
  /// files are checked for shape whatever else.
  final ScenarioSet? found;
}

/// `app/assets/content.json` is there and doesn't read: a failure.
final class ContentBundleUnreadable extends ContentScenarios {
  const ContentBundleUnreadable(this.error);

  final Object error;

  String get message => 'app/assets/content.json does not read: $error';
}

final class ContentScenariosReady extends ContentScenarios {
  const ContentScenariosReady(this.set, this.content, {this.banned});

  /// Every scenario, checked against [content]: one with an id the bundle
  /// doesn't have is dropped and is an error of the set.
  final ScenarioSet set;
  final ContentBundle content;
  final BannedTerms? banned;
}

/// The tests of `part_K_test.dart`: one for each scenario of part [part],
/// each with every per-scenario check (see `defineScenarioTests`). What
/// holds for the set as a whole is in `../content_scenarios_test.dart`.
void contentScenariosPart(int part) {
  RangeError.checkValueInInterval(part, 1, contentScenarioParts, 'part');
  final label = '$contentScenariosName, part $part of $contentScenarioParts';
  switch (ContentScenarios.read(repoRoot())) {
    case ContentScenariosNotReady(:final why):
      test('$label: run through the app', () {}, skip: why);
    case final ContentBundleUnreadable unreadable:
      test('$label: the content bundle reads', () => fail(unreadable.message));
    case ContentScenariosReady(:final set, :final content, :final banned):
      final scenarios = inPart(set.scenarios, part);
      if (scenarios.isEmpty) {
        test(
          '$label: run through the app',
          () {},
          skip:
              'No scenario falls in this part: there are only '
              '${set.scenarios.length}, and the other parts run them.',
        );
        return;
      }
      defineScenarioTests(
        name: contentScenariosName,
        scenarios: scenarios,
        content: content,
        banned: banned,
      );
  }
}
