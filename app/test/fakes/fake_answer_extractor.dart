import 'package:suwa_maga/core/contracts/contracts.dart';

/// Returns [result] and keeps every request, so tests can check what would
/// have reached the model (X1, X2).
class FakeAnswerExtractor implements AnswerExtractor {
  FakeAnswerExtractor({
    this.result = const ExtractionResult(),
    List<String>? log,
  }) : log = log ?? [];

  ExtractionResult result;
  final List<ExtractionRequest> requests = [];
  final List<String> log;

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) async {
    log.add('extract');
    requests.add(request);
    return result;
  }
}
