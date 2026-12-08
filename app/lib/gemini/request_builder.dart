import 'dart:convert';
import 'dart:typed_data';

import '../core/contracts/answer_extractor.dart';
import '../core/contracts/common.dart';
import '../core/contracts/content_bundle.dart';
import 'gemini_extraction_exception.dart';
import 'gemini_model.dart';
import 'generated_table_exception.dart';
import 'response_schema.dart';
import 'table_prompt.dart';
import 'table_request.dart';
import 'table_schema.dart';

/// Assembles every request to Gemini, from an [ExtractionRequest] and the
/// reviewed content only (X1, X2). The one class that decides what reaches
/// the model: [GeminiRequest] has no public constructor, so a transport can
/// only send what this builds.
///
/// A request holds:
/// - the prompt from `content/model/`, as the system instruction;
/// - a JSON context: the language, age band and sex, the current question as
///   a hint, and the question bank: each question id with its answer ids, and
///   from the bundle the question text, answer labels and synonyms (C4) in
///   English and the patient's language;
/// - the patient's answer: the typed text, or the clip;
/// - the response schema from [responseSchemaFor] (C5).
///
/// Nothing else: no name, phone number, email, uid, profile id, device id,
/// year of birth or history. [ExtractionRequest] cannot carry them, and this
/// reads nothing but its arguments.
///
/// [buildTable] assembles the one other request, from a [TableRequest]: it
/// asks Gemini to write a differential table for a problem no reviewed table
/// covers. Nothing in the app sends it yet (#160).
///
/// The builder also sets how each request is sent: its thinking level, and
/// for a table request its model ([GeminiRequest.model]). Both are constants
/// of `gemini_model.dart`, the same for every patient.
class RequestBuilder {
  RequestBuilder(this._content);

  final ContentBundle _content;

  /// Throws [GeminiExtractionException] when the bundle has no model spec,
  /// the answer is empty, the current question is not in the bank, or the
  /// schema can't be built.
  GeminiRequest build(ExtractionRequest request) {
    final model = _content.model;
    if (model == null) {
      throw const GeminiExtractionException(
        'The content bundle has no model spec',
      );
    }
    final current = request.currentQuestionId;
    if (current != null && !request.questions.containsKey(current)) {
      throw GeminiExtractionException(
        'Current question $current is not in the question bank',
      );
    }

    final answer = switch (request.answer) {
      TypedAnswer(:final text) when text.trim().isNotEmpty => GeminiText(text),
      SpokenAnswer(:final audio, :final mimeType)
          when audio.isNotEmpty && mimeType.isNotEmpty =>
        GeminiAudio(audio, mimeType: mimeType),
      TypedAnswer() => throw const GeminiExtractionException(
        'The typed answer is blank',
      ),
      SpokenAnswer() => throw const GeminiExtractionException(
        'The spoken answer has no audio',
      ),
    };

    return GeminiRequest._(
      systemInstruction: model.prompt,
      context: jsonEncode(_context(request)),
      answer: answer,
      responseSchema: responseSchemaFor(
        model.responseSchema,
        questions: request.questions,
        spoken: answer is GeminiAudio,
      ),
      thinkingLevel: geminiThinkingLevel,
    );
  }

  /// The table request. It holds:
  /// - [tablePrompt], as the system instruction;
  /// - a JSON context: the language, age band and sex;
  /// - the patient's own words for the problem, as they are;
  /// - the response schema from [tableResponseSchema].
  ///
  /// Nothing else, and nothing from the content bundle: [TableRequest] cannot
  /// carry a name, phone number, email, uid, profile id, device id, year of
  /// birth or history, and this reads nothing but its argument (X1, X2).
  ///
  /// It names [geminiTableModel] and [geminiTableThinkingLevel], not the
  /// model and level of an extraction: `gemini_model.dart` has the reason and
  /// the measurement (#174).
  ///
  /// Throws [GeneratedTableException] when the problem text is blank.
  GeminiRequest buildTable(TableRequest request) {
    if (request.problem.trim().isEmpty) {
      throw const GeneratedTableException(
        GeneratedTableFault.blankProblem,
        'The problem text is blank',
      );
    }
    return GeminiRequest._(
      systemInstruction: tablePrompt,
      context: jsonEncode({
        'language': request.language.code,
        'age_band': request.ageBand.json,
        'sex': request.sex.json,
      }),
      answer: GeminiText(request.problem),
      responseSchema: tableResponseSchema(),
      thinkingLevel: geminiTableThinkingLevel,
      model: geminiTableModel,
    );
  }

