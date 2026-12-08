/// The typed sentences of the `extraction:` lists in the scenario files, and
/// the check that none of them fires a red-flag rule (E3, V3; T63, #137).
///
/// `tools/eval` sends each sentence of an `extraction:` list to Gemini and
/// scores the answers that come back. In the app a typed sentence goes
/// through the red-flag matcher first, and one that fires a rule gives the
/// emergency card and never reaches the model (E3). So a sentence in such a
/// list that fires a rule, for its own scenario's age band, is one the eval
/// measures and the app never sends: it is not a valid extraction scenario
/// (docs/review-checklist.md, section 1). Red-flag patterns keep changing,
/// and a new one can make a sentence that was clear fire.
///
/// `tools/eval` owns the format (`tools/eval/lib/scenarios.dart`) and checks
/// the whole of it when it loads the files; the app can't depend on that
/// package. This reads only what the check needs, from the files the rest
/// of the harness reads ([scenarioFiles]): each scenario's `id`, `age_band`
/// and typed `text`. The `assessment:` list of a file is not read here: a
/// red-flag scenario there types a sentence that is meant to fire.
///
/// A scenario with `audio` and no `text` is spoken. Nothing is typed, so
/// there is nothing to run through the matcher before the call (the app
/// runs it on the transcript Gemini returns); it is counted and left alone.
/// Anything else that can't be read is an error, so no sentence drops out
/// of the check in silence.
///
/// A file under `content/scenarios/extraction/` that is not read, or has no
/// `extraction:` list with a scenario, is an error naming it (T68, #147):
/// that folder holds extraction scenario files and nothing else
/// ([extractionOnlyErrors]). No number of files or sentences is written
/// down anywhere, so a set made smaller another way still passes: a file
/// deleted or moved out of the folder, scenarios taken out of a list that
/// keeps one, a typed scenario made spoken. Those show in the diff and in
/// the counts of [ExtractionRedFlagCheck.summary], and no test fails on
/// them.
library;

import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:yaml/yaml.dart';

import 'scenario.dart';

/// One typed sentence of an `extraction:` list.
class ExtractionSentence {
  const ExtractionSentence({
    required this.id,
    required this.file,
    required this.ageBand,
    required this.text,
  });

  /// The scenario's id.
  final String id;

  /// Where it came from, for messages.
  final String file;

  /// The scenario's own age band: the one the app would give the matcher.
  final AgeBand ageBand;

  /// What the patient typed.
  final String text;
}

/// What the `extraction:` lists of some scenario files hold, and everything
/// about them that couldn't be read. Each error names the file and, where
/// there is one, the scenario.
class ExtractionSentences {
  const ExtractionSentences({
    this.typed = const [],
    this.spoken = 0,
    this.errors = const [],
    this.files = const [],
  });

  /// Every typed sentence, in file order.
  final List<ExtractionSentence> typed;

  /// How many scenarios are spoken: `audio` and no `text`.
  final int spoken;

  final List<String> errors;

  /// The files that have an `extraction:` list, in the order read.
  final List<String> files;
}

/// The `extraction:` lists of every scenario file under [folder], in path
/// order. A file without one is left out. [label] turns a path into what
/// messages show, e.g. relative to the repo.
///
/// [extractionOnly] is a folder under [folder] that holds extraction
/// scenario files and nothing else. There a file that is left out is an
/// error ([extractionOnlyErrors]), after the errors of the lists.
ExtractionSentences readExtractionFolder(
  Directory folder, {
  String Function(String path)? label,
  Directory? extractionOnly,
}) {
  final typed = <ExtractionSentence>[];
  final errors = <String>[];
  final files = <String>[];
  var spoken = 0;
  for (final file in scenarioFiles(folder)) {
    final read = parseExtractionFile(
      file.readAsStringSync(),
      file: label?.call(file.path) ?? file.path,
    );
    typed.addAll(read.typed);
    errors.addAll(read.errors);
    files.addAll(read.files);
    spoken += read.spoken;
  }
  if (extractionOnly != null) {
    errors.addAll(extractionOnlyErrors(extractionOnly, label: label));
  }
  return ExtractionSentences(
    typed: typed,
    spoken: spoken,
    errors: errors,
    files: files,
  );
}

