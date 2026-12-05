import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga_eval/scenarios.dart';

import 'support.dart';

void main() {
  final content = sampleContent();

  List<Scenario> parse(String yaml) => parseScenarios(
    yaml,
    content,
    file: 'test.yaml',
    readAudio: (path) => [1, 2, 3],
  );

  test('reads the extraction list and skips files without one', () {
    final scenarios = loadScenarios(sampleScenarios, content);

    expect([for (final s in scenarios) s.id], [
      'days_english',
      'days_and_rash_romanised',
      'days_code_mixed_home_screen',
      'unrelated_native',
    ]);
  });

  test('builds the request the app would send', () {
    final scenario = loadScenarios(sampleScenarios, content)[1];
    final request = scenario.request;

    expect((request.answer as TypedAnswer).text, 'dawas thunak, kakul wala bibili');
    expect(request.language, AppLanguage.si);
    expect(request.ageBand, AgeBand.age18To64);
    expect(request.sex, Sex.male);
    expect(request.currentQuestionId, 'q_days');
    expect(request.questions, {
      'q_screen_bleeding': ['yes', 'no'],
      'q_days': ['under_3', '3_plus'],
      'q_rash': ['yes', 'no'],
    });
    expect(scenario.expectedAnswers, {'q_days': '3_plus', 'q_rash': 'yes'});
    expect(scenario.expectedUncertain, isNull);
    expect(scenario.expectNothingMatched, isNull);
  });

  test('tags the script, several answers, the language and its own tags', () {
    final tags = {
      for (final s in loadScenarios(sampleScenarios, content)) s.id: s.tags,
    };

    expect(tags['days_english'], {'english', 'lang_en'});
    expect(tags['days_and_rash_romanised'], {'romanised', 'multi', 'lang_si'});
    expect(tags['days_code_mixed_home_screen'], {
      'code_mixed',
      'lang_si',
      'home',
    });
    expect(tags['unrelated_native'], {'native', 'lang_ta'});
  });

  test('reads a spoken scenario', () {
    final scenario = parse('''
extraction:
  - id: spoken
    language: si
    age_band: under_5
    sex: female
    audio: clip.m4a
    mime_type: audio/mp4
    expect:
      answers: {q_days: under_3}
''').single;

    final answer = scenario.request.answer as SpokenAnswer;
    expect(answer.audio, [1, 2, 3]);
    expect(answer.mimeType, 'audio/mp4');
    expect(scenario.tags, contains('spoken'));
  });

  group('rejects', () {
    String scenario(String extra, {String expectation = 'answers: {}'}) =>
        '''
extraction:
  - id: bad
    language: en
    age_band: 18_to_64
    sex: female
    text: "two days"
$extra
    expect:
      $expectation
''';

    for (final MapEntry(key: name, value: yaml) in {
      'an unknown presentation': scenario('    presentation: nope'),
      'a current question outside the bank': scenario(
        '    current_question: q_nope',
      ),
      'an unknown expected question': scenario(
        '',
        expectation: 'answers: {q_nope: "yes"}',
      ),
      'an answer that is not the question\'s': scenario(
        '',
        expectation: 'answers: {q_days: "yes"}',
      ),
      'an unknown uncertain question': scenario(
        '',
        expectation: 'uncertain: [q_nope]',
      ),
      'both text and audio': scenario('    audio: clip.m4a'),
      'an unknown language': scenario(
        '',
      ).replaceFirst('language: en', 'language: fr'),
    }.entries) {
      test(name, () {
        expect(() => parse(yaml), throwsA(isA<ScenarioException>()));
      });
    }
  });

  test('scriptTag', () {
    expect(scriptTag(null, AppLanguage.si), 'spoken');
    expect(scriptTag('fever', AppLanguage.en), 'english');
    expect(scriptTag('una', AppLanguage.si), 'romanised');
    expect(scriptTag('kaichal', AppLanguage.ta), 'romanised');
    expect(scriptTag('උණ', AppLanguage.si), 'native');
    expect(scriptTag('காய்ச்சல்', AppLanguage.ta), 'native');
    expect(scriptTag('උණ 3 days', AppLanguage.si), 'code_mixed');
  });
}
