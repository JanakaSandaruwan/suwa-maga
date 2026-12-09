/// Small made-up tables for the tests of `GeneratedTableEvaluator`, a way to
/// run them, and the recorded table. Test text only, not clinical content.
library;

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/generated_presentation.dart';
import 'package:suwa_maga/generated/generated_table_evaluator.dart';

import '../gemini/generated_table_test_support.dart';

const emergency = UrgencyBand.emergency;
const today = UrgencyBand.seeDoctorToday;
const soon = UrgencyBand.seeDoctorSoon;
const care = UrgencyBand.selfCare;

/// One word in all three languages, as a converted table has it.
LocalizedText text(String en) => LocalizedText(en: en, si: en, ta: en);

/// A cause. Its one warning sign is `Sign <id>` unless [signs] is given.
Differential cause(
  String id,
  UrgencyBand band, {
  bool mustNotMiss = false,
  List<String>? signs,
  String service = 'opd',
  String? test,
  Set<AgeBand> ageBands = const {},
  Set<Sex> sexes = const {},
}) => Differential(
  id: id,
  label: text('Label $id'),
  band: band,
  service: service,
  mustNotMiss: mustNotMiss,
  likelyTest: test == null ? null : text(test),
  warningSigns: [
    for (final s in signs ?? ['Sign $id']) text(s),
  ],
  ageBands: ageBands,
  sexes: sexes,
);

/// A question the table wrote, answered `yes` or `no` unless [answers] is
/// given.
Question question(String id, {List<String> answers = const ['yes', 'no']}) =>
    Question(
      id: id,
      text: text('Question $id?'),
      label: text('Short $id'),
      answers: [
        for (final a in answers) AnswerOption(id: a, label: text('Answer $a')),
      ],
    );

/// A screening question: `ask_first`, as the reviewed ones are.
Question screening(
  String id, {
  List<String> answers = const ['yes', 'no'],
  Map<String, String> askIf = const {},
}) => Question(
  id: id,
  text: text('Screening $id?'),
  label: text('Short $id'),
  answers: [
    for (final a in answers) AnswerOption(id: a, label: text('Answer $a')),
  ],
  askFirst: true,
  askIf: askIf,
);

/// An evidence row on one answer, the only kind a converted table has.
Evidence row(
  String question,
  String answer, {
  List<String> supports = const [],
  List<String> rulesOut = const [],
}) =>
    Evidence(when: {question: answer}, supports: supports, rulesOut: rulesOut);

/// An evidence row on several answers, or on none. The contract allows it;
/// `generatedPresentation` never writes one.
Evidence rowWhen(
  Map<String, String> when, {
  List<String> supports = const [],
  List<String> rulesOut = const [],
}) => Evidence(when: when, supports: supports, rulesOut: rulesOut);

/// A table. Its question cap is 1 unless [cap] is given: the evaluator has no
/// cap, so a low one must change nothing.
Presentation table({
  String id = 'made_up',
  required List<Differential> causes,
  required List<Question> questions,
  List<Evidence> evidence = const [],
  int cap = 1,
}) => Presentation(
  id: id,
  reviewedBy: 'Nobody: a made-up table for a test',
  label: text('Made-up table'),
  hint: text('Made-up table'),
  questionCap: cap,
  differentials: causes,
  questions: questions,
  evidence: evidence,
);

EngineInput input(
  Presentation table, {
  Map<String, String> answers = const {},
  Set<String> unsure = const {},
  int shown = 0,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
}) => EngineInput(
  presentationId: table.id,
  answers: answers,
  ageBand: ageBand,
  sex: sex,
  questionsShown: shown,
  unsure: unsure,
);

/// One step of the evaluator on [table], for an adult woman and with the
/// least urgent floor unless told otherwise.
EngineStep step(
  Presentation table, {
  UrgencyBand floor = care,
  Map<String, String> answers = const {},
  Set<String> unsure = const {},
  int shown = 0,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
}) => GeneratedTableEvaluator(table, floor: floor).next(
  input(
    table,
    answers: answers,
    unsure: unsure,
    shown: shown,
    ageBand: ageBand,
    sex: sex,
  ),
);

/// The outcome of [step], or fails when a question is still to ask.
EngineOutcome outcome(
  Presentation table, {
  UrgencyBand floor = care,
  Map<String, String> answers = const {},
  Set<String> unsure = const {},
  int shown = 0,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
}) => outcomeOf(
  step(
    table,
    floor: floor,
    answers: answers,
    unsure: unsure,
    shown: shown,
    ageBand: ageBand,
    sex: sex,
  ),
);

/// The question id asked, or fails.
String asked(EngineStep s) => switch (s) {
  AskQuestion(:final questionId) => questionId,
  _ => throw StateError('Expected a question, got ${describeStep(s)}'),
};

/// The outcome, or fails.
EngineOutcome outcomeOf(EngineStep s) => switch (s) {
  final EngineOutcome o => o,
  _ => throw StateError('Expected an outcome, got ${describeStep(s)}'),
};

/// The English text of [texts], for readable expectations.
List<String> en(Iterable<LocalizedText> texts) => [for (final t in texts) t.en];

/// The warning signs of [o], in order.
List<String> signs(EngineOutcome o) => en(o.warningSigns);

String _all(LocalizedText? t) => t == null ? '-' : '${t.en}|${t.si}|${t.ta}';

