import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/contracts/answer_extractor.dart';
import '../core/contracts/content_bundle.dart';
import 'gemini_answer_extractor.dart';
import 'gemini_extraction_exception.dart';
import 'gemini_model.dart';
import 'header_filter.dart';
import 'request_builder.dart';

/// The app's [AnswerExtractor], once Firebase is started (T03).
AnswerExtractor firebaseAnswerExtractor(ContentBundle content) =>
    GeminiAnswerExtractor(
      content: content,
      transport: FirebaseGeminiTransport(),
    );

/// Sends requests through Firebase AI Logic with the Vertex AI backend
/// (`FirebaseAI.agentPlatform`, formerly `vertexAI`), never the Gemini
/// Developer API, so prompts are not used for training. App Check protects
/// the route once T03 turns it on.
///
/// Every request goes through [GeminiHeaderFilter]: the SDK attaches the
/// signed-in user's Firebase ID token, which holds their uid and phone
/// number or email, and the filter drops it with any other header not in
/// [allowedGeminiHeaders] (X1, X2).
///
/// One transport sends every kind of request, each to its own model and at
/// its own thinking level, because the request carries them
/// ([GeminiRequest.model], [GeminiRequest.thinkingLevel]) and
/// `RequestBuilder` sets them. So a table request cannot reach the
/// extraction model by a mistake in the wiring, nor an extraction or a
/// report request the table model, and whoever wires the table generator
/// (#161) or the report reader (#163) in passes this transport as it is.
class FirebaseGeminiTransport implements GeminiTransport {
  /// [httpClient] is the client below the header filter; tests pass a fake.
  FirebaseGeminiTransport({
    this.model = geminiModel,
    this.location = vertexLocation,
    this._app,
    http.Client? httpClient,
  }) : _client = GeminiHeaderFilter(httpClient ?? http.Client());

  /// The model of a request that names none: an extraction. A table request
  /// names its own, [geminiTableModel], and a report request [geminiModel];
  /// each goes there whatever this is.
  final String model;
  final String location;
  final FirebaseApp? _app;
  final http.Client _client;

  @override
  Future<String> send(GeminiRequest request) async {
    final generative = FirebaseAI.agentPlatform(app: _app, location: location)
        .generativeModel(
          model: request.model ?? model,
          systemInstruction: systemInstructionFor(request),
          generationConfig: generationConfigFor(request),
          httpClient: _client,
        );
    final response = await generative.generateContent([contentFor(request)]);
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw const GeminiExtractionException('Gemini returned no text');
    }
    return text;
  }
}

@visibleForTesting
Content systemInstructionFor(GeminiRequest request) =>
    Content.system(request.systemInstruction);

@visibleForTesting
Content contentFor(GeminiRequest request) => Content.multi([
  // A report request has no context: the image is its one part.
  if (request.context.isNotEmpty) TextPart(request.context),
  switch (request.answer) {
    GeminiText(:final text) => TextPart(text),
    GeminiAudio(:final bytes, :final mimeType) ||
    GeminiImage(
      :final bytes,
      :final mimeType,
    ) => InlineDataPart(mimeType, bytes),
  },
]);

@visibleForTesting
GenerationConfig generationConfigFor(GeminiRequest request) => GenerationConfig(
  // No temperature, in either kind of request: [geminiModel] ignores one,
  // and the table request was measured without one (gemini_model.dart).
  responseMimeType: GeminiRequest.responseMimeType,
  responseJsonSchema: request.responseSchema,
  thinkingConfig: ThinkingConfig.withThinkingLevel(
    _sdkThinkingLevel(request.thinkingLevel),
  ),
);

/// The request's thinking level as the SDK's enum, which serialises to the
/// same value: [geminiThinkingLevel] for an extraction, so the app and
/// `tools/eval` send the same level, and [geminiTableThinkingLevel] for a
/// table request. Throws if the SDK has no such level.
ThinkingLevel _sdkThinkingLevel(String level) =>
    ThinkingLevel.values.singleWhere((sdk) => sdk.toJson() == level);
