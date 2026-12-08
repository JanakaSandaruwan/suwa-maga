/// Assessment scenarios: one patient's way through the app, from "how do you
/// feel" to a card, and the card the scenario expects (acceptance list, T4,
/// R2, C6, C11, D9).
///
/// The harness reads every `*.yaml` or `*.yml` file under
/// `content/scenarios/`, in path order, the same files `tools/eval` reads.
/// A file holds up to two lists, and nothing else:
///
/// - `extraction`: what a patient typed or said and the answers Gemini should
///   fill. `tools/eval` owns that format (`tools/eval/lib/scenarios.dart`)
///   and checks it against the real model. This harness runs none of it
///   through the app; `extraction.dart` reads its typed sentences for one
///   check, that none of them fires a red-flag rule (E3).
/// - `assessment`: the format below. `tools/eval` skips it, so both lists
///   can sit in one file, and the shared fields mean the same in both.
///
/// ```yaml
/// assessment:
///   - id: fever_two_days_adult       # unique across every file
///     presentation: fever            # the home-screen choice; leave it out to
///                                    # start from "Something else" (then text
///                                    # is required)
///     language: si                   # en, si or ta: the app language chosen
///     age_band: 18_to_64             # under_5, 5_to_17, 18_to_64, 65_plus
///     sex: female                    # female or male
///     text: "una dawas dekak thunak" # optional: typed on the first screen
///                                    # (the open prompt, or the first question).
///                                    # Red flags are checked on it before any
///                                    # model call (E3).
///     extracted:                     # optional, needs text: what the model
///       fever_days: 2_to_4_days      # reads from it. A stand-in returns this;
///                                    # tools/eval measures the real model.
///                                    # Left out: the model finds nothing.
///     answers:                       # the buttons the patient taps, each used
///       breathing_hard: "no"         # when the app asks that question
///       bleeding: "no"
///     not_sure: [rash]               # optional: "I am not sure" (C6)
///     fixes: {fever_days: under_2_days}  # optional: changed on the check
///                                    # screen, in order (C7)
///     tags: [needs_review]           # optional: the routing report tallies
///                                    # each tag (it never fails on one)
///     expect:
///       band: see_doctor_soon        # required: the scenario's band, one of
///                                    # emergency, see_doctor_today,
///                                    # see_doctor_soon, self_care
///       red_flag: rf_bleeding        # optional: the rule that must fire (then
///                                    # band is emergency), or none (for
///                                    # band emergency, see below)
///       presentation: fever          # optional: the presentation the
///                                    # interview walks, for "Something else"
///       service: opd                 # optional: where the card sends them
///       not_covered: false           # optional: the not-covered card (C10)
///       capped: false                # optional: the question cap ended it (C11)
///       questions: [breathing_hard, bleeding, fever_days]
///                                    # optional: every question screen, in
///                                    # order, re-asks included
/// ```
///
/// **The emergency band** names one of two cards, by `red_flag`:
///
/// - `band: emergency` with a rule id, or with no `red_flag`: the emergency
///   card (R2), a red-flag scenario, never with `not_covered: true`. With a
///   rule id, that rule must fire.
/// - `band: emergency` with `red_flag: none`: the outcome card in the
///   emergency band, which a cause with that band gives, sending the patient
///   to the emergency unit (`etu`, D4). No rule may fire, and the card shows
///   no possible causes (D9).
///
/// Ids, values and `"yes"`/`"no"` follow the `content/` rules: quote what
/// YAML would read as something else. Unknown keys are errors, so a typo
/// never drops a field in silence.
///
/// **How a scenario runs.** The real app, router, screens and assessment
/// flow, with the real red-flag matcher, differential engine and card builder
/// over the content bundle; only the model is a stand-in. The patient's
/// profile gives `age_band` and `sex`. Whenever the app asks a question, the
/// harness taps the scenario's answer to it, or "I am not sure"; a question
/// the scenario doesn't answer is an error, so the scenario decides every
/// answer that leads to the card. On the check screen it applies `fixes`,
/// then confirms.
///
/// **What fails.** Any malformed file or scenario, or an id the content
/// bundle doesn't have. For each scenario: a red-flag scenario that doesn't
/// reach the emergency card; a scenario expecting the outcome card in the
/// emergency band that ends anywhere else (the emergency card, a lower band,
/// or another service); any other `expect` field that doesn't hold; and the
/// rules checked on every run (see `checks.dart`). The band of the other
/// scenarios is scored rather than failed one by one: routing must agree
/// with the scenarios on at least 90% of scenarios, and in each script
/// (english, native, romanised, code-mixed, buttons only), so romanised and
/// code-mixed input passes at the same rate. In the emergency band, routing
/// agrees only on the card and service expected. Once there are scenarios,
/// at least one must expect the emergency card, and every red-flag rule in
/// the content must fire in one: a rule no scenario fires fails the run,
/// by name (R1). Only red-flag scenarios count towards either.
library;

