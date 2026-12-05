/// Declares the scenario tests for one set of scenarios over one content
/// bundle: the fixtures here, or `content/scenarios/` over the real bundle.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:yaml/yaml.dart';

import 'banned_terms.dart';
import 'checks.dart';
import 'runner.dart';
import 'scenario.dart';

/// Routing must agree with the clinician's band on at least this share of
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
String repoPath(Directory repo, String path) =>
    path.startsWith('${repo.path}/') ? path.substring(repo.path.length + 1) : path;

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

/// One test that every file and scenario is well formed, one widget test per
/// scenario, and one for routing across them all.
///
/// Each scenario runs in a fresh app: once for its rules, again to compare
/// (T4), and once more for each red-flag value its check screen could take,
/// which must give the emergency card. The routing test runs each again.
void defineScenarioSuite({
  required String name,
  required ScenarioSet set,
  required ContentBundle content,
  BannedTerms? banned,
}) {
  test('$name: every scenario file is well formed', () {
    expect(set.errors, isEmpty, reason: set.errors.join('\n'));
  });

  final runner = ScenarioRunner(content);
  for (final s in set.scenarios) {
    testWidgets('$name: ${s.id}', (tester) async {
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
    });
  }

  testWidgets('$name: every red flag escalates, and routing agrees with the '
      'clinician on at least ${(routingThreshold * 100).round()}% of '
      'scenarios in every script', (tester) async {
    final report = RoutingReport(routingThreshold);
    for (final s in set.scenarios) {
      final run = await runner.run(tester, s);
      report.add(s, run.band);
    }
    debugPrint('$name: ${report.summary}');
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
  });
}
