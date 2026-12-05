import 'dart:convert';

import 'gemini_extraction_exception.dart';

/// Builds the response schema for one request (C5) from the fixed parts in
/// `content/model/` and the presentation's question bank.
///
/// - `answers` gets one optional property per question, an enum of that
///   question's answer ids, so Gemini cannot return a question or an answer
///   that doesn't exist, and can fill several from one sentence.
/// - `uncertain` lists only the bank's question ids.
/// - A spoken answer must come back with a `transcript` (E3, R3); a typed
///   answer gets no `transcript` property at all.
///
/// [fixed] is never changed. Throws [GeminiExtractionException] when [fixed]
/// lacks a part this needs, or the bank is empty or has a question with no
/// answers.
Map<String, Object?> responseSchemaFor(
  Map<String, Object?> fixed, {
  required Map<String, List<String>> questions,
  required bool spoken,
}) {
  if (questions.isEmpty) {
    throw const GeminiExtractionException('The question bank is empty');
  }
  for (final MapEntry(key: id, value: answers) in questions.entries) {
    if (answers.isEmpty) {
      throw GeminiExtractionException('Question $id has no answers');
    }
  }

  final schema = _deepCopy(fixed);
  if (schema['type'] != 'object') {
    throw const GeminiExtractionException(
      'The response schema in content/model is not an object',
    );
  }
  final properties = _property(schema, 'properties');
  final answers = _typed(properties, 'answers', 'object');
  final uncertain = _typed(properties, 'uncertain', 'array');
  _typed(properties, 'nothing_matched', 'boolean');
  _typed(properties, 'transcript', 'string');

  answers['properties'] = <String, Object?>{
    for (final MapEntry(key: id, value: values) in questions.entries)
      id: <String, Object?>{'type': 'string', 'enum': values.toSet().toList()},
  };
  uncertain['items'] = <String, Object?>{
    ...?_optionalObject(uncertain['items']),
    'type': 'string',
    'enum': questions.keys.toList(),
  };

  final required = [
    for (final name in schema['required'] as List<Object?>? ?? const [])
      if (name != 'transcript') name,
  ];
  if (spoken) {
    required.add('transcript');
  } else {
    properties.remove('transcript');
  }
  schema['required'] = required;
  return schema;
}

Map<String, Object?> _deepCopy(Map<String, Object?> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, Object?>;

Map<String, Object?> _property(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final Map<String, Object?> value => value,
      _ => throw GeminiExtractionException(
        'The response schema in content/model has no "$key" object',
      ),
    };

Map<String, Object?> _typed(
  Map<String, Object?> properties,
  String key,
  String type,
) {
  final property = _property(properties, key);
  if (property['type'] != type) {
    throw GeminiExtractionException(
      'The response schema in content/model gives "$key" a type other than '
      '$type',
    );
  }
  return property;
}

Map<String, Object?>? _optionalObject(Object? json) =>
    json is Map<String, Object?> ? json : null;