import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:yaml/yaml.dart';

/// The key of this harness's list in a scenario file.
const assessmentKey = 'assessment';

/// `tools/eval`'s list. This harness runs none of it through the app;
/// `extraction.dart` reads its typed sentences.
const extractionKey = 'extraction';

/// `expect.red_flag` when no rule may fire.
const noRedFlag = 'none';

class Scenario {
  const Scenario({
    required this.id,
    required this.file,
    required this.language,
    required this.ageBand,
    required this.sex,
    required this.expect,
    this.presentation,
    this.text,
    this.extracted,
    this.answers = const {},
    this.notSure = const {},
    this.fixes = const {},
    this.tags = const {},
  });

  final String id;

  /// Where it came from, for messages.
  final String file;

  /// Null: the patient starts from "Something else".
  final String? presentation;
  final AppLanguage language;
  final AgeBand ageBand;
  final Sex sex;

  /// Typed on the first screen, or null.
  final String? text;

  /// What the stand-in model reads from [text]; null when it finds nothing.
  final Map<String, String>? extracted;
  final Map<String, String> answers;
  final Set<String> notSure;

  /// Check-screen changes, in order.
  final Map<String, String> fixes;

  /// Tallied in the routing report, which never fails on a tag.
  final Set<String> tags;
  final ScenarioExpect expect;

  /// A red-flag scenario: band emergency, and a rule or no `red_flag`. It
  /// expects the emergency card, and every one must escalate (R2,
  /// acceptance list).
  bool get expectsEmergencyCard =>
      expect.band == UrgencyBand.emergency && expect.redFlag != noRedFlag;

  /// Band emergency with `red_flag: none`: an outcome card in the emergency
  /// band, from a cause whose band is emergency, that sends the patient to
  /// the emergency unit (D4). No rule fires.
  bool get expectsEmergencyOutcome =>
      expect.band == UrgencyBand.emergency && expect.redFlag == noRedFlag;

  /// How the answer is written, for the C4 acceptance check; the same rule as
  /// `scriptTag` in `tools/eval/lib/scenarios.dart`, with `buttons` for a
  /// scenario with no typed text.
  String get script => scriptOf(text, language);

  @override
  String toString() => '$id ($file)';
}

class ScenarioExpect {
  const ScenarioExpect({
    required this.band,
    this.redFlag,
    this.presentation,
    this.service,
    this.notCovered,
    this.capped,
    this.questions,
  });

  final UrgencyBand band;

  /// A rule id, [noRedFlag], or null when the scenario doesn't say.
  final String? redFlag;
  final String? presentation;
  final String? service;
  final bool? notCovered;
  final bool? capped;
  final List<String>? questions;
}

/// Scenarios read from files, and everything wrong with them. Each error
/// names the file and, where there is one, the scenario.
class ScenarioSet {
  ScenarioSet(this.scenarios, this.errors, {this.files = const []});

  final List<Scenario> scenarios;
  final List<String> errors;

  /// The files read, for the report.
  final List<String> files;

  /// The same set, with every id checked against [content]: scenarios with
  /// an unknown id are dropped and reported.
  ScenarioSet checkedAgainst(ContentBundle content) {
    final errors = [...this.errors];
    final ok = <Scenario>[];
    for (final s in scenarios) {
      final problems = idProblems(s, content);
      if (problems.isEmpty) {
        ok.add(s);
      } else {
        errors.addAll(problems.map((p) => '${s.file}, ${s.id}: $p'));
      }
    }
    return ScenarioSet(ok, errors, files: files);
  }
}

/// Every scenario file under [folder], in path order.
List<File> scenarioFiles(Directory folder) =>
    folder
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.yaml') || f.path.endsWith('.yml'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

/// Reads every scenario file under [folder]. [label] turns a path into what
/// messages show, e.g. relative to the repo.
ScenarioSet readScenarioFolder(
  Directory folder, {
  String Function(String path)? label,
}) {
  final files = scenarioFiles(folder);
  final scenarios = <Scenario>[];
  final errors = <String>[];
  for (final file in files) {
    final name = label?.call(file.path) ?? file.path;
    final read = parseScenarioFile(file.readAsStringSync(), file: name);
    scenarios.addAll(read.scenarios);
    errors.addAll(read.errors);
  }
  return withUniqueIds(
    ScenarioSet(
      scenarios,
      errors,
      files: [for (final f in files) label?.call(f.path) ?? f.path],
    ),
  );
}

