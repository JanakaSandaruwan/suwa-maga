import '../core/contracts/common.dart';

/// The response schema of a table request, sent as `responseJsonSchema`
/// (structured output, as C5 does it for extraction): a differential table in
/// the app's own shape. A new map on every call, so a caller can't change it
/// for the next.
///
/// It uses only the JSON Schema keywords the extraction schema in
/// `content/model/` already uses (`type`, `properties`, `items`, `enum`,
/// `required`, `description`, `additionalProperties`). The limits on how many
/// causes, questions and rows are in the prompt, in words, and are enforced by
/// `parseGeneratedTable`, not here: no call had been made with this schema
/// when it was written, so it asks the API for nothing new. A table request
/// therefore holds no JSON number, as an extraction request holds none.
///
/// The schema shapes the reply; it is not a safety check. Whatever comes back
/// goes through `parseGeneratedTable`.
Map<String, Object?> tableResponseSchema() => {
  'type': 'object',
  'properties': {
    'covered': {
      'type': 'boolean',
      'description':
          'False when the words are not a health problem or no honest table '
          'can be written; then the lists are empty.',
    },
    'causes': {
      'type': 'array',
      'description': 'The possible causes, the dangerous ones included.',
      'items': {
        'type': 'object',
        'properties': {
          'id': {'type': 'string'},
          'label': {
            'type': 'string',
            'description': 'A plain name for the cause.',
          },
          'band': {
            'type': 'string',
            'enum': [for (final band in UrgencyBand.values) band.json],
          },
          'must_not_miss': {'type': 'boolean'},
          'warning_signs': {
            'type': 'array',
            'description':
                'Signs that mean the person must go to an emergency unit at '
                'once.',
            'items': {'type': 'string'},
          },
        },
        'required': ['id', 'label', 'band', 'must_not_miss', 'warning_signs'],
        'additionalProperties': false,
      },
    },
    'questions': {
      'type': 'array',
      'description': 'Questions the patient can answer from fixed choices.',
      'items': {
        'type': 'object',
        'properties': {
          'id': {'type': 'string'},
          'text': {'type': 'string', 'description': 'The question as asked.'},
          'label': {
            'type': 'string',
            'description': 'Two to four words naming what the question asks.',
          },
          'answers': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'id': {'type': 'string'},
                'label': {
                  'type': 'string',
                  'description': 'The text on the button.',
                },
              },
              'required': ['id', 'label'],
              'additionalProperties': false,
            },
          },
        },
        'required': ['id', 'text', 'label', 'answers'],
        'additionalProperties': false,
      },
    },
    'evidence': {
      'type': 'array',
      'description':
          'What one answer to one question means for the causes, by id.',
      'items': {
        'type': 'object',
        'properties': {
          'question': {'type': 'string'},
          'answer': {'type': 'string'},
          'supports': {
            'type': 'array',
            'items': {'type': 'string'},
          },
          'rules_out': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
        'required': ['question', 'answer', 'supports', 'rules_out'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['covered', 'causes', 'questions', 'evidence'],
  'additionalProperties': false,
};
