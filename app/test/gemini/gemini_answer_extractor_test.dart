import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/gemini_extraction_exception.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

import 'gemini_test_support.dart';

void main() {
  late FakeTransport transport;
  late GeminiAnswerExtractor extractor;

  setUp(() {
    transport = FakeTransport();
    extractor = GeminiAnswerExtractor(
      content: contentWithModel(),
      transport: transport,
    );
  });

  ExtractionRequest spokenRequest(Uint8List clip) => ExtractionRequest(
    answer: SpokenAnswer(clip, mimeType: 'audio/mp4'),
    language: AppLanguage.ta,
    ageBand: AgeBand.age18To64,
    sex: Sex.male,
    questions: sampleBank(),
    currentQuestionId: 'q_days',
  );

  test(
    'sends the builder\'s request and returns the checked answers',
    () async {
      transport.response = responseJson(
        answers: {'q_days': '3_plus', 'q_rash': 'yes', 'q_made_up': 'yes'},
      );
      final request = typedRequest('una dawas 3k, oluwa ridenawa');

      final result = await extractor.extract(request);

      expect(transport.sent, hasLength(1));
      expect(
        jsonEncode(transport.sent.single.toJson()),
        jsonEncode(RequestBuilder(contentWithModel()).build(request).toJson()),
      );
      expect(result.answers, {'q_days': '3_plus', 'q_rash': 'yes'});
    },
  );

  test('returns the transcript of a spoken answer', () async {
    transport.response = responseJson(
      answers: {'q_days': 'under_3'},
      transcript: 'இரண்டு நாள் காய்ச்சல்',
    );

    final result = await extractor.extract(
      spokenRequest(Uint8List.fromList([9, 8, 7])),
    );

    expect(result.transcript, 'இரண்டு நாள் காய்ச்சல்');
    expect(result.answers, {'q_days': 'under_3'});
  });

  group('fails with an error, never an empty result,', () {
    test('when the call fails', () async {
      transport.error = Exception('network down');

      await expectLater(
        extractor.extract(typedRequest('una')),
        throwsA(isA<Exception>()),
      );
    });

    test('when the response breaks the schema', () async {
      transport.response = 'Sorry, I cannot help with that.';

      await expectLater(
        extractor.extract(typedRequest('una')),
        throwsA(isA<GeminiExtractionException>()),
      );
    });

    test('when a spoken answer comes back without a transcript', () async {
      transport.response = responseJson(answers: {'q_days': 'under_3'});

      await expectLater(
        extractor.extract(spokenRequest(Uint8List.fromList([1]))),
        throwsA(isA<GeminiExtractionException>()),
      );
    });

    test('before any call when the request can\'t be built', () async {
      final noModel = GeminiAnswerExtractor(
        content: contentWithModel(noModel: true),
        transport: transport,
      );

      await expectLater(
        noModel.extract(typedRequest('una')),
        throwsA(isA<GeminiExtractionException>()),
      );
      expect(transport.sent, isEmpty);
    });
  });

  group('deletes the clip once the call returns', () {
    test('after an answer', () async {
      final clip = Uint8List.fromList([1, 2, 3, 4, 5]);
      transport.response = responseJson(
        answers: {'q_days': 'under_3'},
        transcript: 'two days',
      );

      await extractor.extract(spokenRequest(clip));

      expect(clip, everyElement(0));
    });

    test('after a failure', () async {
      final clip = Uint8List.fromList([1, 2, 3, 4, 5]);
      transport.error = Exception('quota');

      await expectLater(
        extractor.extract(spokenRequest(clip)),
        throwsA(isA<Exception>()),
      );

      expect(clip, everyElement(0));
    });

    test('not before the call has the clip', () async {
      final clip = Uint8List.fromList([1, 2, 3]);
      List<int>? seen;
      final capturing = _CapturingTransport((request) {
        seen = List.of((request.answer as GeminiAudio).bytes);
        return responseJson(transcript: 'x', nothingMatched: true);
      });

      await GeminiAnswerExtractor(
        content: contentWithModel(),
        transport: capturing,
      ).extract(spokenRequest(clip));

      expect(seen, [1, 2, 3]);
      expect(clip, everyElement(0));
    });

    test('and copes with a clip it cannot change', () async {
      final clip = Uint8List.fromList([1, 2, 3]).asUnmodifiableView();
      transport.response = responseJson(transcript: 'x', nothingMatched: true);

      final result = await extractor.extract(spokenRequest(clip));

      expect(result.nothingMatched, isTrue);
    });
  });
}

class _CapturingTransport implements GeminiTransport {
  _CapturingTransport(this.respond);

  final String Function(GeminiRequest) respond;

  @override
  Future<String> send(GeminiRequest request) async => respond(request);
}
