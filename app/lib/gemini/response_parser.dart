import 'dart:convert';

import '../core/contracts/answer_extractor.dart';
import 'gemini_extraction_exception.dart';

/// Turns Gemini's JSON into an [ExtractionResult], checking every returned
/// pair against the request's question bank again (C5).
///
/// - A pair whose question or answer id is not in the bank is dropped, as is
///   an unknown id in `uncertain`.
/// - A question listed as uncertain loses any answer given for it, so the
///   flow asks it again rather than guessing (C6).
/// - `nothing_matched` holds only when no answer and no uncertain question is
///   left.
/// - A spoken answer's transcript is kept verbatim; a typed answer's result
///   has none.
///
/// Throws [GeminiExtractionException], never returning an empty result for a
/// failure, when the text is not a JSON object, a required field is missing
/// or of the wrong type, a spoken answer has a null or blank transcript, or
/// every id the model returned was dropped and nothing else is left.
ExtractionResult parseExtraction(String raw, ExtractionRequest request) {
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    // The raw text may hold the patient's words: never put it in the error.
    throw const GeminiExtractionException('The response is not JSON');
  }
  if (json is! Map<String, Object?>) {
    throw const GeminiExtractionException('The response is not an object');
  }

  final bank = request.questions;
  var dropped = 0;

  final answers = <String, String>{};
  for (final MapEntry(key: question, :value) in _object(
    json,
    'answers',
  ).entries) {
    if (value == null) continue;
    if (value is String && (bank[question]?.contains(value) ?? false)) {
      answers[question] = value;
    } else {
      dropped++;
    }
  }

  final uncertain = <String>{};
  for (final question in _list(json, 'uncertain')) {
    if (question is String && bank.containsKey(question)) {
      uncertain.add(question);
    } else {
      dropped++;
    }
  }
  answers.removeWhere((question, _) => uncertain.contains(question));

  final nothingMatched = switch (json['nothing_matched']) {
    final bool value => value && answers.isEmpty && uncertain.isEmpty,
    _ => throw const GeminiExtractionException(
      'The response has no "nothing_matched" true or false',
    ),
  };

  String? transcript;
  if (request.answer is SpokenAnswer) {
    transcript = switch (json['transcript']) {
      final String text when text.trim().isNotEmpty => text,
      _ => throw const GeminiExtractionException(
        'The spoken answer came back without a transcript',
      ),
    };
  }

  if (dropped > 0 && answers.isEmpty && uncertain.isEmpty && !nothingMatched) {
    throw const GeminiExtractionException(
      'Every id in the response was outside the question bank',
    );
  }

  return ExtractionResult(
    answers: answers,
    uncertain: uncertain,
    nothingMatched: nothingMatched,
    transcript: transcript,
  );
}

Map<String, Object?> _object(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final Map<String, Object?> value => value,
      _ => throw GeminiExtractionException('The response has no "$key" object'),
    };

List<Object?> _list(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final List<Object?> value => value,
      _ => throw GeminiExtractionException('The response has no "$key" list'),
    };
