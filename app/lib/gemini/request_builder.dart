import 'dart:convert';
import 'dart:typed_data';

import '../core/contracts/answer_extractor.dart';
import '../core/contracts/common.dart';
import '../core/contracts/content_bundle.dart';
// The app's crop type, but for plain `dart run` (tools/eval, the probe),
// where the stand-in keeps this file free of `dart:ui`. Why the test is for
// `dart:mirrors`: report_crop_absent.dart.
import '../report/report_crop.dart'
    if (dart.library.mirrors) 'report_crop_absent.dart'
    show ReportCrop;
import 'gemini_extraction_exception.dart';
import 'gemini_model.dart';
import 'generated_table_exception.dart';
import 'report_prompt.dart';
import 'report_schema.dart';
import 'report_values.dart';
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
/// [buildTable] assembles a second request, from a [TableRequest]: it asks
/// Gemini to write a differential table for a problem no reviewed table
/// covers. Nothing in the app sends it yet (#160).
///
/// [buildReport] assembles the third, from a `ReportCrop` and nothing else:
/// it asks Gemini to read test results from the framed part of a report
/// photo. Nothing in the app sends it yet (#164).
///
/// The builder also sets how each request is sent: its thinking level, and
/// for a table or a report request its model ([GeminiRequest.model]). They
/// are constants of `gemini_model.dart`, the same for every patient.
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
  /// And, only when the request has them (#164):
  /// - `known` in the context: each question already asked with the answer
  ///   chosen, as the two texts [KnownAnswer] holds: a question's text and
  ///   the label of one of its answers, which [KnownAnswer.of] reads from
  ///   the content types. No caller can put a text of its own there;
  /// - `test_values` in the context: each usable result as test, value and
  ///   unit, always the standard value in the test's standard unit, and the
  ///   dengue NS1 result as test and result. These are the only numbers a
  ///   request ever carries. A refused result is not sent, and neither are
  ///   the number and unit a result was read as
  ///   ([ReportValue.numberAsRead], [ReportValue.unitAsRead]): those are for
  ///   the confirm screen;
  /// - one more line of prompt for each of the two ([tablePromptFor]), which
  ///   says what it is for.
  ///
  /// A request with neither is what it was before #164, to the byte: the
  /// same prompt and the same three keys of context.
  ///
  /// Nothing else. This reads nothing but its argument, and nothing from
  /// the builder's own content bundle. [TableRequest] has no field for a
  /// name, phone number, email, uid, profile id, device id, year of birth or
  /// history (X1, X2). The one free text it holds is
  /// [TableRequest.problem], the patient's own words; `known` is text of
  /// the content types, and `testValues` has no text at all.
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
    final known = [
      for (final asked in request.known)
        // A pair with a blank text says nothing, so it is left out. Reviewed
        // content has no blank text, so this drops nothing in practice.
        if (asked.question.trim().isNotEmpty && asked.answer.trim().isNotEmpty)
          {'question': asked.question, 'answer': asked.answer},
    ];
    final testValues = [
      // The standard value only. What a result was read as stays on the
      // phone, for the confirm screen.
      for (final value in request.testValues?.values ?? const <ReportValue>[])
        {
          'test': value.test.json,
          'value': value.written,
          'unit': value.unit.symbol,
        },
      if (request.testValues?.ns1 case final ns1?)
        {'test': DengueNs1.test, 'result': ns1.json},
    ];
    return GeminiRequest._(
      systemInstruction: tablePromptFor(
        known: known.isNotEmpty,
        testValues: testValues.isNotEmpty,
      ),
      context: jsonEncode({
        'language': request.language.code,
        'age_band': request.ageBand.json,
        'sex': request.sex.json,
        if (known.isNotEmpty) 'known': known,
        if (testValues.isNotEmpty) 'test_values': testValues,
      }),
      answer: GeminiText(request.problem),
      responseSchema: tableResponseSchema(),
      thinkingLevel: geminiTableThinkingLevel,
      model: geminiTableModel,
    );
  }

  /// The report request. It holds:
  /// - [reportPrompt], as the system instruction;
  /// - the crop's bytes, unchanged, as inline image data;
  /// - the response schema from [reportResponseSchema].
  ///
  /// Nothing else, and no context part at all: no language, age band or sex,
  /// no name and nothing from the content bundle (X1, X2). Reading numbers
  /// needs none of them, and this reads nothing but its argument.
  ///
  /// It takes a `ReportCrop` and no other type, and never bytes: the crop
  /// function is the only thing that makes one, from the frame the patient
  /// set and then saw the result of. Pass on the crop the report photo
  /// screen handed back; make none here or anywhere else in this folder.
  /// What the type does not promise is that the frame left the patient's
  /// name out: a name inside the frame is in these bytes (#163).
  ///
  /// It names [geminiModel] and [geminiThinkingLevel], the model and level
  /// of an extraction, not those of a table request. That model read both
  /// made-up reports of the first measurement correctly (8 Dec 2026, #164);
  /// the report of that measurement does not give the thinking level of its
  /// two calls, and they used another prompt and schema.
  GeminiRequest buildReport(ReportCrop crop) => GeminiRequest._(
    systemInstruction: reportPrompt,
    context: '',
    answer: GeminiImage._(crop.bytes, mimeType: ReportCrop.mimeType),
    responseSchema: reportResponseSchema(),
    thinkingLevel: geminiThinkingLevel,
    model: geminiModel,
  );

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
  /// table request (with a line more for each kind of context it carries),
  /// [reportPrompt] for a report request.
  final String systemInstruction;

  /// JSON text: language, age band and sex; for an extraction, the current
  /// question and the question bank too; for a table request, what is
  /// already known and the test values, when it has them.
  ///
  /// Empty for a report request, which has no context: then no context part
  /// is sent, and the image is the request's one part.
  final String context;

  /// The patient's answer; for a table request their words for the problem;
  /// for a report request the crop. Sent after [context].
  final GeminiAnswer answer;

  /// Sent as `responseJsonSchema`.
  final Map<String, Object?> responseSchema;

  /// Sent as `thinkingConfig.thinkingLevel`: [geminiThinkingLevel] for an
  /// extraction and a report request, [geminiTableThinkingLevel] for a table
  /// request.
  final String thinkingLevel;

  /// The model this request must go to, whatever model its transport was
  /// made for: [geminiTableModel] for a table request, [geminiModel] for a
  /// report request. Null for an extraction, which goes to the transport's
  /// own model as it always has: [geminiModel] in the app, and in
  /// `tools/eval` the model that run was started with.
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
          if (context.isNotEmpty) {'text': context},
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

/// The framed part of a report photo: the crop's own bytes, not a copy and
/// not changed. Only [RequestBuilder.buildReport] makes one, from a
/// `ReportCrop`: the constructor is private to this file, so no other file
/// can put bytes of its own into a request as an image.
final class GeminiImage extends GeminiAnswer {
  const GeminiImage._(this.bytes, {required this.mimeType});

  final Uint8List bytes;
  final String mimeType;

  @override
  Map<String, Object?> toJson() => {
    'inlineData': {'data': base64Encode(bytes), 'mimeType': mimeType},
  };
}
