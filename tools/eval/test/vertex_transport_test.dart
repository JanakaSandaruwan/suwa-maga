import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga_eval/vertex_transport.dart';

import 'support.dart';

void main() {
  final request = RequestBuilder(sampleContent()).build(
    const ExtractionRequest(
      answer: TypedAnswer('two days'),
      language: AppLanguage.en,
      ageBand: AgeBand.age18To64,
      sex: Sex.female,
      questions: {
        'q_days': ['under_3', '3_plus'],
      },
      currentQuestionId: 'q_days',
    ),
  );

  Map<String, Object?> candidate(List<Map<String, Object?>> parts) => {
    'candidates': [
      {
        'content': {'role': 'model', 'parts': parts},
        'finishReason': 'STOP',
      },
    ],
  };

  test('posts the app\'s request to the regional Vertex AI endpoint', () async {
    late http.Request sent;
    final transport = VertexTransport(
      project: 'demo-project',
      location: 'asia-south1',
      model: 'gemini-test',
      accessToken: 'token-123',
      client: MockClient((r) async {
        sent = r;
        return http.Response(
          jsonEncode(
            candidate([
              {'text': '{"answers":{}}'},
            ]),
          ),
          200,
        );
      }),
    );

    final text = await transport.send(request);

    expect(
      sent.url.toString(),
      'https://asia-south1-aiplatform.googleapis.com/v1/projects/demo-project/'
      'locations/asia-south1/publishers/google/models/'
      'gemini-test:generateContent',
    );
    expect(sent.method, 'POST');
    expect(sent.headers['Authorization'], 'Bearer token-123');
    expect(jsonDecode(sent.body), jsonDecode(jsonEncode(request.toJson())));
    expect(text, '{"answers":{}}');
  });

  test('uses the global endpoint for the global location', () {
    final transport = VertexTransport(
      project: 'p',
      location: 'global',
      model: 'm',
      accessToken: 't',
    );

    expect(
      transport.endpoint.toString(),
      'https://aiplatform.googleapis.com/v1/projects/p/locations/global/'
      'publishers/google/models/m:generateContent',
    );
    transport.close();
  });

  test('fails on an HTTP error', () async {
    final transport = VertexTransport(
      project: 'p',
      location: 'asia-south1',
      model: 'm',
      accessToken: 't',
      client: MockClient((_) async => http.Response('{"error":{}}', 429)),
    );

    await expectLater(
      transport.send(request),
      throwsA(isA<VertexException>()),
    );
  });

  group('responseText', () {
    test('joins the text parts and skips thoughts', () {
      expect(
        responseText(
          candidate([
            {'text': 'thinking', 'thought': true},
            {'text': '{"a":'},
            {'text': '1}'},
          ]),
        ),
        '{"a":1}',
      );
    });

    test('fails on a blocked or empty answer', () {
      expect(
        () => responseText({
          'promptFeedback': {'blockReason': 'SAFETY'},
        }),
        throwsA(isA<VertexException>()),
      );
      expect(
        () => responseText({
          'candidates': [
            {'finishReason': 'SAFETY'},
          ],
        }),
        throwsA(isA<VertexException>()),
      );
      expect(
        () => responseText(candidate([])),
        throwsA(isA<VertexException>()),
      );
    });
  });
}
