/// Extraction scenarios: what a patient typed or said, and the answers the
/// scenario's author expects Gemini to fill. No clinician wrote or has read
/// those expectations. The ones in `content/scenarios/extraction/` are an AI
/// agent's (T56, #117): the answers a careful reader fills from the sentence
/// alone, as the top of `english.yaml` there sets out.
///
/// The tool reads every `*.yaml` file under the scenarios folder
/// (`content/scenarios/` by default) and takes the `extraction` list from
/// each; files without one (red-flag or routing scenarios) are skipped.
///
/// ```yaml
/// extraction:
///   - id: fever_three_days_headache_romanised
///     presentation: fever        # optional; without it, every
///                                # presentation's bank (the home screen)
///     language: si               # en, si or ta: the app language chosen
///     age_band: 18_to_64         # under_5, 5_to_17, 18_to_64, 65_plus
///     sex: female                # female or male
///     current_question: q_days   # optional: the question on screen
///     text: "una dawas thunak, oluwa kakkumai"
///     # or, for speech: audio: clips/fever_si.m4a  (relative to this file)
///     #                 mime_type: audio/mp4
///     tags: [code_mixed]         # optional, added to the automatic tags
///     expect:
///       answers: {q_days: 3_plus, q_headache: "yes"}
///       uncertain: [q_rash]      # optional
///       nothing_matched: false   # optional
/// ```
///
/// Quote `"yes"` and `"no"` in YAML 1.1 tools; this reader (YAML 1.2) keeps
/// them as strings either way.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:yaml/yaml.dart';

class Scenario {
  const Scenario({
    required this.id,
    required this.file,
    required this.request,
    required this.expectedAnswers,
    required this.tags,
    this.expectedUncertain,
    this.expectNothingMatched,
  });

  final String id;

  /// The file it came from, for the report.
  final String file;

  /// Exactly what the app would pass to its extractor.
  final ExtractionRequest request;
  final Map<String, String> expectedAnswers;

  /// Null when the scenario doesn't say.
  final Set<String>? expectedUncertain;
  final bool? expectNothingMatched;

  /// Groups for the report: the script used (`english`, `native`,
  /// `romanised`, `code_mixed`, or `spoken`), `multi` when one answer fills
  /// several questions, the language, and any tags the file adds.
  final Set<String> tags;
}

class ScenarioException implements Exception {
  ScenarioException(this.message);

  final String message;

  @override
  String toString() => 'ScenarioException: $message';
}

/// Every extraction scenario under [folder], checked against [content]:
/// an unknown presentation, question or answer id is an error.
List<Scenario> loadScenarios(Directory folder, ContentBundle content) {
  if (!folder.existsSync()) {
    throw ScenarioException('No scenarios folder at ${folder.path}');
  }
  final files =
      folder
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.yaml') || f.path.endsWith('.yml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  return [
    for (final file in files)
      ...parseScenarios(
        file.readAsStringSync(),
        content,
        file: file.path,
        readAudio: (path) =>
            File(file.parent.uri.resolve(path).toFilePath()).readAsBytesSync(),
      ),
  ];
}

/// The `extraction` scenarios in one YAML document.
List<Scenario> parseScenarios(
  String yaml,
  ContentBundle content, {
  required String file,
  required List<int> Function(String path) readAudio,
}) {
  final doc = loadYaml(yaml);
  if (doc is! Map || doc['extraction'] == null) return const [];
  final items = doc['extraction'];
  if (items is! List) {
    throw ScenarioException('$file: "extraction" must be a list');
  }
  return [
    for (final item in items) _scenario(item, content, file, readAudio),
  ];
}

