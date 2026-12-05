import 'dart:typed_data';

import 'common.dart';

/// Maps a typed or spoken answer onto question and answer ids from the
/// presentation's bank (C4, C5). Gemini's one job; implemented only in
/// `lib/gemini/`.
///
/// Called only after `RedFlagMatcher.matchText` has passed the raw answer
/// (E3). The flow drops any id not in the bank and re-checks red flags on
/// the result.
abstract interface class AnswerExtractor {
  Future<ExtractionResult> extract(ExtractionRequest request);
}

/// Everything that may reach the model (X1, X2). Adding a field is a
/// `contract-change` PR that a person reviews: never a name, phone number,
/// email, uid, profile id, device id, year of birth or history.
class ExtractionRequest {
  const ExtractionRequest({
    required this.answer,
    required this.language,
    required this.ageBand,
    required this.sex,
    required this.questions,
    this.currentQuestionId,
  });

  final PatientAnswer answer;
  final AppLanguage language;
  final AgeBand ageBand;
  final Sex sex;

  /// The presentation's question bank: question id to its answer ids. The
  /// model may answer any of them, several at once.
  final Map<String, List<String>> questions;

  /// The question on screen, a hint so a bare "yes" or "three days" means
  /// something. Null on the home screen. If it comes back in
  /// [ExtractionResult.uncertain], the flow asks it again (C6).
  final String? currentQuestionId;
}

sealed class PatientAnswer {
  const PatientAnswer();
}

final class TypedAnswer extends PatientAnswer {
  const TypedAnswer(this.text);

  final String text;
}

/// A short clip, deleted once the model has answered.
final class SpokenAnswer extends PatientAnswer {
  const SpokenAnswer(this.audio, {required this.mimeType});

  final Uint8List audio;
  final String mimeType;
}

class ExtractionResult {
  const ExtractionResult({
    this.answers = const {},
    this.uncertain = const {},
    this.nothingMatched = false,
  });

  /// Question id to answer id.
  final Map<String, String> answers;

  /// Questions the model could not answer confidently; asked again (C6).
  final Set<String> uncertain;
  final bool nothingMatched;
}