  Map<String, Object?> _context(ExtractionRequest request) => {
    'language': request.language.code,
    'age_band': request.ageBand.json,
    'sex': request.sex.json,
    'current_question': request.currentQuestionId,
    'questions': [
      for (final MapEntry(key: id, value: answerIds)
          in request.questions.entries)
        _question(id, answerIds.toSet(), request.language),
    ],
  };

  Map<String, Object?> _question(
    String id,
    Set<String> answerIds,
    AppLanguage language,
  ) {
    final question = _find(id);
    return {
      'id': id,
      if (question != null) 'text': _text(question.text, language),
      'answers': [
        for (final answerId in answerIds)
          _answer(answerId, question?.answer(answerId), language),
      ],
    };
  }

  Map<String, Object?> _answer(
    String id,
    AnswerOption? option,
    AppLanguage language,
  ) => {
    'id': id,
    if (option != null) 'label': _text(option.label, language),
    if (option != null && option.synonyms.isNotEmpty)
      'synonyms': option.synonyms,
  };

  /// Question ids are global across the bundle (tools/bundle checks this).
  Question? _find(String id) {
    for (final presentation in _content.presentations) {
      final question = presentation.question(id);
      if (question != null) return question;
    }
    return null;
  }

  static Map<String, String> _text(LocalizedText text, AppLanguage language) =>
      {
        AppLanguage.en.code: text.en,
        if (language != AppLanguage.en) language.code: text.of(language),
      };
}

/// One request to Gemini, made only by [RequestBuilder].
final class GeminiRequest {
  const GeminiRequest._({
    required this.systemInstruction,
    required this.context,
    required this.answer,
    required this.responseSchema,
    required this.thinkingLevel,
    this.model,
  });

  static const responseMimeType = 'application/json';

  /// The prompt: from `content/model/` for an extraction, [tablePrompt] for a
  /// table request.
  final String systemInstruction;

  /// JSON text: language, age band and sex; for an extraction, the current
  /// question and the question bank too.
  final String context;

  /// The patient's answer, or for a table request their words for the
  /// problem, sent after [context].
  final GeminiAnswer answer;

  /// Sent as `responseJsonSchema`.
  final Map<String, Object?> responseSchema;

  /// Sent as `thinkingConfig.thinkingLevel`: [geminiThinkingLevel] for an
  /// extraction, [geminiTableThinkingLevel] for a table request.
  final String thinkingLevel;

  /// The model this request must go to, when that is not the model its
  /// transport was made for: [geminiTableModel] for a table request. Null for
  /// an extraction, which goes to the transport's own model as it always
  /// has: [geminiModel] in the app, and in `tools/eval` the model that run
  /// was started with.
  ///
  /// The model is not in the body ([toJson]): it is part of the address the
  /// body is posted to. `FirebaseGeminiTransport` reads it; a caller that
  /// posts [toJson] itself has to put it in the address.
  final String? model;

  /// The body of a Vertex AI `generateContent` call. The Firebase transport
  /// sends the same fields through the SDK; `tools/eval` posts this as is.
  Map<String, Object?> toJson() => {
    'systemInstruction': {
      'role': 'system',
      'parts': [
        {'text': systemInstruction},
      ],
    },
    'contents': [
      {
        'role': 'user',
        'parts': [
          {'text': context},
          answer.toJson(),
        ],
      },
    ],
    'generationConfig': {
      'responseMimeType': responseMimeType,
      'responseJsonSchema': responseSchema,
      'thinkingConfig': {'thinkingLevel': thinkingLevel},
    },
  };
}

sealed class GeminiAnswer {
  const GeminiAnswer();

  Map<String, Object?> toJson();
}

final class GeminiText extends GeminiAnswer {
  const GeminiText(this.text);

  final String text;

  @override
  Map<String, Object?> toJson() => {'text': text};
}

/// The clip itself, not a copy, so deleting the patient's clip deletes this.
final class GeminiAudio extends GeminiAnswer {
  const GeminiAudio(this.bytes, {required this.mimeType});

  final Uint8List bytes;
  final String mimeType;

  @override
  Map<String, Object?> toJson() => {
    'inlineData': {'data': base64Encode(bytes), 'mimeType': mimeType},
  };
}
