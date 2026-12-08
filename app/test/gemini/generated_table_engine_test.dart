// The real differential engine walking a converted Gemini-written table
// (#160). Gemini wrote the table; plain Dart still picks every question and
// the outcome (T3), and whatever the table's evidence rows say, no answer set
// ends below the floor.
//
// The checks are properties of the converted table, not of the path the
// engine takes through it, so a change to the engine's question order does
// not break them.
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/gemini/generated_presentation.dart';

import '../fakes/fakes.dart';
import 'generated_table_test_support.dart';

const _service = 'opd';
const _label = LocalizedText(en: 'Label', si: '[si] Label', ta: '[ta] Label');

/// The band #161 passes as the floor: the not-covered card's in `content/`.
const _floor = UrgencyBand.seeDoctorToday;

final _sample = sampleContent();
final _screening = [
  for (final q in _sample.presentations.first.questions)
    if (q.askFirst) q,
];

/// The engine over the sample bundle plus the converted [reply], as #161
/// would build it: the reviewed screening questions passed in, and the floor
/// and service those of the not-covered card.
({TableDifferentialEngine engine, Presentation table}) _engineFor(
  Object? reply, {
  AppLanguage language = AppLanguage.en,
  UrgencyBand floor = _floor,
}) {
  final table = generatedPresentation(
    parseTable(reply, language: language),
    floor: floor,
    service: _service,
    screening: _screening,
    label: _label,
  );
  final content = ContentBundle(
    contentVersion: _sample.contentVersion,
    redFlags: _sample.redFlags,
    presentations: [..._sample.presentations, table],
    notCovered: NotCoveredContent(
      reviewedBy: _sample.notCovered.reviewedBy,
      band: floor,
      service: _service,
      warningSigns: _sample.notCovered.warningSigns,
    ),
    directory: _sample.directory,
  );
  return (engine: TableDifferentialEngine(content), table: table);
}

EngineStep _next(
  TableDifferentialEngine engine,
  Presentation table, {
  Map<String, String> answers = const {},
  Set<String> unsure = const {},
  int shown = 0,
}) => engine.next(
  EngineInput(
    presentationId: table.id,
    answers: answers,
    ageBand: AgeBand.age18To64,
    sex: Sex.female,
    questionsShown: shown,
    unsure: unsure,
  ),
);

/// One finished interview: the questions in the order asked, what was
/// answered, and how it ended.
typedef _Interview = ({
  List<String> asked,
  Map<String, String> answers,
  Set<String> unsure,
  EngineStep end,
});

/// Every interview the buttons allow: at each question, each of its answers
/// and "I am not sure".
List<_Interview> _interviews(
  TableDifferentialEngine engine,
  Presentation table,
) {
  final done = <_Interview>[];
  void go(List<String> asked, Map<String, String> answers, Set<String> unsure) {
    final step = _next(
      engine,
      table,
      answers: answers,
      unsure: unsure,
      shown: asked.length,
    );
    if (step is! AskQuestion) {
      done.add((asked: asked, answers: answers, unsure: unsure, end: step));
      return;
    }
    final question = table.question(step.questionId);
    expect(question, isNotNull, reason: 'asks a question of the table');
    expect(asked, isNot(contains(step.questionId)), reason: 'asks it once');
    final next = [...asked, step.questionId];
    for (final answer in question!.answers) {
      go(next, {...answers, step.questionId: answer.id}, unsure);
    }
    go(next, answers, {...unsure, step.questionId});
  }

  go(const [], const {}, const {});
  return done;
}

/// Every answer set the table allows, however it was reached: each question
/// left out, given any one of its answers, or marked unsure. This is what
/// extraction can fill from one sentence, as well as what the buttons give.
Iterable<({Map<String, String> answers, Set<String> unsure})> _answerSets(
  Presentation table,
) sync* {
  final questions = table.questions;
  final choice = List.filled(questions.length, 0);
  while (true) {
    yield (
      answers: {
        for (final (i, q) in questions.indexed)
          if (choice[i] >= 2) q.id: q.answers[choice[i] - 2].id,
      },
      unsure: {
        for (final (i, q) in questions.indexed)
          if (choice[i] == 1) q.id,
      },
    );
    // Count up: 0 is left out, 1 is unsure, 2 and above an answer.
    var i = 0;
    while (i < questions.length &&
        choice[i] == questions[i].answers.length + 1) {
      choice[i++] = 0;
    }
    if (i == questions.length) return;
    choice[i]++;
  }
}

