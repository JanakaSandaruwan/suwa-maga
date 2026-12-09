// `GeneratedTableEvaluator` against its class doc, over every state of many
// small tables (#197, points 1 to 6). The tests ask that the evaluator gives
// the step `_Said` below gives, in every state: each question unanswered,
// answered each way, or "I am not sure".
//
// What `_Said` is: a second writing of the same rules, by the same agent
// that wrote the evaluator and its class doc. It follows the class doc
// sentence by sentence, and the class doc follows the code, so it has the
// evaluator's parts in the evaluator's order. Two parts only are written
// another way: `ranked`, which takes the best cause again and again where
// the evaluator sorts, and the test in `oneRowIsEnough` of whether two rows
// give one question two answers.
//
// So this catches a slip in the evaluator's code, and a later change to it
// that the class doc does not have. It cannot catch a rule that both read
// wrongly: the doc comment of `_Said` lists the readings the two share. The
// guard against those is the other test files of this folder, which check
// the rules one at a time with the expected result written out by hand
// from a table's rows. This file is the net under them: it finds a state
// where two rules meet in a way nobody wrote a case for.
//
// Made-up tables, not clinical content. The tables are made with a fixed
// seed, so every run checks the same ones on one Dart release, and each
// sweep asks that its tables still reach the hard cases it is there for.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/generated/generated_table_evaluator.dart';

import 'evaluator_tables.dart';

/// What the class doc of `GeneratedTableEvaluator` says happens for [table],
/// one patient and one set of answers.
///
/// Readings it shares with the evaluator, so that a sweep cannot tell
/// whether one is wrong. The review of PR #199 checked each against #169,
/// #180 and #188 and found none wrong:
///
/// - two rows on the same answers count as two (#198; no table of a sweep
///   has that shape);
/// - whether two rows could hold together is decided pair by pair on their
///   `when`, with no look at the bank, the answers held or `unsure`;
/// - a supported emergency-band cause with too few rows counts as "see a
///   doctor today" for the band;
/// - a must-not-miss cause that one row supports and another speaks against
///   is named and counts for the band;
/// - any row that holds speaks against the causes in its `rules_out`,
///   whether or not they apply to the patient.
///
/// Limits: the screening questions of [table] must have no `ask_if` (the
/// gates are checked against the reviewed engine in
/// `evaluator_questions_test.dart`). The sweeps keep to one age band and
/// build no row outside the bank.
class _Said {
  _Said(
    this.table, {
    required Map<String, String> answers,
    required this.unsure,
    required AgeBand ageBand,
    required Sex sex,
  }) {
    // "What counts as an answer. Only an answer in the table's bank, to a
    // question not in `unsure`."
    for (final q in table.questions) {
      final given = answers[q.id];
      if (given == null || unsure.contains(q.id)) continue;
      if (q.answers.any((option) => option.id == given)) counted[q.id] = given;
    }
    // "A row holds when every pair in its `when` is among the answers."
    holding = [
      for (final row in table.evidence)
        if (row.when.entries.every((pair) => counted[pair.key] == pair.value))
          row,
    ];
    // "Who the causes apply to."
    final applying = [
      for (final d in table.differentials)
        if ((d.ageBands.isEmpty || d.ageBands.contains(ageBand)) &&
            (d.sexes.isEmpty || d.sexes.contains(sex)))
          d,
    ];
    // "Each row that holds ... rules out each cause in its `rules_out`,
    // except a cause whose band is emergency or that is must-not-miss."
    spokenAgainst = {for (final row in holding) ...row.rulesOut};
    possible = [
      for (final d in applying)
        if (d.band == UrgencyBand.emergency ||
            d.mustNotMiss ||
            !spokenAgainst.contains(d.id))
          d,
    ];
  }

  final Presentation table;
  final Set<String> unsure;
  final Map<String, String> counted = {};
  late final List<Evidence> holding;
  late final Set<String> spokenAgainst;

  /// In table order.
  late final List<Differential> possible;

  /// "Each row that holds gives each cause in its `supports` one count."
  int rows(Differential d) =>
      holding.where((row) => row.supports.contains(d.id)).length;