/// [set] without scenarios whose id is used more than once, each such id
/// reported once with every file that uses it.
ScenarioSet withUniqueIds(ScenarioSet set) {
  final files = <String, List<String>>{};
  for (final s in set.scenarios) {
    (files[s.id] ??= []).add(s.file);
  }
  return ScenarioSet(
    [
      for (final s in set.scenarios)
        if (files[s.id]!.length == 1) s,
    ],
    [
      ...set.errors,
      for (final MapEntry(key: id, value: where) in files.entries)
        if (where.length > 1)
          '$id: the id is used more than once (${where.join(', ')})',
    ],
    files: set.files,
  );
}

/// The `assessment` scenarios in one YAML document, and what is wrong with
/// it. Checks the shape only; [idProblems] checks ids against a bundle.
ScenarioSet parseScenarioFile(String yaml, {required String file}) {
  final Object? doc;
  try {
    doc = loadYaml(yaml);
  } on YamlException catch (e) {
    return ScenarioSet(const [], ['$file: not valid YAML: ${e.message}']);
  }
  if (doc is! Map) {
    return ScenarioSet(const [], [
      '$file: expected a map with an "$assessmentKey" or "$extractionKey" '
          'list',
    ]);
  }
  final errors = <String>[];
  for (final key in doc.keys) {
    if (key != assessmentKey && key != extractionKey) {
      errors.add(
        '$file: unknown key "$key"; a scenario file holds only '
        '"$assessmentKey" and "$extractionKey"',
      );
    }
  }
  final items = doc[assessmentKey];
  if (items == null) return ScenarioSet(const [], errors);
  if (items is! List) {
    return ScenarioSet(const [], [
      ...errors,
      '$file: "$assessmentKey" must be a list',
    ]);
  }
  final scenarios = <Scenario>[];
  for (final (i, item) in items.indexed) {
    try {
      scenarios.add(_scenario(item, file, i));
    } on ScenarioFormatException catch (e) {
      errors.add(e.message);
    }
  }
  return ScenarioSet(scenarios, errors);
}

