import '../../core/contracts/contracts.dart';

/// The differential engine (T3): walks a presentation's differential table
/// with the rules listed on [DifferentialEngine], in that order.
///
/// It reads only the content bundle. No clock, randomness, network or state
/// kept between calls, so the same [EngineInput] always gives the same
/// [EngineStep] (T4).
///
/// How the rules read where the contract leaves room:
/// - Only answers in the presentation's bank count, as the flow already
///   ensures (C5). An answer for a question in [EngineInput.unsure] is
///   ignored: unsure questions give no evidence.
/// - Screening questions (rule 3) are asked even once the question cap is
///   reached, so a red-flag check is never cut short by the cap.
/// - A screening question whose `ask_if` doesn't hold yet but still can has
///   its gate questions asked first, in rule 3, even when a gate isn't
///   `ask_first` or open itself. Otherwise a gated red-flag check would be
///   skipped on the button path. A gate answered otherwise drops it.
/// - An evidence row that needs an answer to an unsure question can never
///   hold, so it counts as contradicted when deciding which questions are
///   open.
/// - With a shared band and service, rows agree when none needs an unsure
///   question or an answer outside the bank, and no two of them, or a row and
///   an answer held, give one question different answers. As for any open
///   question, the `ask_if` of a row's other questions isn't followed: they
///   are reached one question at a time.
/// - [EngineOutcome.capped] is true only when the cap ended the interview:
///   a question was still open, which with a shared band and service means
///   one that could still rule out every remaining cause.
/// - An unknown presentation id gives [NotCovered], so the patient still gets
///   a card (D1).
class TableDifferentialEngine implements DifferentialEngine {
  const TableDifferentialEngine(this.content);

  final ContentBundle content;

  @override
  EngineStep next(EngineInput input) {
    final presentation = content.presentation(input.presentationId);
    if (presentation == null) return const NotCovered();
    return _Walk(presentation, input).next();
  }
}

/// One call's view of the table: the answers that count, and the causes left.
class _Walk {
  _Walk(this.table, EngineInput input)
    : unsure = input.unsure,
      questionsShown = input.questionsShown,
      held = _held(table, input),
      // Rule 1: the causes that apply to this person, in file order.
      causes = [
        for (final d in table.differentials)
          if (d.appliesTo(input.ageBand, input.sex)) d,
      ] {
    tally = _tally(held);
  }

  final Presentation table;
  final Set<String> unsure;
  final int questionsShown;

  /// Question id to answer id: answers in the bank, unsure ones left out.
  final Map<String, String> held;
  final List<Differential> causes;
  late final _Tally tally;

  EngineStep next() {
    // Rule 3: screening questions first, in file order, whatever the causes
    // left or the screens shown. One still waiting on its `ask_if` has its
    // gate questions asked first, so it is never skipped.
    for (final q in table.questions) {
      if (!q.askFirst) continue;
      final ask = _towardScreening(q, {});
      if (ask != null) return AskQuestion(ask);
    }

    // Rule 4.
    final remaining = tally.remaining;
    if (remaining.isEmpty) return const NotCovered();

    // Rule 5. Causes only ever drop out, so while every remaining cause
    // shares band and service the one change left is to no cause at all
    // (rule 4). Then only a question that could lead there is open.
    final remainingIds = {for (final d in remaining) d.id};
    final shared = {for (final d in remaining) (d.band, d.service)}.length == 1;
    final open = [
      for (final q in table.questions)
        if (_isOpen(q, remainingIds) &&
            (!shared || _couldRuleOutAll(q, remainingIds)))
          q,
    ];
    if (open.isEmpty) return _outcome(capped: false);
    if (questionsShown >= table.questionCap) return _outcome(capped: true);

    // Rule 6: questions that could rule out a must-not-miss cause first; then
    // the fewest causes left after the worst answer; ties to file order.
    final mustNotMiss = {
      for (final d in remaining)
        if (d.mustNotMiss) d.id,
    };
    final firstTier = [
      for (final q in open)
        if (_couldRuleOut(q, held, mustNotMiss)) q,
    ];
    final group = firstTier.isNotEmpty ? firstTier : open;
    var best = group.first;
    var bestLeft = _worstCase(best);
    for (final q in group.skip(1)) {
      final left = _worstCase(q);
      if (left < bestLeft) {
        best = q;
        bestLeft = left;
      }
    }
    return AskQuestion(best.id);
  }