  /// "One row that holds is enough only when no two of the cause's
  /// supporting rows could hold together." "The supporting rows are counted
  /// over the whole table." "Two rows could hold together when no question
  /// is given two answers between them."
  bool oneRowIsEnough(Differential d) {
    final supporting = [
      for (final row in table.evidence)
        if (row.supports.contains(d.id)) row,
    ];
    for (var i = 0; i < supporting.length; i++) {
      for (var j = i + 1; j < supporting.length; j++) {
        final a = supporting[i].when;
        final b = supporting[j].when;
        final twoAnswers = a.keys.any(
          (question) => b.containsKey(question) && b[question] != a[question],
        );
        if (!twoAnswers) return false;
      }
    }
    return true;
  }

  /// "An emergency-band cause gives it when two or more of its supporting
  /// rows hold", or one when that is enough.
  bool get emergency => possible.any(
    (d) =>
        d.band == UrgencyBand.emergency &&
        (rows(d) >= 2 || (rows(d) == 1 && oneRowIsEnough(d))),
  );

  /// "Emergency when the entry above gives it. Otherwise the most urgent
  /// among [floor], the bands of the supported possible causes that are not
  /// in the emergency band, and 'see a doctor today' for a supported
  /// emergency-band cause with too few rows."
  UrgencyBand band(UrgencyBand floor) {
    if (emergency) return UrgencyBand.emergency;
    var band = floor;
    for (final d in possible) {
      if (rows(d) == 0) continue;
      final counts = d.band == UrgencyBand.emergency
          ? UrgencyBand.seeDoctorToday
          : d.band;
      if (counts.index < band.index) band = counts;
    }
    return band;
  }

  /// "The order of the possible causes: most supporting rows first, then the
  /// more urgent band, then table order."
  late final List<Differential> ranked = () {
    final left = [...possible];
    final ordered = <Differential>[];
    while (left.isNotEmpty) {
      var best = left.first;
      for (final d in left.skip(1)) {
        final more = rows(d) > rows(best);
        final sameAndMoreUrgent =
            rows(d) == rows(best) && d.band.index < best.band.index;
        // `left` is in table order, so on a tie the earlier one stays.
        if (more || sameAndMoreUrgent) best = d;
      }
      ordered.add(best);
      left.remove(best);
    }
    return ordered;
  }();

  /// The names of before #188: "the first three of all the possible causes
  /// in the order above, and none when fewer than two are possible", and
  /// none when no possible cause was supported.
  List<String> get namesBefore188 {
    if (!possible.any((d) => rows(d) > 0) || ranked.length < 2) return [];
    return [for (final d in ranked.take(3)) d.id];
  }

  /// "First the possible causes an answer supports, in that order. Then the
  /// possible causes that no answer supports, that are outside the emergency
  /// band, and that no row that holds lists in `rules_out`, in table order.
  /// The first three of that list." "When that list has fewer than two: with
  /// no cause supported, no names. With a cause supported, the names of
  /// before #188."
  List<String> get names {
    final supported = [
      for (final d in ranked)
        if (rows(d) > 0) d.id,
    ];
    final others = [
      for (final d in possible)
        if (rows(d) == 0 &&
            d.band != UrgencyBand.emergency &&
            !spokenAgainst.contains(d.id))
          d.id,
    ];
    final list = [...supported, ...others];
    if (list.length >= 2) return list.take(3).toList();
    return supported.isEmpty ? [] : namesBefore188;
  }

  /// Whether the names come from that fallback.
  bool get fallback {
    final supported = possible.where((d) => rows(d) > 0).length;
    final others = possible
        .where(
          (d) =>
              rows(d) == 0 &&
              d.band != UrgencyBand.emergency &&
              !spokenAgainst.contains(d.id),
        )
        .length;
    return supported + others < 2 && supported > 0;
  }

  /// "Those of every possible cause, in the order of the possible causes,
  /// each once."
  List<LocalizedText> get signs {
    final all = <LocalizedText>[];
    for (final d in ranked) {
      for (final sign in d.warningSigns) {
        if (!all.contains(sign)) all.add(sign);
      }
    }
    return all;
  }