/// Everything a step says, as text, so two steps can be compared (T4).
String describeStep(EngineStep s) => switch (s) {
  AskQuestion(:final questionId) => 'ask $questionId',
  NotCovered() => 'not covered',
  EngineOutcome() =>
    'outcome ${s.band.json} ${s.service} test=${_all(s.likelyTest)} '
        'signs=${s.warningSigns.map(_all)} names=${s.possibleCauseIds} '
        'capped=${s.capped}',
};

/// A button interview: what was asked, in order, and how it ended.
class Interview {
  Interview(this.asked, this.answers, this.unsure, this.outcome);

  /// The question ids, in the order they were asked.
  final List<String> asked;
  final Map<String, String> answers;
  final Set<String> unsure;
  final EngineOutcome outcome;
}

/// Runs a button interview on [table]: each question asked gets the answer
/// [answer] gives for it, or "I am not sure" when that is null, until the
/// outcome. Every answer "No" unless [answer] is given.
///
/// Fails when a question is asked a second time or is not in the table, or
/// when [answer] gives an answer the question does not have. Counts every
/// screen as shown, as the flow does.
Interview interview(
  Presentation table, {
  UrgencyBand floor = care,
  String? Function(Question question)? answer,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
}) {
  final evaluator = GeneratedTableEvaluator(table, floor: floor);
  final askedIds = <String>[];
  final answers = <String, String>{};
  final unsure = <String>{};
  while (true) {
    final next = evaluator.next(
      input(
        table,
        answers: answers,
        unsure: unsure,
        shown: askedIds.length,
        ageBand: ageBand,
        sex: sex,
      ),
    );
    if (next is! AskQuestion) {
      return Interview(askedIds, answers, unsure, outcomeOf(next));
    }
    final id = next.questionId;
    final question = table.question(id);
    if (question == null) throw StateError('Asked $id, not in the table');
    if (askedIds.contains(id)) {
      throw StateError('Asked $id twice, after $askedIds');
    }
    askedIds.add(id);
    final given = answer == null ? 'no' : answer(question);
    if (given == null) {
      unsure.add(id);
    } else if (question.answer(given) == null) {
      throw StateError('$id has no answer $given');
    } else {
      answers[id] = given;
    }
  }
}

/// Every way to leave each of [questions] unanswered, answer it, or say "I am
/// not sure": the answers and the unsure set of each.
Iterable<(Map<String, String>, Set<String>)> everyState(
  List<Question> questions,
) sync* {
  if (questions.isEmpty) {
    yield (const {}, const {});
    return;
  }
  final first = questions.first;
  for (final (answers, unsure) in everyState(questions.sublist(1))) {
    yield (answers, unsure);
    yield (answers, {first.id, ...unsure});
    for (final a in first.answers) {
      yield ({first.id: a.id, ...answers}, unsure);
    }
  }
}

/// The reply Gemini gave for "leg pain" in English, recorded before any of
/// this code was written (`test/gemini/fixtures/probe_leg_pain_english.json`),
/// parsed and converted as the app converts it: with the least urgent band as
/// the conversion floor, so every cause keeps the band Gemini wrote. No
/// screening question.
///
/// Its causes, in table order: `dvt` (emergency, must-not-miss), `cellulitis`
/// (see a doctor today, must-not-miss), `sciatica` (see a doctor soon),
/// `muscle_strain` (self-care), `peripheral_artery_disease` (see a doctor
/// soon, must-not-miss), `joint_injury` (self-care).
///
/// Its six questions are yes or no, and each has one row, on "yes":
///
/// | Question | supports | rules out |
/// | --- | --- | --- |
/// | `q_breathing` | dvt | muscle_strain, joint_injury |
/// | `q_fever` | cellulitis | muscle_strain, peripheral_artery_disease |
/// | `q_swelling` | dvt, cellulitis | |
/// | `q_activity` | muscle_strain, joint_injury | dvt, peripheral_artery_disease |
/// | `q_walking_pain` | peripheral_artery_disease | muscle_strain |
/// | `q_shooting` | sciatica | cellulitis |
Presentation recordedTable() => generatedPresentation(
  parseTable(englishReply()),
  floor: care,
  service: 'opd',
  screening: const [],
  label: text('Something else'),
);

/// The id a cause, question or answer of the recorded table has after the
/// conversion.
String gen(String id) => '$generatedIdPrefix$id';

/// The recorded table's question ids, in table order, without the prefix.
const recordedQuestions = [
  'q_breathing',
  'q_fever',
  'q_swelling',
  'q_activity',
  'q_walking_pain',
  'q_shooting',
];

/// The id of the recorded table's "yes" (or "no") answer to [question]. The
/// answer ids differ by question in that reply (`ans_breath_yes`, …), so this
/// finds it by position: the first answer is the yes.
String recordedAnswer(
  Presentation table,
  String question, {
  required bool yes,
}) => table.question(gen(question))!.answers[yes ? 0 : 1].id;

/// The answers of the recorded table for one yes-or-no pattern: yes to the
/// questions in [yes], no to the rest.
Map<String, String> recordedAnswers(Presentation table, Set<String> yes) => {
  for (final q in recordedQuestions)
    gen(q): recordedAnswer(table, q, yes: yes.contains(q)),
};

/// Ids without the conversion's prefix, for readable expectations.
List<String> bare(Iterable<String> ids) => [
  for (final id in ids) id.replaceFirst(generatedIdPrefix, ''),
];

/// Every subset of [items].
Iterable<Set<T>> subsets<T>(List<T> items) sync* {
  for (var mask = 0; mask < 1 << items.length; mask++) {
    yield {
      for (final (i, item) in items.indexed)
        if (mask & (1 << i) != 0) item,
    };
  }
}
