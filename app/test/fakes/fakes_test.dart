import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'fakes.dart';

void main() {
  test('fakes satisfy the contracts', () async {
    final log = <String>[];
    final rule = sampleContent().redFlags.rules.first;
    final matcher = FakeRedFlagMatcher(textHits: {'bleeding': rule}, log: log);
    final extractor = FakeAnswerExtractor(
      result: const ExtractionResult(answers: {'q_days': '3_plus'}),
      log: log,
    );

    expect(
      matcher.matchText('some bleeding', ageBand: AgeBand.age18To64),
      rule,
    );
    final result = await extractor.extract(
      const ExtractionRequest(
        answer: TypedAnswer('three days'),
        language: AppLanguage.en,
        ageBand: AgeBand.age18To64,
        sex: Sex.female,
        questions: {
          'q_days': ['under_3', '3_plus'],
        },
        currentQuestionId: 'q_days',
      ),
    );
    expect(result.answers, {'q_days': '3_plus'});
    expect(log, ['matchText', 'extract']);

    final engine = FakeDifferentialEngine(const [
      AskQuestion('q_days'),
      EngineOutcome(
        band: UrgencyBand.selfCare,
        service: 'opd',
        warningSigns: [],
      ),
    ]);
    EngineStep step(int shown, Map<String, String> answers) => engine.next(
      EngineInput(
        presentationId: 'sample_fever',
        answers: answers,
        ageBand: AgeBand.age18To64,
        sex: Sex.male,
        questionsShown: shown,
      ),
    );
    expect(step(0, {}), isA<AskQuestion>());
    expect(step(1, {'q_days': 'under_3'}), isA<EngineOutcome>());

    final cards = FakeCardBuilder();
    expect(cards.emergency(rule).reason, rule.reason);
    expect(cards.notCovered().notCovered, isTrue);

    final auth = FakeAuthService();
    addTearDown(auth.dispose);
    final verification = await auth.startPhoneSignIn('+94770000000');
    await expectLater(
      auth.confirmPhoneCode(verification, '000000'),
      throwsStateError,
    );
    await auth.confirmPhoneCode(verification, '123456');
    expect(auth.currentUser, isNotNull);

    final profiles = InMemoryProfileStore();
    await profiles.save(
      const Profile(name: 'Test', birthYear: 1984, sex: Sex.female),
    );
    expect((await profiles.load())!.birthYear, 1984);

    final sessions = InMemorySessionStore();
    await sessions.save(
      AssessmentSession(id: 'a', startedAt: DateTime(2026, 12, 1)),
    );
    await sessions.save(
      AssessmentSession(id: 'b', startedAt: DateTime(2026, 12, 2)),
    );
    expect((await sessions.list()).map((s) => s.id), ['b', 'a']);

    final languages = InMemoryLanguageStore();
    await languages.save(AppLanguage.ta);
    expect(await languages.load(), AppLanguage.ta);
  });
}