  /// "Screening questions first: every `ask_first` question still to ask,
  /// in table order." Then the emergency outcome: "Then stop at once." Then
  /// "the first in table order that is not a screening question, is not
  /// answered or unsure, and has a row naming a cause still possible, in
  /// `supports` or in `rules_out`. A row counts for a question when its
  /// `when` gives one of the question's answers and no other pair of it is
  /// answered otherwise or unsure." Null when the interview ends.
  String? get nextQuestion {
    bool open(Question q) =>
        !counted.containsKey(q.id) && !unsure.contains(q.id);
    for (final q in table.questions) {
      if (q.askFirst && open(q)) return q.id;
    }
    if (emergency) return null;
    final possibleIds = {for (final d in possible) d.id};
    for (final q in table.questions) {
      if (q.askFirst || !open(q)) continue;
      for (final row in table.evidence) {
        if (!q.answers.any((option) => option.id == row.when[q.id])) continue;
        final couldHold = row.when.entries.every(
          (pair) =>
              pair.key == q.id ||
              (!unsure.contains(pair.key) &&
                  (counted[pair.key] ?? pair.value) == pair.value),
        );
        if (!couldHold) continue;
        if ([...row.supports, ...row.rulesOut].any(possibleIds.contains)) {
          return q.id;
        }
      }
    }
    return null;
  }

  /// The step, as `describeStep` writes one.
  String step(UrgencyBand floor) {
    final ask = nextQuestion;
    if (ask != null) return describeStep(AskQuestion(ask));
    return describeStep(
      EngineOutcome(
        band: band(floor),
        // "Service: the one the table's causes share. No likely test."
        service: table.differentials.first.service,
        warningSigns: signs,
        possibleCauseIds: names,
      ),
    );
  }
}

/// The pairs of a row's `when` as one string, the same for the same pairs in
/// any order.
String _pairs(Map<String, String> when) {
  final pairs = [for (final pair in when.entries) '${pair.key}=${pair.value}']
    ..sort();
  return pairs.join('&');
}

/// What a sweep reached, counted so that its test can ask for each hard case
/// it is there for. Without that, a change to [_madeUp], or a Dart release
/// that gives other numbers for the same seed, could leave a sweep that
/// checks many easy states, with nothing to say so.
class _Reached {
  /// Steps compared with [_Said].
  int steps = 0;

  // Tables, by the rows that support one of their emergency-band causes.

  /// One such row in the whole table: when it holds it is enough.
  int oneRow = 0;

  /// Two or more, all of them answers to one question: one is enough.
  int oneQuestion = 0;

  /// Two or more that cannot hold together though they are not answers to
  /// one question, which takes rows on two answers: one is enough.
  int apartOnTwoAnswers = 0;

  /// Two that could hold together: the cause needs two.
  int together = 0;

  // Outcomes, each state counted once.

  /// A row that holds speaks against a must-not-miss cause outside the
  /// emergency band, and the cause stays possible.
  int mustNotMissKept = 0;

  /// No names.
  int noNames = 0;

  /// Names, and they come from the fallback.
  int namedByFallback = 0;
}

