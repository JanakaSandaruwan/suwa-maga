/// Declares the scenario tests for one set of scenarios over one content
/// bundle: the fixtures here, or `content/scenarios/` over the real bundle.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:yaml/yaml.dart';

import 'banned_terms.dart';
import 'checks.dart';
import 'runner.dart';
import 'scenario.dart';

/// Routing must agree with the scenario's band on at least this share of
/// scenarios, overall and in each script (acceptance list).
const routingThreshold = 0.9;

/// The repo's root: the folder above `app/`, where `flutter test` runs.
Directory repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    if (File('${dir.path}/AGENTS.md').existsSync() &&
        Directory('${dir.path}/app').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('No repo root above ${Directory.current.path}');
    }
    dir = parent;
  }
}

/// [path] relative to [repo], for messages.
String repoPath(Directory repo, String path) => path.startsWith('${repo.path}/')
    ? path.substring(repo.path.length + 1)
    : path;

/// `content/banned-terms.yaml`, or null if it isn't there.
BannedTerms? readBannedTerms(Directory repo) {
  final file = File('${repo.path}/content/banned-terms.yaml');
  return file.existsSync() ? BannedTerms.parse(file.readAsStringSync()) : null;
}

/// `content/model/model.yaml` as the bundle carries it, or null.
ModelSpec? readModelSpec(Directory repo) {
  final file = File('${repo.path}/content/model/model.yaml');
  if (!file.existsSync()) return null;
  return ModelSpec.fromJson(
    jsonDecode(jsonEncode(loadYaml(file.readAsStringSync())))
        as Map<String, Object?>,
  );
}

/// Why the scenarios in `content/scenarios/` can't run yet, or null when
/// they can.
/// [set] is what `content/scenarios/` holds, or null when it doesn't exist;
/// [hasBundle] says whether `app/assets/content.json` does. Files that are
/// there are checked for shape whatever this says, so a malformed one fails.
String? notReadyToRun(ScenarioSet? set, {required bool hasBundle}) {
  const meanwhile =
      'The same suite runs on fixtures in fixture_scenarios_test.dart '
      'meanwhile. When the real ones land, the part files in '
      'app/test/scenarios/content/ run each of them, and '
      'content_scenarios_test.dart scores routing across them all.';
  if (set == null) {
    return 'content/scenarios/ does not exist yet; T05, T06 and T07 add it. '
        '$meanwhile';
  }
  if (set.scenarios.isEmpty) {
    return 'content/scenarios/ has no assessment scenarios yet: none of its '
        '${set.files.length} files has a well-formed "assessment:" list '
        '(the format is in app/test/scenarios/support/scenario.dart); T05, '
        'T06 and T07 add them. $meanwhile';
  }
  if (!hasBundle) {
    return 'There is no app/assets/content.json: nobody has built the content '
        'bundle here, so the ${set.scenarios.length} scenarios in '
        '${set.files.length} files were checked for shape only. To run them, '
        'build it: cd tools/bundle && dart run bin/bundle.dart. CI builds it '
        'before the app\'s tests, so there every scenario runs.';
  }
  return null;
}

/// The channels a screen calls as it is built: `flutter/platform` (is there
/// text on the clipboard, is live text there, the app switcher's title) and
/// `flutter/processtext` (the phone's text tools). Every screen with a text
/// field calls both, so every question screen does.
const _platformChannels = [SystemChannels.platform, SystemChannels.processText];

/// Answers every call on [_platformChannels] until the test ends, as a
/// phone with nothing on the clipboard, no live text and no text tools
/// does: each answer is null.
///
/// On a phone the platform answers. In a widget test nothing does, and the
/// test binding keeps a call nobody answers, with the screen that made it,
/// until the process ends. Before these calls were answered, each run of a
/// long scenario left about 15 MB behind, and the process running
/// `content/scenarios/` grew past 10 GB (T48, #101).
///
/// Returns how many calls were waiting before the test, for
/// [expectNoPlatformCallWaiting].
int answerPlatformCalls(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final channel in _platformChannels) {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }
  return messenger.pendingMessageCount;
}

/// Fails if a platform call made since [answerPlatformCalls] returned
/// [before] has had no answer.
void expectNoPlatformCallWaiting(WidgetTester tester, int before) {
  final waiting = tester.binding.defaultBinaryMessenger.pendingMessageCount;
  expect(
    waiting - before,
    0,
    reason:
        'The app made ${waiting - before} platform calls that nothing in the '
        'test answered. The test binding keeps each one, with the screen '
        'that made it, until the process ends, so these tests would slow '
        'down as they go and could run out of memory (T48, #101). Find the '
        'channel (TestDefaultBinaryMessenger.allMessagesHandler sees every '
        'call) and answer it in answerPlatformCalls, in '
        'app/test/scenarios/support/suite.dart.',
  );
}

/// One test that every file and scenario is well formed, one widget test per
/// scenario, and one for routing across them all. With no scenarios, or none
/// that expects the emergency card, the routing test fails: an empty run is
/// never a pass. It fails too on a red-flag rule of [content] that no
/// red-flag scenario fires (R1).
///
/// The three are [defineWellFormedTest], [defineScenarioTests] and
/// [defineRoutingTest], which a set too long for one test file calls from
/// several (`content/content_scenarios.dart`).
void defineScenarioSuite({
  required String name,
  required ScenarioSet set,
  required ContentBundle content,
  BannedTerms? banned,
}) {
  defineWellFormedTest(name: name, set: set);
  defineScenarioTests(
    name: name,
    scenarios: set.scenarios,
    content: content,
    banned: banned,
  );
  defineRoutingTest(name: name, set: set, content: content);
}

