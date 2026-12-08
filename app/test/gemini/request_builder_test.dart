import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_extraction_exception.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

import 'gemini_test_support.dart';

void main() {
  final content = contentWithModel();
  final builder = RequestBuilder(content);

  Map<String, Object?> contextOf(GeminiRequest request) =>
      jsonDecode(request.context) as Map<String, Object?>;

  test('sends the prompt from content/model as the system instruction', () {
    final request = builder.build(typedRequest('una dawas thunai'));

    expect(request.systemInstruction, content.model!.prompt);
  });

  test('the context holds only language, age band, sex, current question '
      'and the bank', () {
    final context = contextOf(builder.build(typedRequest('una')));

    expect(context.keys, {
      'language',
      'age_band',
      'sex',
      'current_question',
      'questions',
    });
    expect(context['language'], 'si');
    expect(context['age_band'], '18_to_64');
    expect(context['sex'], 'female');
    expect(context['current_question'], 'q_days');
  });

  test('the current question is null on the home screen', () {
    final context = contextOf(
      builder.build(typedRequest('una', currentQuestionId: null)),
    );

    expect(context['current_question'], isNull);
  });

  test('sends every question in the bank, not only the current one', () {
    final context = contextOf(builder.build(typedRequest('una')));
    final questions = context['questions']! as List<Object?>;

    expect(
      [for (final q in questions) (q! as Map)['id']],
      ['q_screen_bleeding', 'q_days', 'q_rash'],
    );
  });

  test('describes each answer id with its reviewed label and synonyms (C4), '
      'in English and the patient\'s language', () {
    final context = contextOf(builder.build(typedRequest('una')));
    final days = (context['questions']! as List<Object?>)[1];

    expect(days, {
      'id': 'q_days',
      'text': {
        'en': 'How many days, sample?',
        'si': '[si] How many days, sample?',
      },
      'answers': [
        {
          'id': 'under_3',
          'label': {'en': 'Under 3 days', 'si': '[si] Under 3 days'},
          'synonyms': {
            'en': ['two days'],
            'romanised': ['deka'],
          },
        },
        {
          'id': '3_plus',
          'label': {'en': '3 days or more', 'si': '[si] 3 days or more'},
        },
      ],
    });
  });

  test('sends English text only once for an English speaker', () {
    final context = contextOf(
      builder.build(typedRequest('fever', language: AppLanguage.en)),
    );
    final days = (context['questions']! as List<Object?>)[1]! as Map;

    expect(days['text'], {'en': 'How many days, sample?'});
  });

  test('sends only the answer ids in the request, and bare ids for a '
      'question the bundle lacks', () {
    final context = contextOf(
      builder.build(
        typedRequest(
          'una',
          currentQuestionId: null,
          questions: {
            'q_days': ['3_plus'],
            'q_unknown': ['a', 'b'],
          },
        ),
      ),
    );

    expect(context['questions'], [
      {
        'id': 'q_days',
        'text': {
          'en': 'How many days, sample?',
          'si': '[si] How many days, sample?',
        },
        'answers': [
          {
            'id': '3_plus',
            'label': {'en': '3 days or more', 'si': '[si] 3 days or more'},
          },
        ],
      },
      {
        'id': 'q_unknown',
        'answers': [
          {'id': 'a'},
          {'id': 'b'},
        ],
      },
    ]);
  });

  test('sends a typed answer verbatim after the context', () {
    final request = builder.build(typedRequest('  una  dawas 3k  '));

    expect(request.answer, isA<GeminiText>());
    expect((request.answer as GeminiText).text, '  una  dawas 3k  ');
    final parts =
        ((request.toJson()['contents']! as List).single as Map)['parts']
            as List;
    expect(parts, [
      {'text': request.context},
      {'text': '  una  dawas 3k  '},
    ]);
  });

  test('sends a spoken answer as the clip itself, not a copy', () {
    final clip = Uint8List.fromList([1, 2, 3, 4]);
    final request = builder.build(
      ExtractionRequest(
        answer: SpokenAnswer(clip, mimeType: 'audio/mp4'),
        language: AppLanguage.ta,
        ageBand: AgeBand.age65Plus,
        sex: Sex.male,
        questions: sampleBank(),
      ),
    );

    final audio = request.answer as GeminiAudio;
    expect(identical(audio.bytes, clip), isTrue);
    expect(audio.mimeType, 'audio/mp4');
    expect(audio.toJson(), {
      'inlineData': {'data': base64Encode(clip), 'mimeType': 'audio/mp4'},
    });
    expect(
      request.responseSchema['required'],
      contains('transcript'),
      reason: 'a spoken answer must come back with a transcript',
    );
  });

  test('is a Vertex AI generateContent body with a JSON response schema', () {
    final request = builder.build(typedRequest('una'));
    final json = request.toJson();

    expect(json.keys, {'systemInstruction', 'contents', 'generationConfig'});
    expect(json['systemInstruction'], {
      'role': 'system',
      'parts': [
        {'text': content.model!.prompt},
      ],
    });
    // Since #136: no temperature, which `gemini-3.5-flash-lite` ignores (its
    // model page), and a thinking level where a Gemini 2.5 model took a
    // thinking budget of 0.
    expect(json['generationConfig'], {
      'responseMimeType': 'application/json',
      'responseJsonSchema': request.responseSchema,
      'thinkingConfig': {'thinkingLevel': 'MINIMAL'},
    });
    expect(
      ((request.responseSchema['properties']! as Map)['answers']!
          as Map)['properties'],
      hasLength(3),
    );
  });

  group('fails, so the flow asks to tap or type,', () {
    void expectFails(ExtractionRequest request, {ContentBundle? bundle}) {
      expect(
        () => RequestBuilder(bundle ?? content).build(request),
        throwsA(isA<GeminiExtractionException>()),
      );
    }

    test('when the bundle has no model spec', () {
      expectFails(typedRequest('una'), bundle: contentWithModel(noModel: true));
    });

    test('when the current question is not in the bank', () {
      expectFails(typedRequest('una', currentQuestionId: 'q_elsewhere'));
    });

    test('when the typed answer is blank', () {
      expectFails(typedRequest('   '));
    });

    test('when the clip is empty', () {
      expectFails(
        ExtractionRequest(
          answer: SpokenAnswer(Uint8List(0), mimeType: 'audio/mp4'),
          language: AppLanguage.si,
          ageBand: AgeBand.age18To64,
          sex: Sex.female,
          questions: sampleBank(),
        ),
      );
    });

    test('when the bank is empty', () {
      expectFails(typedRequest('una', currentQuestionId: null, questions: {}));
    });
  });
}