/// Runs the evaluator on every state of [table] for one patient, at every
/// floor, and asks for what [_Said] says. Adds what it reached to [reached].
void _checkEveryState(
  Presentation table, {
  required _Reached reached,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
  String name = '',
}) {
  // No table of a sweep lists a row twice: the class doc says two things
  // about that shape that disagree (#198).
  expect(
    {for (final row in table.evidence) _pairs(row.when)},
    hasLength(table.evidence.length),
    reason: '$name two rows on the same answers',
  );

  // The rows of each emergency-band cause that applies to this patient. No
  // answer rules such a cause out, so it is possible before any answer.
  final atStart = _Said(
    table,
    answers: const {},
    unsure: const {},
    ageBand: ageBand,
    sex: sex,
  );
  var oneRow = false;
  var oneQuestion = false;
  var apartOnTwoAnswers = false;
  var together = false;
  for (final d in atStart.possible) {
    if (d.band != UrgencyBand.emergency) continue;
    final rows = [
      for (final row in table.evidence)
        if (row.supports.contains(d.id)) row,
    ];
    if (rows.isEmpty) continue;
    final questions = {for (final row in rows) ...row.when.keys};
    if (rows.length == 1) {
      oneRow = true;
    } else if (questions.length == 1 &&
        rows.every((row) => row.when.length == 1)) {
      oneQuestion = true;
    } else if (atStart.oneRowIsEnough(d)) {
      apartOnTwoAnswers = true;
    } else {
      together = true;
    }
  }
  if (oneRow) reached.oneRow++;
  if (oneQuestion) reached.oneQuestion++;
  if (apartOnTwoAnswers) reached.apartOnTwoAnswers++;
  if (together) reached.together++;

  final causeIds = {for (final d in table.differentials) d.id};
  for (final (answers, unsure) in everyState(table.questions)) {
    final said = _Said(
      table,
      answers: answers,
      unsure: unsure,
      ageBand: ageBand,
      sex: sex,
    );
    for (final floor in UrgencyBand.values) {
      final where = '$name floor ${floor.json}, $answers, unsure $unsure';
      final evaluator = GeneratedTableEvaluator(table, floor: floor);
      final given = evaluator.next(
        input(
          table,
          answers: answers,
          unsure: unsure,
          ageBand: ageBand,
          sex: sex,
        ),
      );
      reached.steps++;
      expect(describeStep(given), said.step(floor), reason: where);

      // What must hold whatever `_Said` says.
      expect(given, isNot(isA<NotCovered>()), reason: where);
      if (given is! EngineOutcome) continue;
      expect(given.band.index, lessThanOrEqualTo(floor.index), reason: where);
      expect(given.capped, isFalse, reason: where);
      expect(given.likelyTest, isNull, reason: where);
      if (given.band != UrgencyBand.emergency) {
        // No interview ends below the emergency band with a question about
        // an emergency-band cause still to ask: such a question has a row
        // naming a cause no answer rules out, so it is the next question
        // or comes after it.
        for (final row in table.evidence) {
          if (row.when.length != 1) continue;
          final q = table.question(row.when.keys.single)!;
          final open =
              !said.counted.containsKey(q.id) && !unsure.contains(q.id);
          final inBank = q.answers.any(
            (option) => option.id == row.when.values.single,
          );
          final aboutEmergency = said.possible.any(
            (d) =>
                d.band == UrgencyBand.emergency && row.supports.contains(d.id),
          );
          expect(
            open && inBank && aboutEmergency,
            isFalse,
            reason: '${q.id} is still to ask, $where',
          );
        }
      }
      final names = given.possibleCauseIds;
      // Whether a state ends in an outcome does not depend on the floor, so
      // each outcome is counted at one floor.
      if (floor == UrgencyBand.values.first) {
        if (names.isEmpty) reached.noNames++;
        if (said.fallback && names.isNotEmpty) reached.namedByFallback++;
        final kept = said.possible.any(
          (d) =>
              d.mustNotMiss &&
              d.band != UrgencyBand.emergency &&
              said.spokenAgainst.contains(d.id),
        );
        if (kept) reached.mustNotMissKept++;
      }
      expect(names.length, isNot(1), reason: where);
      expect(names.length, lessThanOrEqualTo(3), reason: where);
      expect(names.toSet(), hasLength(names.length), reason: where);
      expect(causeIds, containsAll(names), reason: where);
      // "So nobody who had names before #188 loses them."
      if (said.namesBefore188.isNotEmpty) {
        expect(names, isNotEmpty, reason: where);
      }
      if (said.fallback) {
        expect(names, said.namesBefore188, reason: where);
      } else {
        // "But for that fallback, a cause no answer supports is named only
        // when it is outside the emergency band and no answer speaks
        // against it."
        for (final id in names) {
          final d = table.differential(id)!;
          if (said.rows(d) > 0) continue;
          expect(d.band, isNot(UrgencyBand.emergency), reason: '$id, $where');
          expect(said.spokenAgainst, isNot(contains(id)), reason: where);
        }
      }
    }
  }
}