/// Fails if [end] is below [floor]: an outcome in a less urgent band or on
/// another service. `NotCovered` is the not-covered card, whose band and
/// service the floor and service are.
void _expectNotBelow(EngineStep end, UrgencyBand floor, String reason) {
  switch (end) {
    case EngineOutcome(:final band, :final service, :final warningSigns):
      expect(band.index, lessThanOrEqualTo(floor.index), reason: reason);
      expect(service, _service, reason: reason);
      expect(warningSigns, isNotEmpty, reason: reason);
    case NotCovered():
      break;
    case AskQuestion():
      fail('Not an ending: $reason');
  }
}

String _describe(_Interview interview) => [
  interview.asked.join(' > '),
  '${interview.answers}',
  '${interview.unsure}',
  switch (interview.end) {
    EngineOutcome(
      :final band,
      :final service,
      :final capped,
      :final warningSigns,
      :final possibleCauseIds,
    ) =>
      'outcome ${band.json} $service capped=$capped '
          '${[for (final sign in warningSigns) sign.en]} $possibleCauseIds',
    NotCovered() => 'not covered',
    AskQuestion(:final questionId) => 'ask $questionId',
  },
].join(' | ');

void main() {
  final replies = <String, ({Object? reply, AppLanguage language})>{
    'the recorded English reply': (
      reply: englishReply(),
      language: AppLanguage.en,
    ),
    'the recorded Sinhala reply, its Hangul character put right': (
      reply: sinhalaReplyWithoutHangul(),
      language: AppLanguage.si,
    ),
    'a small table whose answers can rule out every cause': (
      reply: validTable(),
      language: AppLanguage.en,
    ),
  };

  for (final MapEntry(key: name, value: (:reply, :language))
      in replies.entries) {
    group(name, () {
      test('asks the screening questions first, in every interview', () {
        final (:engine, :table) = _engineFor(reply, language: language);
        final interviews = _interviews(engine, table);
        final screeningIds = [for (final q in _screening) q.id];

        expect(interviews, isNotEmpty);
        expect(screeningIds, isNotEmpty);
        for (final interview in interviews) {
          expect(
            interview.asked.take(screeningIds.length),
            screeningIds,
            reason: _describe(interview),
          );
        }
      });

      test('asks a screening question still open before anything else, '
          'whatever else is answered', () {
        final (:engine, :table) = _engineFor(reply, language: language);
        final screening = _screening.single;

        for (final (:answers, :unsure) in _answerSets(table)) {
          if (answers.containsKey(screening.id) ||
              unsure.contains(screening.id)) {
            continue;
          }
          final step = _next(engine, table, answers: answers, unsure: unsure);
          expect(
            step,
            isA<AskQuestion>().having(
              (s) => s.questionId,
              'questionId',
              screening.id,
            ),
            reason: '$answers $unsure',
          );
        }
      });

      test('no interview ends below the floor, wherever the floor is', () {
        for (final floor in UrgencyBand.values) {
          final (:engine, :table) = _engineFor(
            reply,
            language: language,
            floor: floor,
          );

          for (final interview in _interviews(engine, table)) {
            _expectNotBelow(
              interview.end,
              floor,
              'floor ${floor.json}: ${_describe(interview)}',
            );
          }
        }
      });

      test('no answer set ends below the floor: each question left out, '
          'answered any way or unsure, before the cap and past it', () {
        final (:engine, :table) = _engineFor(reply, language: language);
        var endings = 0;

        for (final (:answers, :unsure) in _answerSets(table)) {
          for (final shown in [0, table.questionCap, table.questionCap + 9]) {
            final step = _next(
              engine,
              table,
              answers: answers,
              unsure: unsure,
              shown: shown,
            );
            if (step is AskQuestion) continue;
            endings++;
            _expectNotBelow(step, _floor, '$answers $unsure shown $shown');
          }
        }
        expect(endings, greaterThan(0));
      });

      test('the same answers give the same questions and outcome twice '
          '(T4)', () {
        List<String> run() {
          final (:engine, :table) = _engineFor(reply, language: language);
          return [
            for (final interview in _interviews(engine, table))
              _describe(interview),
          ];
        }

        final first = run();

        expect(first, isNotEmpty);
        expect(run(), first);
      });
    });
  }

  group('the exercise question of the English reply', () {
    const exercise = '_gen_q_activity';
    const yes = '_gen_ans_act_yes';

    /// Every question answered: yes to [yesTo], no to the rest.
    Map<String, String> answered(Presentation table, Set<String> yesTo) => {
      for (final q in table.questions)
        q.id: yesTo.contains(q.id) ? q.answers.first.id : q.answers.last.id,
    };

    test('is in the converted table, and yes rules out the emergency '
        'cause', () {
      final (engine: _, :table) = _engineFor(englishReply());
      final row = table.evidence.singleWhere(
        (row) => row.when.containsKey(exercise),
      );

      expect(table.question(exercise)!.answers.first.id, yes);
      expect(row.when, {exercise: yes});
      expect(row.rulesOut, contains('_gen_dvt'));
      expect(table.differential('_gen_dvt')!.band, UrgencyBand.emergency);
      expect(table.differential('_gen_dvt')!.mustNotMiss, isTrue);
    });

    test('yes takes the outcome out of the emergency band, and the floor '
        'stops it there', () {
      final (:engine, :table) = _engineFor(englishReply());

      final withoutExercise = _next(
        engine,
        table,
        answers: answered(table, {}),
      );
      final afterExercise = _next(
        engine,
        table,
        answers: answered(table, {exercise}),
      );

      expect(
        withoutExercise,
        isA<EngineOutcome>().having(
          (o) => o.band,
          'band',
          UrgencyBand.emergency,
        ),
      );
      expect(
        afterExercise,
        isA<EngineOutcome>().having((o) => o.band, 'band', _floor),
      );
    });

    test('without the floor the same answers end below it; with it they '
        'do not', () {
      // Yes to exercise rules out the clot and the blocked artery; yes to
      // the shooting-pain question rules out the skin infection. What is
      // left Gemini banded see_doctor_soon and self_care.
      final yesTo = {exercise, '_gen_q_shooting'};
      final floored = _engineFor(englishReply());
      final unfloored = _engineFor(englishReply(), floor: UrgencyBand.selfCare);

      final withFloor = _next(
        floored.engine,
        floored.table,
        answers: answered(floored.table, yesTo),
      );
      final withoutFloor = _next(
        unfloored.engine,
        unfloored.table,
        answers: answered(unfloored.table, yesTo),
      );

      expect(
        withoutFloor,
        isA<EngineOutcome>().having(
          (o) => o.band,
          'band',
          UrgencyBand.seeDoctorSoon,
        ),
      );
      expect(
        withFloor,
        isA<EngineOutcome>().having((o) => o.band, 'band', _floor),
      );
    });

    test('no answer set with a yes to it ends below the floor, and without '
        'the floor some would', () {
      final floored = _engineFor(englishReply());
      final unfloored = _engineFor(englishReply(), floor: UrgencyBand.selfCare);
      var endings = 0;
      var belowWithoutFloor = 0;

      for (final (:answers, :unsure) in _answerSets(floored.table)) {
        if (answers[exercise] != yes) continue;
        final step = _next(
          floored.engine,
          floored.table,
          answers: answers,
          unsure: unsure,
        );
        if (step is! AskQuestion) {
          endings++;
          _expectNotBelow(step, _floor, '$answers $unsure');
        }
        final bare = _next(
          unfloored.engine,
          unfloored.table,
          answers: answers,
          unsure: unsure,
        );
        if (bare is EngineOutcome && bare.band.index > _floor.index) {
          belowWithoutFloor++;
        }
      }

      expect(endings, greaterThan(0));
      expect(belowWithoutFloor, greaterThan(0));
    });
  });

  test('when the answers rule out every cause the engine gives NotCovered: '
      'the not-covered card, whose band the floor is', () {
    final (:engine, :table) = _engineFor(validTable());

    final step = _next(
      engine,
      table,
      answers: {
        for (final q in table.questions) q.id: q.answers.first.id,
        _screening.single.id: 'no',
      },
    );

    expect(step, isA<NotCovered>());
  });

  test('the engine finds the converted table by its id, beside the reviewed '
      'ones', () {
    final (:engine, :table) = _engineFor(englishReply());

    expect(table.id, generatedPresentationId);
    expect(engine.content.presentation(table.id), same(table));
    expect(engine.content.presentations, hasLength(2));
    expect(_next(engine, table), isA<AskQuestion>());
  });
}