/// What is wrong with [folder] as one that holds extraction scenario files
/// and nothing else, each error naming the file:
///
/// - a file the harness does not read: its name does not end in `.yaml` or
///   `.yml`, the rule of [scenarioFiles], which lists the files `tools/eval`
///   reads (`scenario.dart`), so a scenario file renamed that way drops out
///   of both;
/// - a file with no `extraction:` list holding at least one scenario,
///   typed or spoken: the list is gone, empty, or under a misspelt key.
///
/// Either way fewer sentences are run through the matcher and none of them
/// fires, which without this is a pass. A folder that is not there, or has
/// no file in it, is an error too: the rule would hold of nothing.
///
/// A file whose list reads with errors is named by those errors
/// ([parseExtractionFile]) and not a second time here.
///
/// The rule is for every file under [folder], at any depth, whatever the
/// file is. The audio clip of a spoken scenario is refused there like any
/// other file that is not a scenario file, so a clip goes outside the
/// folder and the scenario names it by a relative path
/// (`audio: ../clips/fever_si.m4a`), which `tools/eval` reads relative to
/// the scenario file. Passing over the clips that scenarios name would
/// change the rule, and is for the task that adds the first clip.
///
/// What the rule does not see is a file that is no longer under [folder],
/// deleted or moved out: nothing is left to name. Nor does it see scenarios
/// taken out of a list that keeps one, or a typed scenario made spoken.
/// Each of those leaves fewer typed sentences and still passes; the diff
/// and the counts in the summary show it.
List<String> extractionOnlyErrors(
  Directory folder, {
  String Function(String path)? label,
}) {
  String name(String path) => label?.call(path) ?? path;
  final where = '${name(folder.path)}/';
  final paths = [
    if (folder.existsSync())
      for (final file in folder.listSync(recursive: true).whereType<File>())
        file.path,
  ]..sort();
  if (paths.isEmpty) {
    return [
      '$where: no file in it, so no extraction scenario was read from it',
    ];
  }
  final read = {for (final file in scenarioFiles(folder)) file.path};
  final errors = <String>[];
  for (final path in paths) {
    if (!read.contains(path)) {
      errors.add(
        '${name(path)}: not read, because its name does not end in .yaml or '
        '.yml; every file under $where must be a scenario file',
      );
      continue;
    }
    final got = parseExtractionFile(
      File(path).readAsStringSync(),
      file: name(path),
    );
    if (got.errors.isEmpty && got.typed.isEmpty && got.spoken == 0) {
      errors.add(
        '${name(path)}: no "$extractionKey" list with at least one scenario; '
        'every file under $where must have one',
      );
    }
  }
  return errors;
}

/// The `extraction:` list in one YAML document, and what in it can't be
/// read. A document without the list has no sentences and no errors.
ExtractionSentences parseExtractionFile(String yaml, {required String file}) {
  final Object? doc;
  try {
    doc = loadYaml(yaml);
  } on YamlException catch (e) {
    return ExtractionSentences(errors: ['$file: not valid YAML: ${e.message}']);
  }
  if (doc is! Map) {
    return ExtractionSentences(
      errors: [
        '$file: expected a map with an "$assessmentKey" or "$extractionKey" '
            'list',
      ],
    );
  }
  final items = doc[extractionKey];
  if (items == null) return const ExtractionSentences();
  if (items is! List) {
    return ExtractionSentences(
      errors: ['$file: "$extractionKey" must be a list'],
      files: [file],
    );
  }
  final typed = <ExtractionSentence>[];
  final errors = <String>[];
  var spoken = 0;
  for (final (i, item) in items.indexed) {
    if (item is! Map) {
      errors.add('$file, $extractionKey item ${i + 1}: expected a map');
      continue;
    }
    final id = item['id'];
    if (id is! String || id.trim().isEmpty) {
      errors.add('$file, $extractionKey item ${i + 1}: "id" must be text');
      continue;
    }
    final text = item['text'];
    if (text == null) {
      if (item['audio'] == null) {
        errors.add('$file, $id: give "text" or "audio"');
      } else {
        spoken++;
      }
      continue;
    }
    if (text is! String || text.trim().isEmpty) {
      errors.add('$file, $id: "text" must be text');
      continue;
    }
    final band = item['age_band'];
    if (band is! String || band.trim().isEmpty) {
      errors.add('$file, $id: "age_band" must be text');
      continue;
    }
    try {
      typed.add(
        ExtractionSentence(
          id: id,
          file: file,
          ageBand: AgeBand.fromJson(band),
          text: text,
        ),
      );
    } on FormatException {
      errors.add('$file, $id: "age_band" has an unknown value "$band"');
    }
  }
  return ExtractionSentences(
    typed: typed,
    spoken: spoken,
    errors: errors,
    files: [file],
  );
}

