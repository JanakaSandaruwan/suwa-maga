import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_extraction_exception.dart';
import 'package:suwa_maga/gemini/response_parser.dart';

import 'gemini_test_support.dart';

void main() {
  final typed = typedRequest('una dawas 3k, oluwa ridenawa, le enawa');
  final spoken = ExtractionRequest(
    answer: SpokenAnswer(Uint8List.fromList([1, 2, 3]), mimeType: 'audio/mp4'),
    language: AppLanguage.si,
    ageBand: AgeBand.age18To64,
    sex: Sex.female,
    questions: sampleBank(),
    currentQuestionId: 'q_days',
  );

  final throwsExtraction = throwsA(isA<GeminiExtractionException>());

  test('returns every answered question, not only the current one', () {
    final result = parseExtraction(
      responseJson(
        answers: {
          'q_days': '3_plus',
          'q_rash': 'yes',
          'q_screen_bleeding': 'no',
        },
      ),
      typed,
    );

    expect(result.answers, {
      'q_days': '3_plus',
      'q_rash': 'yes',
      'q_screen_bleeding': 'no',
    });
    expect(result.uncertain, isEmpty);
    expect(result.nothingMatched, isFalse);
    expect(result.transcript, isNull);
  });

  test('drops a question or answer id that is not in the bank (C5)', () {
    final result = parseExtraction(
      responseJson(
        answers: {
          'q_days': '3_plus',
          'q_rash': 'maybe',
          'q_made_up': 'yes',
          'q_screen_bleeding': 1,
        },
      ),
      typed,
    );

    expect(result.answers, {'q_days': '3_plus'});
  });

  test('checks answers against the request\'s bank, not the presentation', () {
    final request = typedRequest(
      'una',
      questions: {
        'q_days': ['under_3', '3_plus'],
      },
    );

    final result = parseExtraction(
      responseJson(answers: {'q_days': 'under_3', 'q_rash': 'yes'}),
      request,
    );

    expect(result.answers, {'q_days': 'under_3'});
  });

  test('ignores a null answer', () {
    final result = parseExtraction(
      responseJson(answers: {'q_days': 'under_3', 'q_rash': null}),
      typed,
    );

    expect(result.answers, {'q_days': 'under_3'});
  });

  test('keeps uncertain questions from the bank and drops others', () {
    final result = parseExtraction(
      responseJson(uncertain: ['q_days', 'q_made_up', 7]),
      typed,
    );

    expect(result.uncertain, {'q_days'});
    expect(result.answers, isEmpty);
    expect(result.nothingMatched, isFalse);
  });

  test('an uncertain question loses its answer, so it is asked again (C6)', () {
    final result = parseExtraction(
      responseJson(
        answers: {'q_days': '3_plus', 'q_rash': 'yes'},
        uncertain: ['q_days'],
      ),
      typed,
    );

    expect(result.answers, {'q_rash': 'yes'});
    expect(result.uncertain, {'q_days'});
  });

  test('reports nothing_matched', () {
    final result = parseExtraction(responseJson(nothingMatched: true), typed);

    expect(result.nothingMatched, isTrue);
    expect(result.answers, isEmpty);
  });

  test('nothing_matched does not hold while an answer or an uncertain '
      'question is left', () {
    expect(
      parseExtraction(
        responseJson(answers: {'q_days': '3_plus'}, nothingMatched: true),
        typed,
      ).nothingMatched,
      isFalse,
    );
    expect(
      parseExtraction(
        responseJson(uncertain: ['q_days'], nothingMatched: true),
        typed,
      ).nothingMatched,
      isFalse,
    );
  });

  test('an empty response without nothing_matched is an error, never an '
      'empty result', () {
    expect(() => parseExtraction(responseJson(), typed), throwsExtraction);
    expect(
      () => parseExtraction(
        responseJson(answers: {'q_days': null}, uncertain: []),
        typed,
      ),
      throwsExtraction,
    );
  });

  test('a typed answer has no transcript, even if the model sends one', () {
    final result = parseExtraction(
      responseJson(answers: {'q_days': '3_plus'}, transcript: 'something'),
      typed,
    );

    expect(result.transcript, isNull);
  });

  test('a spoken answer keeps its transcript verbatim', () {
    const said = 'මට  දවස් තුනක් උණ, le enawa';
    final result = parseExtraction(
      responseJson(answers: {'q_days': '3_plus'}, transcript: said),
      spoken,
    );

    expect(result.transcript, said);
    expect(result.answers, {'q_days': '3_plus'});
  });

  test('a spoken answer without a transcript is an error, never a result', () {
    for (final transcript in [null, '', '   ']) {
      expect(
        () => parseExtraction(
          responseJson(answers: {'q_days': '3_plus'}, transcript: transcript),
          spoken,
        ),
        throwsExtraction,
        reason: '$transcript',
      );
    }
    expect(
      () => parseExtraction(
        jsonEncode({
          'transcript': 42,
          'answers': <String, Object?>{},
          'uncertain': <Object?>[],
          'nothing_matched': true,
        }),
        spoken,
      ),
      throwsExtraction,
    );
  });

  group('a response that breaks the schema is an error', () {
    test('not JSON', () {
      expect(() => parseExtraction('answers: yes', typed), throwsExtraction);
    });

    test('not an object', () {
      expect(() => parseExtraction('[]', typed), throwsExtraction);
    });

    test('a required field missing or of the wrong type', () {
      final good = jsonDecode(responseJson()) as Map<String, Object?>;
      for (final field in ['answers', 'uncertain', 'nothing_matched']) {
        final missing = Map.of(good)..remove(field);
        expect(
          () => parseExtraction(jsonEncode(missing), typed),
          throwsExtraction,
          reason: 'missing $field',
        );
        final wrong = Map.of(good)..[field] = 'yes';
        expect(
          () => parseExtraction(jsonEncode(wrong), typed),
          throwsExtraction,
          reason: 'wrong $field',
        );
      }
    });

    test('every id outside the bank and nothing else left', () {
      expect(
        () => parseExtraction(
          responseJson(
            answers: {'q_made_up': 'yes', 'q_days': 'forever'},
            uncertain: ['q_other'],
          ),
          typed,
        ),
        throwsExtraction,
      );
    });

    test('every id outside the bank, even with nothing_matched, so a first '
        'answer never gets the not-covered card from a failure', () {
      expect(
        () => parseExtraction(
          responseJson(answers: {'q_made_up': 'yes'}, nothingMatched: true),
          typed,
        ),
        throwsExtraction,
      );
      expect(
        () => parseExtraction(
          responseJson(uncertain: ['q_other'], nothingMatched: true),
          typed,
        ),
        throwsExtraction,
      );
    });
  });

  test('an error never holds the patient\'s words or the raw response', () {
    const said = 'mage nama Kamala, le enawa';
    final failures = <String>[
      'not json: $said',
      jsonEncode({'transcript': said}),
      responseJson(answers: {'q_made_up': said}),
    ];
    for (final raw in failures) {
      try {
        parseExtraction(raw, spoken);
        fail('expected an error for $raw');
      } on GeminiExtractionException catch (e) {
        expect(e.toString(), isNot(contains('Kamala')));
        expect(e.toString(), isNot(contains('le enawa')));
      }
    }
  });
}
