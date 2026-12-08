import 'dart:io';

import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/gemini_model.dart';
import 'package:suwa_maga_eval/agreement.dart';
import 'package:suwa_maga_eval/content.dart';
import 'package:suwa_maga_eval/scenarios.dart';
import 'package:suwa_maga_eval/vertex_transport.dart';

const _usage =
    '''
Sends each extraction scenario to Gemini on Vertex AI with the app's request
builder, prompt and schema, and reports question and answer agreement.

From tools/eval/, after `flutter pub get` and `tools/bundle`:

  dart run bin/eval.dart --project=<Google Cloud project id> [options]

  --project=<id>       the Firebase project (or GOOGLE_CLOUD_PROJECT)
  --location=<name>    global or a region; default $vertexLocation, as the app
  --model=<name>       default $geminiModel, as the app
  --content=<file>     default ../../app/assets/content.json
  --model-spec=<file>  default ../../content/model/model.yaml
  --scenarios=<dir>    default ../../content/scenarios

The access token comes from VERTEX_ACCESS_TOKEN, or else from
`gcloud auth print-access-token`. Every scenario is one paid Gemini call.
''';

const _keys = {
  'project',
  'location',
  'model',
  'content',
  'model-spec',
  'scenarios',
};

Future<void> main(List<String> args) async {
  final options = <String, String>{};
  for (final arg in args) {
    final match = RegExp(r'^--([a-z-]+)=(.+)$').firstMatch(arg);
    if (match == null || !_keys.contains(match[1])) {
      stderr.write(_usage);
      exitCode = arg == '--help' ? 0 : 64;
      return;
    }
    options[match[1]!] = match[2]!;
  }
  final project =
      options['project'] ?? Platform.environment['GOOGLE_CLOUD_PROJECT'];
  if (project == null || project.isEmpty) {
    stderr.write(_usage);
    exitCode = 64;
    return;
  }
  final location = options['location'] ?? vertexLocation;
  final model = options['model'] ?? geminiModel;

  final content = loadContent(
    bundle: File(options['content'] ?? '../../app/assets/content.json'),
    modelSpec: File(options['model-spec'] ?? '../../content/model/model.yaml'),
  );
  final scenarios = loadScenarios(
    Directory(options['scenarios'] ?? '../../content/scenarios'),
    content,
  );
  if (scenarios.isEmpty) {
    stderr.writeln('No extraction scenarios found.');
    exitCode = 1;
    return;
  }

  final transport = VertexTransport(
    project: project,
    location: location,
    model: model,
    accessToken: await _accessToken(),
  );
  try {
    final outcomes = await evaluate(
      scenarios,
      GeminiAnswerExtractor(content: content, transport: transport),
    );
    stdout.write(
      report(
        outcomes,
        model: model,
        location: location,
        modelVersion: content.model!.version,
      ),
    );
  } finally {
    transport.close();
  }
}

Future<String> _accessToken() async {
  final fromEnvironment = Platform.environment['VERTEX_ACCESS_TOKEN'];
  if (fromEnvironment != null && fromEnvironment.isNotEmpty) {
    return fromEnvironment;
  }
  final result = await Process.run('gcloud', ['auth', 'print-access-token']);
  if (result.exitCode != 0) {
    throw StateError(
      'No access token: set VERTEX_ACCESS_TOKEN or sign in with gcloud',
    );
  }
  return (result.stdout as String).trim();
}