/// A made-up table from [random]: 2 to 5 causes and 1 to 4 questions, up to
/// two of them screening questions.
///
/// Most rows are on one answer, as a converted table's are. With
/// [anyShape], some rows are on two answers or on none, some causes are for
/// one sex only, and a row may support and rule out the same cause: shapes
/// the contract allows and the parser does not let through. One such shape
/// is left out: two rows on the same answers (see below, #198).
Presentation _madeUp(Random random, {required bool anyShape}) {
  T pick<T>(List<T> from) => from[random.nextInt(from.length)];
  final causes = [
    for (var i = 0; i < 2 + random.nextInt(4); i++)
      cause(
        'c$i',
        // Emergency and must-not-miss causes are what the rules turn on.
        pick([emergency, emergency, today, soon, care, care]),
        mustNotMiss: random.nextInt(3) == 0,
        signs: [
          'Sign c$i',
          // A sign some causes share.
          if (random.nextInt(4) == 0) 'Shared sign',
        ],
        sexes: anyShape && random.nextInt(6) == 0 ? {Sex.male} : const {},
      ),
  ];
  final questionCount = 1 + random.nextInt(4);
  final screeningCount = min(random.nextInt(3), questionCount - 1);
  final questions = [
    for (var i = 0; i < questionCount; i++)
      if (i < screeningCount)
        screening('s$i')
      else
        question(
          'q$i',
          answers: random.nextInt(4) == 0
              ? const ['often', 'sometimes', 'never']
              : const ['yes', 'no'],
        ),
  ];
  final causeIds = [for (final d in causes) d.id];
  List<String> some(int most) => [
    for (final id in causeIds)
      if (random.nextInt(causeIds.length) < most) id,
  ];
  final evidence = <Evidence>[];
  final taken = <String>{};
  for (var i = 0; i < 1 + random.nextInt(2 * questionCount + 1); i++) {
    final q = pick(questions);
    final a = pick(q.answers).id;
    final when = {q.id: a};
    if (anyShape && random.nextInt(5) == 0) {
      final other = pick(questions);
      when[other.id] = pick(other.answers).id;
    }
    if (anyShape && random.nextInt(25) == 0) when.clear();
    // No two rows on the same answers, in either shape. The parser lets
    // through one row for a question and answer. For a table that lists a
    // row twice the class doc says two things that disagree: "one answer is
    // not enough", and two rows that hold give the emergency outcome (#198).
    // So no table here has that shape, and no test says which is right.
    if (!taken.add(_pairs(when))) continue;
    final supports = some(2);
    final rulesOut = [
      for (final id in some(1))
        if (anyShape || !supports.contains(id)) id,
    ];
    evidence.add(rowWhen(when, supports: supports, rulesOut: rulesOut));
  }
  return table(causes: causes, questions: questions, evidence: evidence);
}

