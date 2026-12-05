import 'dart:convert';
import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:yaml/yaml.dart';

import '../fakes/fakes.dart';

/// The real prompt and schema, relative to `app/` where `flutter test` runs.
const modelSpecPath = '../content/model/model.yaml';

Map<String, Object?> modelSpecJson() =>
    jsonDecode(jsonEncode(loadYaml(File(modelSpecPath).readAsStringSync())))
        as Map<String, Object?>;

/// The sample bundle with the repo's real model spec in place of its stub.
ContentBundle contentWithModel({ModelSpec? model, bool noModel = false}) {
  final sample = sampleContent();
  return ContentBundle(
    contentVersion: sample.contentVersion,
    redFlags: sample.redFlags,
    presentations: sample.presentations,
    notCovered: sample.notCovered,
    tipTopics: sample.tipTopics,
    tips: sample.tips,
    directory: sample.directory,
    model: noModel ? null : model ?? ModelSpec.fromJson(modelSpecJson()),
  );
}

/// The sample presentation's question bank: question id to answer ids.
Map<String, List<String>> sampleBank() => {
  for (final q in sampleContent().presentations.single.questions)
    q.id: [for (final a in q.answers) a.id],
};

ExtractionRequest typedRequest(
  String text, {
  String? currentQuestionId = 'q_days',
  AppLanguage language = AppLanguage.si,
  Map<String, List<String>>? questions,
}) => ExtractionRequest(
  answer: TypedAnswer(text),
  language: language,
  ageBand: AgeBand.age18To64,
  sex: Sex.female,
  questions: questions ?? sampleBank(),
  currentQuestionId: currentQuestionId,
);

/// Records every request and answers with [response], or throws [error].
class FakeTransport implements GeminiTransport {
  FakeTransport({this.response = '', this.error});

  String response;
  Object? error;
  final List<GeminiRequest> sent = [];

  @override
  Future<String> send(GeminiRequest request) async {
    sent.add(request);
    if (error case final error?) throw error;
    return response;
  }
}

String responseJson({
  Map<String, Object?> answers = const {},
  List<Object?> uncertain = const [],
  bool nothingMatched = false,
  String? transcript,
}) => jsonEncode({
  'transcript': ?transcript,
  'answers': answers,
  'uncertain': uncertain,
  'nothing_matched': nothingMatched,
});
