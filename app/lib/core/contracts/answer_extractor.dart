import 'dart:typed_data';

import 'common.dart';

/// Maps a typed or spoken answer onto question and answer ids from the
/// presentation's bank (C4, C5). Gemini's one job; implemented only in
/// `lib/gemini/`.
///
/// A typed answer reaches this only after `RedFlagMatcher.matchText` has
/// passed it (E3). A spoken answer has no text to check first: the flow runs
/// `matchText` on [ExtractionResult.transcript] before using any answer, then
/// drops ids not in the bank and runs `matchAnswers` on the rest. Speech
/// reaching the model first is the one agreed exception to checking before
/// any model call (decided 5 Dec 2026, #30). The 1990 button never waits on
/// this call.
///
/// [extract] completes with an error on any failure (network, App Check,
/// quota, a response that breaks the schema), and on a spoken answer whose
/// transcript is null or blank. It never reports a failure as an empty or
/// [ExtractionResult.nothingMatched] result. The flow applies the timeout
/// (T17 sets the value); on an error or timeout it asks the patient to tap or
/// type instead and uses no answer from that call.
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
    this.transcript,
  });

  /// Question id to answer id.
  final Map<String, String> answers;

  /// Questions the model could not answer confidently; asked again (C6).
  final Set<String> uncertain;
  final bool nothingMatched;

  /// What a spoken answer said, verbatim in the language spoken, for the
  /// red-flag keyword check (R3). Never null or blank for a spoken answer:
  /// [AnswerExtractor.extract] fails instead. Null for a typed answer. Used
  /// only for matching; never shown, logged or stored.
  final String? transcript;
}