/// Every typed sentence of [read], run through the app's red-flag matcher
/// over [rules] with its own scenario's age band, as the app runs a typed
/// answer before any model call (E3).
///
/// [failures] is empty only when every list was read, at least one sentence
/// was typed, [rules] could fire on text at all, and no sentence fired: a
/// check with nothing in it is never a pass.
class ExtractionRedFlagCheck {
  /// The check against [rules] alone, for the tests of the check itself:
  /// [summary] names no content version.
  ExtractionRedFlagCheck(this.read, Iterable<RedFlagRule> rules)
    : _rules = [...rules],
      contentVersion = null;

  /// The check against the red-flag rules of [bundle], as the test of
  /// `content/scenarios/` runs it over `app/assets/content.json`.
  ExtractionRedFlagCheck.ofBundle(this.read, ContentBundle bundle)
    : _rules = [...bundle.redFlags.rules],
      contentVersion = bundle.contentVersion;

  final ExtractionSentences read;
  final List<RedFlagRule> _rules;

  /// The content version of the bundle the rules came from, or null when
  /// the check was given rules alone. [summary] names it, so the log of a
  /// run says which rules ran: the bundle is the file on disk, and one
  /// built before `content/redflags.yaml` last changed has the old patterns
  /// and another version than `tools/bundle` prints now.
  final String? contentVersion;

  /// One line for each sentence that fires a rule: the file, the scenario,
  /// the rule (the first to fire, the one the app would act on), the age
  /// band, the patterns of that rule that match, and the sentence.
  late final List<String> fired = () {
    final matcher = ContentRedFlagMatcher(_rules);
    return [
      for (final s in read.typed)
        if (matcher.matchText(s.text, ageBand: s.ageBand) case final rule?)
          '${s.file}, ${s.id}: fires ${rule.id} for age band '
              '${s.ageBand.json} (${_patternsThatFire(rule, s).join(', ')}): '
              '"${s.text}"',
    ];
  }();

  bool get _hasTextPattern =>
      _rules.any((rule) => rule.patterns.values.any((p) => p.isNotEmpty));

  /// What is wrong; empty when the check passes.
  List<String> get failures => [
    ...read.errors,
    if (read.typed.isEmpty)
      'no typed extraction sentence was read: nothing was checked',
    if (!_hasTextPattern)
      'no red-flag rule has a text pattern: no sentence could fire',
    ...fired,
  ];

  /// How many sentences were read, from which files, against how many rules
  /// (of which content version, when there is one), and how many fire.
  String get summary => [
    '${_count(read.typed.length, 'typed extraction sentence')} read from '
        '${_count(read.files.length, 'file')} and run through the red-flag '
        'matcher, each for its own age band, against '
        '${_count(_rules.length, 'rule')}'
        '${contentVersion == null ? '' : ' of content version $contentVersion'}'
        ': ${fired.length} ${fired.length == 1 ? 'fires' : 'fire'} a rule',
    if (read.spoken > 0)
      '${_count(read.spoken, 'spoken scenario')} not run (nothing is typed)',
    for (final file in read.files)
      '$file ${read.typed.where((s) => s.file == file).length}',
  ].join('; ');
}

/// "1 file", "6 files".
String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

/// The patterns of [rule] that match [s], each with its language key, found
/// by trying each one alone.
List<String> _patternsThatFire(RedFlagRule rule, ExtractionSentence s) => [
  for (final MapEntry(key: language, value: patterns) in rule.patterns.entries)
    for (final pattern in patterns)
      if (ContentRedFlagMatcher([
            RedFlagRule(
              id: rule.id,
              reason: rule.reason,
              patterns: {
                language: [pattern],
              },
            ),
          ]).matchText(s.text, ageBand: s.ageBand) !=
          null)
        '$language pattern "$pattern"',
];
