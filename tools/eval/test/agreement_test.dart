import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/gemini/gemini_answer_extractor.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga_eval/agreement.dart';
import 'package:suwa_maga_eval/scenarios.dart';

import 'support.dart';

/// Answers each scenario from a table keyed by the typed text.
class _ScriptedTransport implements GeminiTransport {
  _ScriptedTransport(this.responses);

  final Map<String, Object> responses;
  final List<GeminiRequest> sent = [];

  @override
  Future<String> send(GeminiRequest request) async {
    sent.add(request);
    final response = responses[(request.answer as GeminiText).text]!;
    if (response is Exception) throw response;
    return jsonEncode(response);
  }
}

Map<String, Object?> _response(
  Map<String, String> answers, {
  List<String> uncertain = const [],
  bool nothingMatched = false,
}) => {
  'answers': answers,
  'uncertain': uncertain,
  'nothing_matched': nothingMatched,
};

void main() {
  final content = sampleContent();
  final scenarios = loadScenarios(sampleScenarios, content);

  Future<List<Outcome>> run(Map<String, Object> responses) => evaluate(
    scenarios,
    GeminiAnswerExtractor(
      content: content,
      transport: _ScriptedTransport(responses),
    ),
  );

  test('sends every scenario through the app\'s extractor', () async {
    final transport = _ScriptedTransport({
      'two days': _response({'q_days': 'under_3'}),
      'dawas thunak, kakul wala bibili': _response({'q_days': '3_plus'}),
      'උණ deka': _response({'q_days': 'under_3'}),
      'கால் வலி': _response({}, nothingMatched: true),
    });

    await evaluate(
      scenarios,
      GeminiAnswerExtractor(content: content, transport: transport),
    );

    expect(transport.sent, hasLength(4));
    expect(
      transport.sent.first.systemInstruction,
      content.model!.prompt,
      reason: 'the app\'s prompt from content/model',
    );
  });

  test('scores question and answer agreement per scenario', () async {
    final outcomes = await run({
      // Agrees.
      'two days': _response({'q_days': 'under_3'}),
      // Right questions, one wrong value.
      'dawas thunak, kakul wala bibili': _response({
        'q_days': 'under_3',
        'q_rash': 'yes',
      }),
      // Right answer plus one the patient never gave.
      'උණ deka': _response({
        'q_days': 'under_3',
        'q_screen_bleeding': 'no',
      }),
      // The call fails.
      'கால் வலி': Exception('quota'),
    });
    final byId = {for (final o in outcomes) o.scenario.id: o};

    expect(byId['days_english']!.questionsAgree, isTrue);
    expect(byId['days_english']!.answersAgree, isTrue);

    final wrong = byId['days_and_rash_romanised']!;
    expect(wrong.questionsAgree, isTrue);
    expect(wrong.answersAgree, isFalse);
    expect((wrong.missed, wrong.wrong, wrong.extra), (0, 1, 0));

    final extra = byId['days_code_mixed_home_screen']!;
    expect(extra.questionsAgree, isFalse);
    expect(extra.answersAgree, isFalse);
    expect((extra.missed, extra.wrong, extra.extra), (0, 0, 1));

    final failed = byId['unrelated_native']!;
    expect(failed.error, isA<Exception>());
    expect(failed.questionsAgree, isFalse);
    expect(failed.answersAgree, isFalse);
  });

  test('checks uncertain and nothing_matched where the scenario gives '
      'them', () async {
    final outcomes = await run({
      'two days': _response({'q_days': 'under_3'}),
      'dawas thunak, kakul wala bibili': _response({
        'q_days': '3_plus',
        'q_rash': 'yes',
      }),
      'උණ deka': _response({'q_days': 'under_3'}, uncertain: ['q_rash']),
      // Same answers (none), but not nothing_matched as the scenario expects.
      'கால் வலி': _response({}, uncertain: ['q_days']),
    });
    final byId = {for (final o in outcomes) o.scenario.id: o};

    expect(byId['days_and_rash_romanised']!.answersAgree, isTrue);
    expect(byId['days_code_mixed_home_screen']!.questionsAgree, isTrue);
    expect(byId['days_code_mixed_home_screen']!.answersAgree, isFalse);
    expect(byId['unrelated_native']!.answersAgree, isFalse);
  });

  test('tallies everything, then each tag', () async {
    final outcomes = await run({
      'two days': _response({'q_days': 'under_3'}),
      'dawas thunak, kakul wala bibili': _response({'q_days': '3_plus'}),
      'උණ deka': _response({'q_days': 'under_3'}),
      'கால் வலி': _response({}, nothingMatched: true),
    });
    final byName = {for (final t in tallies(outcomes)) t.name: t};

    expect(byName['all']!.count, 4);
    expect(byName['all']!.answersAgree, 3);
    expect(byName['romanised']!.count, 1);
    expect(byName['romanised']!.answersAgree, 0);
    expect(byName['romanised']!.missed, 1);
    expect(byName['multi']!.count, 1);
    expect(byName['code_mixed']!.answersAgree, 1);
    expect(byName['native']!.answersAgree, 1);
  });

  test('the report lists rates and each disagreement by id', () async {
    final outcomes = await run({
      'two days': _response({'q_days': 'under_3'}),
      'dawas thunak, kakul wala bibili': _response({'q_days': '3_plus'}),
      'උණ deka': _response({'q_days': 'under_3'}),
      'கால் வலி': _response({}, nothingMatched: true),
    });

    final text = report(
      outcomes,
      model: 'gemini-test',
      location: 'asia-south1',
      modelVersion: content.model!.version,
    );

    expect(text, contains('gemini-test in asia-south1'));
    expect(text, contains('75.0%'));
    expect(text, contains('- days_and_rash_romanised'));
    expect(text, isNot(contains('- days_english')));
    expect(text, isNot(contains('kakul')), reason: 'no patient text');
  });
}