Scenario _scenario(
  Object? item,
  ContentBundle content,
  String file,
  List<int> Function(String path) readAudio,
) {
  if (item is! Map) throw ScenarioException('$file: a scenario is not a map');
  final id = _string(item, 'id', file, '?');
  String field(String key) => _string(item, key, file, id);
  String? optional(String key) =>
      item[key] == null ? null : _string(item, key, file, id);
  Never fail(String message) => throw ScenarioException('$file, $id: $message');

  final bank = _bank(content, optional('presentation'), fail);
  final current = optional('current_question');
  if (current != null && !bank.containsKey(current)) {
    fail('current_question $current is not in the bank');
  }

  final language = _parse(() => AppLanguage.fromCode(field('language')), fail);
  final text = optional('text');
  final audio = optional('audio');
  final PatientAnswer answer;
  if ((text == null) == (audio == null)) {
    fail('give exactly one of text and audio');
  } else if (text != null) {
    answer = TypedAnswer(text);
  } else {
    answer = SpokenAnswer(
      Uint8List.fromList(readAudio(audio!)),
      mimeType: field('mime_type'),
    );
  }

  final expect = item['expect'];
  if (expect is! Map) fail('"expect" must be a map');
  final expectedAnswers = <String, String>{};
  final answers = expect['answers'] ?? const {};
  if (answers is! Map) fail('"expect.answers" must be a map');
  for (final MapEntry(:key, :value) in answers.entries) {
    final questionId = '$key';
    final answerId = '$value';
    if (!(bank[questionId]?.contains(answerId) ?? false)) {
      fail('expected answer $questionId: $answerId is not in the bank');
    }
    expectedAnswers[questionId] = answerId;
  }
  final uncertain = expect['uncertain'] == null
      ? null
      : {for (final q in expect['uncertain'] as List) '$q'};
  for (final q in uncertain ?? const <String>{}) {
    if (!bank.containsKey(q)) fail('uncertain question $q is not in the bank');
  }
  final nothingMatched = expect['nothing_matched'];
  if (nothingMatched != null && nothingMatched is! bool) {
    fail('"expect.nothing_matched" must be true or false');
  }

  return Scenario(
    id: id,
    file: file,
    request: ExtractionRequest(
      answer: answer,
      language: language,
      ageBand: _parse(() => AgeBand.fromJson(field('age_band')), fail),
      sex: _parse(() => Sex.fromJson(field('sex')), fail),
      questions: bank,
      currentQuestionId: current,
    ),
    expectedAnswers: expectedAnswers,
    expectedUncertain: uncertain,
    expectNothingMatched: nothingMatched as bool?,
    tags: {
      scriptTag(text, language),
      if (expectedAnswers.length > 1) 'multi',
      'lang_${language.code}',
      for (final tag in item['tags'] as List? ?? const []) '$tag',
    },
  );
}

/// The question bank the app would send: one presentation's, or on the home
/// screen every presentation's (question ids are global).
Map<String, List<String>> _bank(
  ContentBundle content,
  String? presentationId,
  Never Function(String) fail,
) {
  final presentations = presentationId == null
      ? content.presentations
      : [content.presentation(presentationId) ?? fail('unknown presentation')];
  return {
    for (final p in presentations)
      for (final q in p.questions) q.id: [for (final a in q.answers) a.id],
  };
}

final _latin = RegExp('[A-Za-z]');

/// The Sinhala (U+0D80 to U+0DFF) and Tamil (U+0B80 to U+0BFF) blocks.
final _sinhalaOrTamil = RegExp('[඀-෿஀-௿]');

/// How a typed answer is written, for the C4 acceptance check: romanised and
/// code-mixed input must pass at the same rate as the rest.
String scriptTag(String? text, AppLanguage language) {
  if (text == null) return 'spoken';
  final latin = _latin.hasMatch(text);
  final native = _sinhalaOrTamil.hasMatch(text);
  if (latin && native) return 'code_mixed';
  if (native) return 'native';
  return language == AppLanguage.en ? 'english' : 'romanised';
}

String _string(Map<dynamic, dynamic> item, String key, String file, String id) =>
    switch (item[key]) {
      final String s when s.isNotEmpty => s,
      _ => throw ScenarioException('$file, $id: "$key" must be a string'),
    };

T _parse<T>(T Function() read, Never Function(String) fail) {
  try {
    return read();
  } on FormatException catch (e) {
    fail('unknown value ${e.source}');
  }
}
