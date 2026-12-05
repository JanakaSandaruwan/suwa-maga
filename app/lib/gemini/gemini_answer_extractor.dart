import '../core/contracts/answer_extractor.dart';
import '../core/contracts/content_bundle.dart';
import 'request_builder.dart';
import 'response_parser.dart';

/// Sends one [GeminiRequest] and returns the model's JSON text. The app uses
/// `FirebaseGeminiTransport` (Firebase AI Logic, Vertex AI backend);
/// `tools/eval` posts the same request to Vertex AI; tests use a fake.
abstract interface class GeminiTransport {
  /// Completes with an error on any failure: network, App Check, quota, a
  /// blocked or empty response.
  Future<String> send(GeminiRequest request);
}

/// The app's [AnswerExtractor]: [RequestBuilder], then the transport, then
/// [parseExtraction]. Fails with an error, never an empty result, on any
/// failure (see [AnswerExtractor]).
class GeminiAnswerExtractor implements AnswerExtractor {
  GeminiAnswerExtractor({
    required ContentBundle content,
    required this._transport,
  }) : _builder = RequestBuilder(content);

  final RequestBuilder _builder;
  final GeminiTransport _transport;

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) async {
    try {
      final raw = await _transport.send(_builder.build(request));
      return parseExtraction(raw, request);
    } finally {
      _deleteClip(request.answer);
    }
  }

  /// Zero-fills the clip once the call has returned or failed, so no copy of
  /// the patient's voice stays in memory through this request. The recorder
  /// that made the clip deletes its own file.
  static void _deleteClip(PatientAnswer answer) {
    if (answer is! SpokenAnswer) return;
    try {
      answer.audio.fillRange(0, answer.audio.length, 0);
    } on UnsupportedError {
      // An unmodifiable view: the owner of the buffer deletes it.
    }
  }
}
