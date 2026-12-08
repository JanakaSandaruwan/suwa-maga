import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/firebase_gemini_transport.dart';
import 'package:suwa_maga/gemini/gemini_model.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

import 'gemini_test_support.dart';

void main() {
  final builder = RequestBuilder(contentWithModel());

  Map<String, Object?> sdkJson(GeminiRequest request) => jsonDecode(
    jsonEncode({
      'systemInstruction': systemInstructionFor(request).toJson(),
      'contents': [contentFor(request).toJson()],
      'generationConfig': generationConfigFor(request).toJson(),
    }),
  ) as Map<String, Object?>;

  Map<String, Object?> builderJson(GeminiRequest request) =>
      jsonDecode(jsonEncode(request.toJson())) as Map<String, Object?>;

  test('the SDK sends exactly what the builder built, for a typed answer', () {
    final request = builder.build(typedRequest('una dawas thunai'));

    expect(sdkJson(request), builderJson(request));
  });

  test('the SDK sends exactly what the builder built, for a spoken '
      'answer', () {
    final request = builder.build(
      ExtractionRequest(
        answer: SpokenAnswer(
          Uint8List.fromList([5, 6, 7]),
          mimeType: 'audio/aac',
        ),
        language: AppLanguage.si,
        ageBand: AgeBand.under5,
        sex: Sex.male,
        questions: sampleBank(),
      ),
    );

    expect(sdkJson(request), builderJson(request));
  });

  test('asks for JSON that follows the response schema', () {
    final request = builder.build(typedRequest('una'));
    final config = generationConfigFor(request).toJson();

    expect(config['responseMimeType'], 'application/json');
    expect(config['responseJsonSchema'], request.responseSchema);
    expect(config.containsKey('responseSchema'), isFalse);
  });

  // Until #136 this pinned temperature 0 and a thinking budget of 0, the
  // settings of a Gemini 2.5 model. `gemini-3.5-flash-lite` ignores a custom
  // temperature (its model page) and takes a thinking level in place of the
  // budget, so this now pins that no other setting is sent and that the
  // level is the lowest.
  test('sends no temperature and the lowest thinking level, as the eval '
      'does', () {
    final request = builder.build(typedRequest('una'));
    final config = generationConfigFor(request).toJson();
    final body = request.toJson()['generationConfig']! as Map;

    expect(geminiThinkingLevel, 'MINIMAL');
    for (final json in [config, body]) {
      expect(json.keys, {
        'responseMimeType',
        'responseJsonSchema',
        'thinkingConfig',
      });
      expect(json['thinkingConfig'], {'thinkingLevel': geminiThinkingLevel});
    }
  });

  test('sends through the header filter', () {
    final source = File('lib/gemini/firebase_gemini_transport.dart')
        .readAsStringSync();

    expect(source, contains('GeminiHeaderFilter('));
    expect(source, contains('httpClient: _client'));
  });

  // Named "near Sri Lanka" until #136. The location is now `global`, which
  // is no place in particular (gemini_model.dart).
  test('defaults to the model and location in gemini_model.dart', () {
    final transport = FirebaseGeminiTransport();

    expect(transport.model, geminiModel);
    expect(transport.location, vertexLocation);
    // The location decides where a patient's words may be processed, and a
    // person chose it (#136), so it is pinned by value. docs/architecture.md
    // states `global` and what it means in three places: The Gemini call,
    // Privacy, and the Location cell under Deployment. A change here changes
    // those three too.
    expect(vertexLocation, 'global');
  });

  group('only lib/gemini/ talks to Gemini', () {
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    test('no file outside lib/gemini/ imports firebase_ai', () {
      for (final file in sources) {
        if (file.path.startsWith('lib/gemini/')) continue;
        expect(
          file.readAsStringSync(),
          isNot(contains('package:firebase_ai')),
          reason: file.path,
        );
      }
    });

    test('lib/gemini/ uses the Vertex AI backend, never the Gemini '
        'Developer API', () {
      final gemini = sources.where((f) => f.path.startsWith('lib/gemini/'));
      final all = gemini.map((f) => f.readAsStringSync()).join('\n');

      expect(all, contains('FirebaseAI.agentPlatform('));
      expect(all, isNot(contains('googleAI(')));
    });

    test('the extractor needs only plain Dart, so tools/eval can run it', () {
      final seen = <String>{};
      void visit(String path) {
        if (!seen.add(path)) return;
        final source = File(path).readAsStringSync();
        final imports = RegExp(
          r"^import '([^']+)';",
          multiLine: true,
        ).allMatches(source).map((m) => m.group(1)!);
        for (final import in imports) {
          if (import.startsWith('dart:')) continue;
          expect(import, isNot(startsWith('package:')), reason: path);
          visit(File(path).parent.uri.resolve(import).toFilePath());
        }
      }

      visit('lib/gemini/gemini_answer_extractor.dart');
      visit('lib/gemini/gemini_model.dart');

      expect(seen, contains('lib/gemini/request_builder.dart'));
      expect(seen, contains('lib/gemini/response_parser.dart'));
    });
  });
}