/// One test that every file and scenario of [set] is well formed.
void defineWellFormedTest({required String name, required ScenarioSet set}) {
  test('$name: every scenario file is well formed', () {
    expect(set.errors, isEmpty, reason: set.errors.join('\n'));
  });
}

/// One widget test for each of [scenarios], with every rule a run must keep
/// (`checks.dart`).
///
/// Each scenario runs in a fresh app: once for its rules, again to compare
/// (T4), and once more for each red-flag value its check screen could take,
/// which must give the emergency card.
void defineScenarioTests({
  required String name,
  required Iterable<Scenario> scenarios,
  required ContentBundle content,
  BannedTerms? banned,
}) {
  final runner = ScenarioRunner(content);
  for (final s in scenarios) {
    testWidgets('$name: ${s.id}', (tester) async {
      final waiting = answerPlatformCalls(tester);
      final run = await runner.run(tester, s);
      final problems = runProblems(run, banned: banned);
      if (run.error == null) {
        problems.addAll(sameRunProblems(run, await runner.run(tester, s)));
        for (final fix in redFlagFixes(run)) {
          final fixed = await runner.run(tester, s, probe: fix);
          if (fixed.emergency == null) {
            problems.add(
              'changing ${fix.key} to ${fix.value} on the check screen gave '
              '${fixed.band?.json ?? 'no card'}, not the emergency card',
            );
          }
        }
      }
      expect(
        problems,
        isEmpty,
        reason: '${s.id} (${s.file}):\n${problems.join('\n')}\n\n$run',
      );
      expectNoPlatformCallWaiting(tester, waiting);
    });
  }
}

/// A red-flag rule id no content has, so no scenario fires it. The routing
/// test scores its runs a second time, against the content's rules and
/// this one.
const _ruleNoScenarioFires = 'rf_rule_no_scenario_fires';

/// One widget test for routing across the whole of [set], which runs every
/// scenario once more: every red-flag scenario escalates, a red-flag
/// scenario fires every red-flag rule of [content] (R1), and routing meets
/// [routingThreshold] overall and in each script ([RoutingReport]). The
/// thresholds and the rules are for the set as a whole, so [set] is always
/// all of it, never a part: a part's scenarios need not fire every rule.
///
/// The rules are checked twice, in two reports over the same runs:
///
/// - The report that decides the run has no failure, and its summary says
///   every red-flag rule has a scenario. It says so only when it was given
///   rules, so a report given none fails the test.
/// - A second report is given the content's rules and one more that no
///   scenario fires. The rules it leaves with no scenario must be that one
///   alone, so a rule of the content with no scenario fails the test here
///   too; and it must fail, on that rule and on nothing else, so a rule
///   with no scenario is seen to fail a report on these very runs.
///
/// Neither shows that the first report was given every rule of the content.
/// Were it given only some, a rule left out of it and with no scenario
/// would still fail the test, in the second report.
void defineRoutingTest({
  required String name,
  required ScenarioSet set,
  required ContentBundle content,
}) {
  final runner = ScenarioRunner(content);
  testWidgets('$name: every red flag escalates, every red-flag rule has a '
      'scenario, and routing agrees with the expected band on at least '
      '${(routingThreshold * 100).round()}% of scenarios in every '
      'script', (tester) async {
    final waiting = answerPlatformCalls(tester);
    final rules = [for (final rule in content.redFlags.rules) rule.id];
    RoutingReport reportOn(List<String> redFlagRules) => RoutingReport(
      routingThreshold,
      emergencyService: ContentCardBuilder(content).emergencyService,
      redFlagRules: redFlagRules,
    );
    final report = reportOn(rules);
    final oneRuleMore = reportOn([...rules, _ruleNoScenarioFires]);
    final possibleCauses = PossibleCausesReport();
    for (final s in set.scenarios) {
      final run = await runner.run(tester, s);
      for (final scored in [report, oneRuleMore]) {
        scored.add(s, run.routing, firedRule: run.fired?.rule.id);
      }
      possibleCauses.add(run);
    }
    debugPrint('$name: ${report.summary}');
    // How many cards show the possible-causes line (D9), and what each
    // shows. Counted, never scored: the rules the line must keep are checked
    // on every scenario's card (possibleCauseProblems).
    for (final line in possibleCauses.summary) {
      debugPrint('$name: possible causes, $line');
    }
    for (final line in possibleCauses.lines) {
      debugPrint('$name: possible causes shown, $line');
    }
    expect(
      report.failures,
      isEmpty,
      reason: [
        report.summary,
        ...report.failures,
        'Disagreements:',
        ...report.disagreements,
      ].join('\n'),
    );
    expect(
      report.summary,
      contains('every red-flag rule has a scenario'),
      reason:
          'The report that decides this run says in its summary that every '
          'red-flag rule has a scenario only when it was given rules. '
          'Without that line it was given none, so it could not have failed '
          'on a rule with no scenario (R1).',
    );
    expect(
      oneRuleMore.rulesWithNoScenario,
      [_ruleNoScenarioFires],
      reason:
          'Scored against the content\'s red-flag rules and one more that no '
          'scenario fires ($_ruleNoScenarioFires), these runs must leave '
          'that one rule with no scenario, and no rule of the content (R1).',
    );
    expect(
      oneRuleMore.failures,
      [contains(_ruleNoScenarioFires)],
      reason:
          'A report that leaves one red-flag rule with no scenario '
          '($_ruleNoScenarioFires) must fail, on that rule and on nothing '
          'else. If it doesn\'t, a rule with no scenario no longer fails a '
          'run (R1): see RoutingReport in '
          'app/test/scenarios/support/checks.dart.',
    );
    expectNoPlatformCallWaiting(tester, waiting);
  });
}