  /// The question to ask now on the way to screening question [q]: [q] itself
  /// once its `ask_if` holds, otherwise the first unanswered gate question in
  /// file order, followed the same way through the gate's own `ask_if`. Null
  /// when [q] is answered or unsure, or its `ask_if` can no longer hold: a
  /// gate answered otherwise, or unsure.
  String? _towardScreening(Question q, Set<String> visited) {
    if (held.containsKey(q.id) || unsure.contains(q.id)) return null;
    if (!visited.add(q.id)) return null;
    if (_holds(q.askIf, held)) return q.id;
    for (final MapEntry(key: gate, value: answer) in q.askIf.entries) {
      if (unsure.contains(gate)) return null;
      if (held[gate] case final given? when given != answer) return null;
    }
    for (final gate in table.questions) {
      if (!q.askIf.containsKey(gate.id) || held.containsKey(gate.id)) continue;
      final ask = _towardScreening(gate, visited);
      if (ask != null) return ask;
    }
    return null;
  }

  /// Not answered, not unsure, and its `ask_if` holds in [answers].
  bool _askable(Question q, Map<String, String> answers) =>
      !answers.containsKey(q.id) &&
      !unsure.contains(q.id) &&
      _holds(q.askIf, answers);

  /// Open, as the contract defines it: askable, and either one of its answers
  /// could rule out a remaining cause, or one of its answers would open the
  /// `ask_if` of a question that could.
  bool _isOpen(Question q, Set<String> remainingIds) =>
      _askable(q, held) &&
      (_couldRuleOut(q, held, remainingIds) ||
          _opensOneThatCould(q, remainingIds));

  /// Whether an evidence row names one of [q]'s answers and rules out one of
  /// [targets], with no pair contradicted by [answers]. A row that needs
  /// several answers is reached one question at a time.
  bool _couldRuleOut(
    Question q,
    Map<String, String> answers,
    Set<String> targets,
  ) {
    for (final row in table.evidence) {
      final answer = row.when[q.id];
      if (answer == null || q.answer(answer) == null) continue;
      if (!row.rulesOut.any(targets.contains)) continue;
      if (_contradicted(row, q.id, answers)) continue;
      return true;
    }
    return false;
  }

  /// A pair other than [except]'s is answered differently, or names an unsure
  /// question, which gives no evidence, so the row can never hold.
  bool _contradicted(Evidence row, String except, Map<String, String> answers) {
    for (final MapEntry(key: question, value: answer) in row.when.entries) {
      if (question == except) continue;
      if (unsure.contains(question)) return true;
      final given = answers[question];
      if (given != null && given != answer) return true;
    }
    return false;
  }

