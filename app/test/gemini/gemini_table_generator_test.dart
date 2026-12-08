// The table generator (#160): one call through the transport, a time limit,
// and a typed exception on a failed, late, empty or rejected reply. Since
// #174 a reply the check rejects is asked for once more, so those cases make
// two calls; a failed, late, empty or not-covered one still makes one.
// Every test uses a fake transport: nothing here calls Gemini.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/gemini_table_generator.dart';
import 'package:suwa_maga/gemini/generated_table.dart';
import 'package:suwa_maga/gemini/generated_table_exception.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/gemini/table_banned_terms.dart';
import 'package:suwa_maga/gemini/table_request.dart';

import 'gemini_test_support.dart';
import 'generated_table_test_support.dart';

const _problem = 'I have leg pain';

TableRequest _request({
  String problem = _problem,
  AppLanguage language = AppLanguage.en,
}) => TableRequest(
  problem: problem,
  language: language,
  ageBand: AgeBand.age18To64,
  sex: Sex.female,
);

/// Answers when the test completes [reply], and counts the calls.
class _SlowTransport implements GeminiTransport {
  final reply = Completer<String>();
  var calls = 0;

  @override
  Future<String> send(GeminiRequest request) {
    calls++;
    return reply.future;
  }
}

void main() {
  late FakeTransport transport;

  GeminiTableGenerator generator({
    GeminiTransport? over,
    TableBannedTerms? banned,
    TableBannedTerms? bannedOnCard,
    Duration timeLimit = GeminiTableGenerator.defaultTimeLimit,
  }) => GeminiTableGenerator(
    content: contentWithModel(),
    transport: over ?? transport,
    banned: banned ?? noBannedTerms(),
    bannedOnCard: bannedOnCard,
    timeLimit: timeLimit,
  );

  Matcher fault(GeneratedTableFault fault) => throwsA(
    isA<GeneratedTableException>().having((e) => e.fault, 'fault', fault),
  );

  setUp(() => transport = FakeTransport());

  test('is a TableGenerator', () {
    expect(generator(), isA<TableGenerator>());
  });

  test('sends the builder\'s table request once and returns the checked '
      'table', () async {
    transport.response = englishReply();

    final table = await generator().generate(_request());

    expect(transport.sent, hasLength(1));
    expect(
      jsonEncode(transport.sent.single.toJson()),
      jsonEncode(
        RequestBuilder(contentWithModel()).buildTable(_request()).toJson(),
      ),
    );
    expect(table, isA<GeneratedTable>());
    expect(table.language, AppLanguage.en);
    expect(table.causes.map((c) => c.id), contains('dvt'));
    expect(table.questions, hasLength(6));
  });

  test('checks the reply in the language of the request', () async {
    transport.response = sinhalaReplyRepaired();

    final table = await generator().generate(
      _request(language: AppLanguage.si),
    );

    expect(table.language, AppLanguage.si);
    await expectLater(
      generator().generate(_request(language: AppLanguage.ta)),
      fault(GeneratedTableFault.wrongScript),
    );
  });

  test('the time limit is 30 seconds unless told otherwise', () {
    expect(GeminiTableGenerator.defaultTimeLimit, const Duration(seconds: 30));
    expect(generator().timeLimit, const Duration(seconds: 30));
  });

  // Named "after one call and no retry" until #174. That is still so for a
  // failed, late, empty or not-covered reply; a reply the check rejects is
  // now asked for once more, and the same reply twice gives the same fault.
  group('gives the typed exception,', () {
    test('when the call fails, without the error\'s own words', () async {
      transport.error = Exception('network down for kamala');

      await expectLater(
        generator().generate(_request()),
        throwsA(
          isA<GeneratedTableException>()
              .having((e) => e.fault, 'fault', GeneratedTableFault.callFailed)
              .having((e) => e.message, 'message', isNot(contains('kamala'))),
        ),
      );
      expect(transport.sent, hasLength(1));
    });

    test('when the call fails with an Error, not an Exception', () async {
      transport.error = StateError('the SDK was not started');

      await expectLater(
        generator().generate(_request()),
        fault(GeneratedTableFault.callFailed),
      );
      expect(transport.sent, hasLength(1));
    });

    test('when the reply is late, and drops it when it comes', () async {
      final slow = _SlowTransport();
      final impatient = generator(
        over: slow,
        timeLimit: const Duration(milliseconds: 20),
      );

      await expectLater(
        impatient.generate(_request()),
        fault(GeneratedTableFault.timedOut),
      );
      expect(slow.calls, 1);

      // The late reply is a good table, and is still not used.
      slow.reply.complete(englishReply());
      await pumpEventQueue();
      expect(slow.calls, 1);
    });

    test('when the call fails after the time limit, without an unhandled '
        'error', () async {
      final slow = _SlowTransport();
      final impatient = generator(
        over: slow,
        timeLimit: const Duration(milliseconds: 20),
      );

      await expectLater(
        impatient.generate(_request()),
        fault(GeneratedTableFault.timedOut),
      );
      slow.reply.completeError(Exception('too late'));
      await pumpEventQueue();

      expect(slow.calls, 1);
    });

    test('when the reply is empty', () async {
      for (final reply in ['', '  \n']) {
        transport = FakeTransport(response: reply);

        await expectLater(
          generator().generate(_request()),
          fault(GeneratedTableFault.emptyReply),
        );
        expect(transport.sent, hasLength(1));
      }
    });

    test('when the reply is not a table', () async {
      transport.response = 'Sorry, I cannot help with that.';

      await expectLater(
        generator().generate(_request()),
        fault(GeneratedTableFault.malformed),
      );
      expect(transport.sent, hasLength(2));
    });

    test('when Gemini answers that it cannot write a table', () async {
      transport.response = jsonEncode({
        'covered': false,
        'causes': <Object?>[],
        'questions': <Object?>[],
        'evidence': <Object?>[],
      });

      await expectLater(
        generator().generate(_request(problem: 'what is the time?')),
        fault(GeneratedTableFault.notCovered),
      );
      expect(transport.sent, hasLength(1));
    });

    test(
      'when the reply fails a check: the Sinhala reply as recorded',
      () async {
        transport.response = sinhalaReply();

        await expectLater(
          generator().generate(_request(language: AppLanguage.si)),
          fault(GeneratedTableFault.wrongScript),
        );
        expect(transport.sent, hasLength(2));
      },
    );

    test('when the reply holds a banned term', () async {
      transport.response = englishReply();

      await expectLater(
        generator(banned: TableBannedTerms(terms: ['swelling']))
            .generate(_request()),
        fault(GeneratedTableFault.bannedTerm),
      );
      expect(transport.sent, hasLength(2));
    });

    test('when a warning sign holds a term banned on the card', () async {
      transport.response = englishReply();

      // "Fever" is in a question, which the card list does not scan, and in
      // a warning sign, which it does.
      await expectLater(
        generator(bannedOnCard: TableBannedTerms(terms: ['fever']))
            .generate(_request()),
        throwsA(
          isA<GeneratedTableException>()
              .having((e) => e.fault, 'fault', GeneratedTableFault.bannedTerm)
              .having(
                (e) => e.message,
                'message',
                contains('causes[1].warning_signs[2]'),
              ),
        ),
      );
      expect(transport.sent, hasLength(2));
    });
  });

  test('makes no call at all when the problem text is blank', () async {
    for (final problem in ['', '   ', '\n']) {
      await expectLater(
        generator().generate(_request(problem: problem)),
        fault(GeneratedTableFault.blankProblem),
      );
    }
    expect(transport.sent, isEmpty);
  });

  test(
    'a second request is a second call: nothing is kept between them',
    () async {
      transport.response = englishReply();
      final one = generator();

      await one.generate(_request());
      await one.generate(_request());

      expect(transport.sent, hasLength(2));
    },
  );
}
