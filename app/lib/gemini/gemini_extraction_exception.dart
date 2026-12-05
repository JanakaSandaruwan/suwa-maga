/// Why a Gemini extraction failed. The flow treats it like any other error:
/// it asks the patient to tap or type instead and uses no answer from the call.
///
/// The message never holds the patient's answer, a transcript or the model's
/// raw response, so it is safe to log.
class GeminiExtractionException implements Exception {
  const GeminiExtractionException(this.message);

  final String message;

  @override
  String toString() => 'GeminiExtractionException: $message';
}
