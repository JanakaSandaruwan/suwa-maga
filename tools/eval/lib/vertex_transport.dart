/// Posts the app's own [GeminiRequest] to Gemini on Vertex AI, the same model
/// and backend the app reaches through Firebase AI Logic, so the eval
/// measures the prompt, schema and parsing the app ships.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

class VertexException implements Exception {
  VertexException(this.message);

  final String message;

  @override
  String toString() => 'VertexException: $message';
}

class VertexTransport implements GeminiTransport {
  VertexTransport({
    required this.project,
    required this.location,
    required this.model,
    required this.accessToken,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String project;
  final String location;
  final String model;

  /// An OAuth access token, e.g. from `gcloud auth print-access-token`.
  final String accessToken;
  final http.Client _client;

  Uri get endpoint => Uri.parse(
    'https://${location == 'global' ? '' : '$location-'}'
    'aiplatform.googleapis.com/v1/projects/$project/locations/$location/'
    'publishers/google/models/$model:generateContent',
  );

  @override
  Future<String> send(GeminiRequest request) async {
    final response = await _client.post(
      endpoint,
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: jsonEncode(request.toJson()),
    );
    if (response.statusCode != 200) {
      throw VertexException(
        'HTTP ${response.statusCode}: ${utf8.decode(response.bodyBytes)}',
      );
    }
    return responseText(jsonDecode(utf8.decode(response.bodyBytes)));
  }

  void close() => _client.close();
}

/// The text of the first candidate, as the Firebase SDK's `response.text`
/// gives it: thought parts skipped, a blocked or empty answer an error.
String responseText(Object? json) {
  final candidates = json is Map ? json['candidates'] : null;
  if (candidates is! List || candidates.isEmpty) {
    final feedback = json is Map ? json['promptFeedback'] : null;
    throw VertexException('No candidates; prompt feedback: $feedback');
  }
  final candidate = candidates.first;
  if (candidate is! Map) throw VertexException('Malformed candidate');
  final finishReason = candidate['finishReason'];
  if (finishReason == 'SAFETY' || finishReason == 'RECITATION') {
    throw VertexException('Candidate blocked: $finishReason');
  }
  final content = candidate['content'];
  final parts = content is Map ? content['parts'] : null;
  final text = [
    if (parts is List)
      for (final part in parts)
        if (part is Map && part['thought'] != true && part['text'] is String)
          part['text'] as String,
  ].join();
  if (text.trim().isEmpty) throw VertexException('Gemini returned no text');
  return text;
}
