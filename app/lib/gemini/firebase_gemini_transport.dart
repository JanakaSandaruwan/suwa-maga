import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/contracts/answer_extractor.dart';
import '../core/contracts/content_bundle.dart';
import 'gemini_answer_extractor.dart';
import 'gemini_extraction_exception.dart';
import 'gemini_model.dart';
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
class FirebaseGeminiTransport implements GeminiTransport {
  FirebaseGeminiTransport({
    this.model = geminiModel,
    this.location = vertexLocation,
    this._app,
  });

  final String model;
  final String location;
  final FirebaseApp? _app;

  @override
  Future<String> send(GeminiRequest request) async {
    final generative = FirebaseAI.agentPlatform(app: _app, location: location)
        .generativeModel(
          model: model,
          systemInstruction: systemInstructionFor(request),
          generationConfig: generationConfigFor(request),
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
  TextPart(request.context),
  switch (request.answer) {
    GeminiText(:final text) => TextPart(text),
    GeminiAudio(:final bytes, :final mimeType) => InlineDataPart(
      mimeType,
      bytes,
    ),
  },
]);

@visibleForTesting
GenerationConfig generationConfigFor(GeminiRequest request) => GenerationConfig(
  responseMimeType: GeminiRequest.responseMimeType,
  responseJsonSchema: request.responseSchema,
);