void main() {
  group('The evaluator gives what its class doc says, in every state', () {
    test('of five tables written by hand', () {
      // The emergency cause supported by absence (#180).
      final byAbsence = table(
        causes: [
          cause('clot', emergency, mustNotMiss: true),
          cause('sprain', care),
        ],
        questions: [question('swollen'), question('fall')],
        evidence: [
          row('swollen', 'yes', supports: ['clot']),
          row('fall', 'no', supports: ['clot']),
          row('fall', 'yes', supports: ['sprain']),
        ],
      );
      // One everyday cause among emergency ones: the fallback of the names.
      final lone = table(
        causes: [
          cause('clot', emergency, mustNotMiss: true),
          cause('bleed', emergency),
          cause('strain', care),
        ],
        questions: [
          question('fall'),
          question('breathless'),
          question('faint'),
        ],
        evidence: [
          row('fall', 'yes', supports: ['strain']),
          row('breathless', 'yes', supports: ['clot']),
          row('faint', 'yes', supports: ['clot', 'bleed']),
        ],
      );
      // A must-not-miss cause that answers speak against.
      final against = table(
        causes: [
          cause('strain', care),
          cause('infection', today, mustNotMiss: true),
          cause('nerve', soon),
          cause('clot', emergency, mustNotMiss: true),
        ],
        questions: [
          screening('chest_pain'),
          question('fall'),
          question('fever'),
          question('hot_skin'),
        ],
        evidence: [
          row(
            'fall',
            'yes',
            supports: ['strain'],
            rulesOut: ['infection', 'nerve'],
          ),
          row('fever', 'yes', supports: ['infection']),
          row('hot_skin', 'no', rulesOut: ['infection']),
        ],
      );
      // Rows on one question, on two answers, and on none.
      final shapes = table(
        causes: [
          cause('clot', emergency),
          cause('nerve', soon),
          cause('strain', care, signs: ['Sign strain', 'Sign nerve']),
        ],
        questions: [
          question('skin', answers: ['blue', 'white', 'as_usual']),
          question('fall'),
          question('tingling'),
        ],
        evidence: [
          row('skin', 'blue', supports: ['clot']),
          row('skin', 'white', supports: ['clot']),
          rowWhen({'fall': 'no', 'tingling': 'yes'}, supports: ['nerve']),
          rowWhen({}, supports: ['strain']),
        ],
      );
      // A cause for one sex only.
      final oneSex = table(
        causes: [
          cause('clot', emergency, sexes: {Sex.female}),
          cause('infection', today, mustNotMiss: true),
          cause('strain', care),
        ],
        questions: [
          question('breathless'),
          question('fever'),
          question('fall'),
        ],
        evidence: [
          row('breathless', 'yes', supports: ['clot'], rulesOut: ['strain']),
          row('fever', 'yes', supports: ['infection']),
          row('fall', 'yes', supports: ['strain'], rulesOut: ['infection']),
        ],
      );

      final reached = _Reached();
      for (final (name, t) in [
        ('byAbsence', byAbsence),
        ('lone', lone),
        ('against', against),
        ('shapes', shapes),
        ('oneSex', oneSex),
      ]) {
        for (final sex in Sex.values) {
          _checkEveryState(t, sex: sex, name: name, reached: reached);
        }
      }
      expect(reached.steps, greaterThan(3000));
      // What the five were written to reach. None has two rows on two
      // answers for its emergency cause.
      expect(reached.oneRow, greaterThan(0));
      expect(reached.oneQuestion, greaterThan(0));
      expect(reached.together, greaterThan(0));
      expect(reached.apartOnTwoAnswers, 0);
      expect(reached.mustNotMissKept, greaterThan(0));
      expect(reached.noNames, greaterThan(0));
      expect(reached.namedByFallback, greaterThan(0));
    });

    test('of the recorded table', () {
      final reached = _Reached();
      _checkEveryState(recordedTable(), name: 'recorded', reached: reached);
      // Four states to a question, six questions, four floors.
      expect(reached.steps, 4 * 4096);
      // Its emergency cause has two rows on two questions, and answers speak
      // against two of its must-not-miss causes.
      expect(reached.together, 1);
      expect(reached.mustNotMissKept, greaterThan(0));
    });

    test('of 300 made-up tables of the shape a converted table has', () {
      final random = Random(197);
      final reached = _Reached();
      var withEmergencyCause = 0;
      for (var n = 0; n < 300; n++) {
        final t = _madeUp(random, anyShape: false);
        if (t.differentials.any((d) => d.band == emergency)) {
          withEmergencyCause++;
        }
        _checkEveryState(t, name: 'table $n:', reached: reached);
      }
      expect(reached.steps, greaterThan(50000));
      expect(withEmergencyCause, greaterThan(150));
      // The hard cases are among the tables and the outcomes.
      expect(reached.oneRow, greaterThan(0));
      expect(reached.oneQuestion, greaterThan(0));
      expect(reached.together, greaterThan(0));
      // A converted table has one answer to a row, so two of its rows cannot
      // hold together only when they are answers to one question.
      expect(reached.apartOnTwoAnswers, 0);
      expect(reached.mustNotMissKept, greaterThan(0));
      expect(reached.noNames, greaterThan(0));
      expect(reached.namedByFallback, greaterThan(0));
    });

    test('of 300 made-up tables of shapes only a table built by hand has', () {
      final random = Random(1970);
      final reached = _Reached();
      for (var n = 0; n < 300; n++) {
        final t = _madeUp(random, anyShape: true);
        final sex = n.isEven ? Sex.female : Sex.male;
        _checkEveryState(t, sex: sex, name: 'table $n:', reached: reached);
      }
      expect(reached.steps, greaterThan(50000));
      // The hard cases are among the tables and the outcomes, here also an
      // emergency cause whose rows on two answers cannot hold together.
      expect(reached.oneRow, greaterThan(0));
      expect(reached.oneQuestion, greaterThan(0));
      expect(reached.together, greaterThan(0));
      expect(reached.apartOnTwoAnswers, greaterThan(0));
      expect(reached.mustNotMissKept, greaterThan(0));
      expect(reached.noNames, greaterThan(0));
      expect(reached.namedByFallback, greaterThan(0));
    });
  });
}