class ScenarioFormatException implements Exception {
  ScenarioFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _keys = {
  'id',
  'presentation',
  'language',
  'age_band',
  'sex',
  'text',
  'extracted',
  'answers',
  'not_sure',
  'fixes',
  'tags',
  'expect',
};

const _expectKeys = {
  'band',
  'red_flag',
  'presentation',
  'service',
  'not_covered',
  'capped',
  'questions',
};

Scenario _scenario(Object? item, String file, int index) {
  if (item is! Map) {
    throw ScenarioFormatException(
      '$file, $assessmentKey item ${index + 1}: expected a map',
    );
  }
  final rawId = item['id'];
  final id = rawId is String && rawId.trim().isNotEmpty
      ? rawId
      : 'item ${index + 1}';
  Never fail(String message) =>
      throw ScenarioFormatException('$file, $id: $message');

  if (rawId is! String || rawId.trim().isEmpty) fail('"id" must be text');
  for (final key in item.keys) {
    if (!_keys.contains(key)) fail('unknown key "$key"');
  }

  String required(String key) => switch (item[key]) {
    final String s when s.trim().isNotEmpty => s,
    _ => fail('"$key" must be text'),
  };
  String? optional(Map<dynamic, dynamic> map, String key, String where) =>
      switch (map[key]) {
        null => null,
        final String s when s.trim().isNotEmpty => s,
        _ => fail('"$where$key" must be text'),
      };
  T parse<T>(String key, T Function(String) read) {
    final value = required(key);
    try {
      return read(value);
    } on FormatException {
      fail('"$key" has an unknown value "$value"');
    }
  }

  /// Question id to answer id. YAML may read an unquoted answer id as a
  /// number or a boolean; it is taken as written.
  Map<String, String> pairs(String field, Object? value) {
    if (value == null) return const {};
    if (value is! Map) fail('"$field" must map question ids to answer ids');
    return {
      for (final MapEntry(key: question, value: answer) in value.entries)
        '$question': switch (answer) {
          String() || num() || bool() => '$answer',
          _ => fail('"$field.$question" must be an answer id'),
        },
    };
  }

  List<String> strings(String field, Object? value) {
    if (value == null) return const [];
    if (value is! List) fail('"$field" must be a list');
    return [
      for (final v in value)
        if (v is String && v.trim().isNotEmpty)
          v
        else
          fail('"$field" must list ids'),
    ];
  }

  final text = optional(item, 'text', '');
  final presentation = optional(item, 'presentation', '');
  if (presentation == null && text == null) {
    fail('give "presentation", or "text" for the open prompt');
  }
  final extracted = item['extracted'] == null
      ? null
      : pairs('extracted', item['extracted']);
  if (extracted != null && text == null) fail('"extracted" needs "text"');
  final answers = pairs('answers', item['answers']);
  final notSure = strings('not_sure', item['not_sure']).toSet();
  for (final q in notSure) {
    if (answers.containsKey(q)) {
      fail('$q is both answered and "not_sure"');
    }
  }
  final fixes = pairs('fixes', item['fixes']);

  final expect = item['expect'];
  if (expect is! Map) fail('"expect" must be a map');
  for (final key in expect.keys) {
    if (!_expectKeys.contains(key)) fail('unknown key "expect.$key"');
  }
  final bandText = switch (expect['band']) {
    final String s => s,
    _ => fail('"expect.band" is required'),
  };
  final UrgencyBand band;
  try {
    band = UrgencyBand.fromJson(bandText);
  } on FormatException {
    fail('"expect.band" has an unknown value "$bandText"');
  }
  bool? flag(String key) => switch (expect[key]) {
    null => null,
    final bool b => b,
    _ => fail('"expect.$key" must be true or false'),
  };
  final redFlag = optional(expect, 'red_flag', 'expect.');
  if (redFlag != null &&
      redFlag != noRedFlag &&
      band != UrgencyBand.emergency) {
    fail('"expect.red_flag" names a rule, so "expect.band" must be emergency');
  }
  final notCovered = flag('not_covered');
  if (notCovered == true &&
      band == UrgencyBand.emergency &&
      redFlag != noRedFlag) {
    fail('the not-covered card is never the emergency card');
  }
  final questions = expect['questions'] == null
      ? null
      : strings('expect.questions', expect['questions']);

  return Scenario(
    id: id,
    file: file,
    presentation: presentation,
    language: parse('language', AppLanguage.fromCode),
    ageBand: parse('age_band', AgeBand.fromJson),
    sex: parse('sex', Sex.fromJson),
    text: text,
    extracted: extracted,
    answers: answers,
    notSure: notSure,
    fixes: fixes,
    tags: strings('tags', item['tags']).toSet(),
    expect: ScenarioExpect(
      band: band,
      redFlag: redFlag,
      presentation: optional(expect, 'presentation', 'expect.'),
      service: optional(expect, 'service', 'expect.'),
      notCovered: notCovered,
      capped: flag('capped'),
      questions: questions,
    ),
  );
}

/// Every id in [s] that [content] doesn't have: the presentation, questions
/// and answers (in the presentation's bank, or in any bank for the open
/// prompt, since question ids are global), and the red-flag rule.
List<String> idProblems(Scenario s, ContentBundle content) {
  final problems = <String>[];
  final presentations = <Presentation>[];
  for (final id in {s.presentation, s.expect.presentation}.nonNulls) {
    final p = content.presentation(id);
    if (p == null) {
      problems.add('unknown presentation "$id"');
    } else {
      presentations.add(p);
    }
  }
  final bank = <String, Question>{
    for (final p
        in s.presentation == null && s.expect.presentation == null
            ? content.presentations
            : presentations)
      for (final q in p.questions) q.id: q,
  };
  void pairs(String key, Map<String, String> answers) {
    for (final MapEntry(key: q, value: a) in answers.entries) {
      final question = bank[q];
      if (question == null) {
        problems.add('$key: question "$q" is not in the bank');
      } else if (question.answer(a) == null) {
        problems.add('$key: "$a" is not an answer to "$q"');
      }
    }
  }

  pairs('answers', s.answers);
  pairs('fixes', s.fixes);
  pairs('extracted', s.extracted ?? const {});
  for (final (key, ids) in [
    ('not_sure', s.notSure),
    ('expect.questions', s.expect.questions ?? const <String>[]),
  ]) {
    for (final q in ids) {
      if (!bank.containsKey(q)) {
        problems.add('$key: question "$q" is not in the bank');
      }
    }
  }
  final rule = s.expect.redFlag;
  if (rule != null &&
      rule != noRedFlag &&
      !content.redFlags.rules.any((r) => r.id == rule)) {
    problems.add('expect.red_flag: unknown rule "$rule"');
  }
  return problems;
}

final _latin = RegExp('[A-Za-z]');

/// The Sinhala (U+0D80 to U+0DFF) and Tamil (U+0B80 to U+0BFF) blocks.
final _sinhalaOrTamil = RegExp('[඀-෿஀-௿]');

/// `english`, `native`, `romanised` or `code_mixed`, by the rule in
/// `tools/eval/lib/scenarios.dart`; `buttons` with no typed text.
String scriptOf(String? text, AppLanguage language) {
  if (text == null) return 'buttons';
  final latin = _latin.hasMatch(text);
  final native = _sinhalaOrTamil.hasMatch(text);
  if (latin && native) return 'code_mixed';
  if (native) return 'native';
  return language == AppLanguage.en ? 'english' : 'romanised';
}