  /// Whether one of [q]'s answers completes the `ask_if` of another question
  /// that could then rule out a remaining cause.
  bool _opensOneThatCould(Question q, Set<String> remainingIds) {
    for (final a in q.answers) {
      final after = {...held, q.id: a.id};
      for (final followUp in table.questions) {
        if (followUp.id == q.id || followUp.askIf[q.id] != a.id) continue;
        if (_askable(followUp, after) &&
            _couldRuleOut(followUp, after, remainingIds)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Whether [q] could change a shared band and service, by leading to no
  /// cause: one of its answers is in an evidence row that, with rows agreeing
  /// with it and with the answers held, could rule out every remaining cause;
  /// or one of its answers would open the `ask_if` of a question that could.
  bool _couldRuleOutAll(Question q, Set<String> remainingIds) {
    if (_inRuleOutOfAll(q, held, remainingIds)) return true;
    for (final a in q.answers) {
      final after = {...held, q.id: a.id};
      for (final followUp in table.questions) {
        if (followUp.id == q.id || followUp.askIf[q.id] != a.id) continue;
        if (_askable(followUp, after) &&
            _inRuleOutOfAll(followUp, after, remainingIds)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Whether an evidence row names one of [q]'s answers, rules out one of
  /// [targets], and with rows agreeing with it and with [answers] could rule
  /// out every one of [targets].
  bool _inRuleOutOfAll(
    Question q,
    Map<String, String> answers,
    Set<String> targets,
  ) {
    for (final row in table.evidence) {
      final answer = row.when[q.id];
      if (answer == null || q.answer(answer) == null) continue;
      if (!row.rulesOut.any(targets.contains)) continue;
      final assumed = _assume(row, answers);
      if (assumed == null) continue;
      if (_rowsRuleOut(targets.difference(row.rulesOut.toSet()), assumed)) {
        return true;
      }
    }
    return false;
  }

  /// Whether evidence rows that agree with one another and with [answers]
  /// could rule out every one of [targets]: for the first target, tries each
  /// row that rules it out, then the targets still left.
  bool _rowsRuleOut(Set<String> targets, Map<String, String> answers) {
    if (targets.isEmpty) return true;
    final target = targets.first;
    for (final row in table.evidence) {
      if (!row.rulesOut.contains(target)) continue;
      final assumed = _assume(row, answers);
      if (assumed == null) continue;
      if (_rowsRuleOut(targets.difference(row.rulesOut.toSet()), assumed)) {
        return true;
      }
    }
    return false;
  }

  /// [answers] with [row]'s pairs added, or null when the row can never hold
  /// with them: a pair answered otherwise, naming an unsure question, or
  /// outside the bank.
  Map<String, String>? _assume(Evidence row, Map<String, String> answers) {
    final assumed = {...answers};
    for (final MapEntry(key: question, value: answer) in row.when.entries) {
      if (unsure.contains(question)) return null;
      if (table.question(question)?.answer(answer) == null) return null;
      if (assumed[question] case final given? when given != answer) {
        return null;
      }
      assumed[question] = answer;
    }
    return assumed;
  }

  /// The most causes any one of [q]'s answers would leave.
  int _worstCase(Question q) {
    var worst = 0;
    for (final a in q.answers) {
      final left = _tally({...held, q.id: a.id}).remaining.length;
      if (left > worst) worst = left;
    }
    return worst;
  }

  /// Rule 2: every row whose `when` holds drops its `rules_out` causes and
  /// gives each of its `supports` causes a point. Points never drop a cause.
  _Tally _tally(Map<String, String> answers) {
    final ruledOut = <String>{};
    final points = <String, int>{};
    for (final row in table.evidence) {
      if (!_holds(row.when, answers)) continue;
      ruledOut.addAll(row.rulesOut);
      for (final id in row.supports.toSet()) {
        points[id] = (points[id] ?? 0) + 1;
      }
    }
    return _Tally([
      for (final d in causes)
        if (!ruledOut.contains(d.id)) d,
    ], points);
  }

  /// Rule 7: the band is the most urgent left (points never change it); the
  /// lead cause in that band gives service and test (D4); every remaining
  /// cause gives its warning signs (D6); and the possible causes (D9).
  EngineOutcome _outcome({required bool capped}) {
    final remaining = tally.remaining;
    final band = remaining.map((d) => d.band).reduce((a, b) => a.moreUrgent(b));
    final ranked = _ranked(remaining);
    final lead = ranked.firstWhere((d) => d.band == band);
    final warningSigns = <LocalizedText>[];
    for (final d in remaining) {
      for (final sign in d.warningSigns) {
        if (!warningSigns.contains(sign)) warningSigns.add(sign);
      }
    }
    return EngineOutcome(
      band: band,
      service: lead.service,
      likelyTest: lead.likelyTest,
      warningSigns: List.unmodifiable(warningSigns),
      possibleCauseIds: remaining.length < 2
          ? const []
          : List.unmodifiable(ranked.take(3).map((d) => d.id)),
      capped: capped,
    );
  }

  /// Must-not-miss first, then most points, then file order. Sorted on the
  /// file position too, because [List.sort] is not stable.
  List<Differential> _ranked(List<Differential> remaining) {
    final entries = remaining.indexed.toList()
      ..sort((x, y) {
        final (i, a) = x;
        final (j, b) = y;
        if (a.mustNotMiss != b.mustNotMiss) return a.mustNotMiss ? -1 : 1;
        final byPoints = tally.pointsOf(b).compareTo(tally.pointsOf(a));
        return byPoints != 0 ? byPoints : i.compareTo(j);
      });
    return [for (final (_, d) in entries) d];
  }
}

/// The causes left, in file order, and the points each has.
class _Tally {
  const _Tally(this.remaining, this.points);

  final List<Differential> remaining;
  final Map<String, int> points;

  int pointsOf(Differential d) => points[d.id] ?? 0;
}

/// The answers that count as evidence: question and answer both in the bank,
/// and the question not unsure. Read in file order.
Map<String, String> _held(Presentation table, EngineInput input) => {
  for (final q in table.questions)
    if (input.answers[q.id] case final answer?
        when !input.unsure.contains(q.id) && q.answer(answer) != null)
      q.id: answer,
};

/// Every pair in [pairs] holds in [answers]. An empty map always holds.
bool _holds(Map<String, String> pairs, Map<String, String> answers) =>
    pairs.entries.every((e) => answers[e.key] == e.value);
