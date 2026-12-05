import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_extraction_exception.dart';
import 'package:suwa_maga/gemini/response_schema.dart';

import 'gemini_test_support.dart';

void main() {
  final fixed = ModelSpec.fromJson(modelSpecJson()).responseSchema;
  final bank = sampleBank();

  Map<String, Object?> props(Map<String, Object?> schema) =>
      schema['properties']! as Map<String, Object?>;

  group('content/model/model.yaml', () {
    test('has a version, a prompt and the fixed schema parts', () {
      final spec = ModelSpec.fromJson(modelSpecJson());

      expect(spec.version, isNotEmpty);
      expect(spec.prompt, contains('nothing_matched'));
      expect(spec.prompt, contains('transcript'));
      expect(props(spec.responseSchema).keys, {
        'transcript',
        'answers',
        'uncertain',
        'nothing_matched',
      });
      expect(spec.responseSchema['required'], [
        'answers',
        'uncertain',
        'nothing_matched',
      ]);
      expect(spec.responseSchema['additionalProperties'], false);
    });
  });

  group('responseSchemaFor', () {
    test('gives each question in the bank an optional enum of its answers '
        '(C5)', () {
      final schema = responseSchemaFor(fixed, questions: bank, spoken: false);
      final answers = props(schema)['answers']! as Map<String, Object?>;

      expect(answers['properties'], {
        'q_screen_bleeding': {
          'type': 'string',
          'enum': ['yes', 'no'],
        },
        'q_days': {
          'type': 'string',
          'enum': ['under_3', '3_plus'],
        },
        'q_rash': {
          'type': 'string',
          'enum': ['yes', 'no'],
        },
      });
      expect(answers['additionalProperties'], false);
      expect(answers.containsKey('required'), isFalse);
    });

    test('uses only the ids in the request, not the whole presentation', () {
      final schema = responseSchemaFor(
        fixed,
        questions: {
          'q_days': ['3_plus'],
        },
        spoken: false,
      );
      final answers = props(schema)['answers']! as Map<String, Object?>;

      expect(answers['properties'], {
        'q_days': {
          'type': 'string',
          'enum': ['3_plus'],
        },
      });
    });

    test('limits uncertain to the bank\'s question ids', () {
      final schema = responseSchemaFor(fixed, questions: bank, spoken: false);
      final uncertain = props(schema)['uncertain']! as Map<String, Object?>;

      expect(uncertain['type'], 'array');
      expect(uncertain['items'], {
        'type': 'string',
        'enum': ['q_screen_bleeding', 'q_days', 'q_rash'],
      });
    });

    test('keeps nothing_matched and requires the three fixed fields', () {
      final schema = responseSchemaFor(fixed, questions: bank, spoken: false);

      expect(props(schema)['nothing_matched'], containsPair('type', 'boolean'));
      expect(schema['required'], ['answers', 'uncertain', 'nothing_matched']);
      expect(schema['additionalProperties'], false);
    });

    test('requires a transcript for a spoken answer', () {
      final schema = responseSchemaFor(fixed, questions: bank, spoken: true);

      expect(props(schema)['transcript'], containsPair('type', 'string'));
      expect(schema['required'], contains('transcript'));
    });

    test('has no transcript for a typed answer', () {
      final schema = responseSchemaFor(fixed, questions: bank, spoken: false);

      expect(props(schema).containsKey('transcript'), isFalse);
      expect(schema['required'], isNot(contains('transcript')));
    });

    test('never changes the bundle\'s fixed schema', () {
      final before = jsonEncode(fixed);

      responseSchemaFor(fixed, questions: bank, spoken: true);
      responseSchemaFor(fixed, questions: bank, spoken: false);

      expect(jsonEncode(fixed), before);
    });

    test('fails on an empty bank or a question with no answers', () {
      expect(
        () => responseSchemaFor(fixed, questions: {}, spoken: false),
        throwsA(isA<GeminiExtractionException>()),
      );
      expect(
        () =>
            responseSchemaFor(fixed, questions: {'q_days': []}, spoken: false),
        throwsA(isA<GeminiExtractionException>()),
      );
    });

    test('fails when a fixed part is missing or has the wrong type', () {
      Map<String, Object?> without(String property) {
        final copy = jsonDecode(jsonEncode(fixed)) as Map<String, Object?>;
        props(copy).remove(property);
        return copy;
      }

      for (final property in [
        'answers',
        'uncertain',
        'nothing_matched',
        'transcript',
      ]) {
        expect(
          () => responseSchemaFor(
            without(property),
            questions: bank,
            spoken: false,
          ),
          throwsA(isA<GeminiExtractionException>()),
          reason: property,
        );
      }

      final wrongType = jsonDecode(jsonEncode(fixed)) as Map<String, Object?>;
      (props(wrongType)['uncertain']! as Map<String, Object?>)['type'] =
          'string';
      expect(
        () => responseSchemaFor(wrongType, questions: bank, spoken: false),
        throwsA(isA<GeminiExtractionException>()),
      );
      expect(
        () => responseSchemaFor(
          {'type': 'array'},
          questions: bank,
          spoken: false,
        ),
        throwsA(isA<GeminiExtractionException>()),
      );
    });
  });
}
