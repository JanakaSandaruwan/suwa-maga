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
/// - `ask_if` gates are followed to any depth (#55), as rule 5 says. A
///   question's way there is the answers held plus the answer each gate on
///   its way is needed with. Working it out adds each question once, so the
///   search stays bounded by the bank even if a chain looped. A gate whose
///   needed answer is outside the bank closes the way too.
/// - Rule 6's first tier follows the same ways as rule 5's open questions
///   (#70): a gate is in it when a question it is on the way to, at any
///   depth, could rule out a remaining must-not-miss cause once its way
///   there is given.
/// - Rows agree as rule 5 says: `_assume` adds a row's pairs and the
///   way to each of its questions not yet answered to the answers assumed
///   so far, and fails on the first question given two answers. So a later
///   row whose questions need a gate answered the other way doesn't agree.
/// - Rule 5 also stops once the emergency card is settled (#89): every
///   emergency-band cause left has one service and one likely test, and no
///   answers still possible rule them all out, so nothing asked could change
///   the card's band, service or test. Only the emergency band;
///   `_Walk._emergencySettled` says why.
/// - [EngineOutcome.capped] is true only when the cap ended the interview:
///   a question was still open, which with a shared band and service means
///   one whose answer could still be needed to rule out every remaining
///   cause, and the emergency card wasn't settled.
/// - At the cap, answers still possible could leave no cause when rows that
///   agree, as defined for a shared band, rule out every remaining cause.
///   It is the search rule 5 runs on a shared band, without asking that one
///   question's answer be needed. Then the not-covered card is weighed (rule
///   7). Its band wins only when strictly more urgent; on a tie the lead
///   cause keeps service and test, which are more specific (D4).
/// - An unknown presentation id gives [NotCovered], so the patient still gets
///   a card (D1).
class TableDifferentialEngine implements DifferentialEngine {
  const TableDifferentialEngine(this.content);

  final ContentBundle content;

  @override
  EngineStep next(EngineInput input) {
    final presentation = content.presentation(input.presentationId);
    if (presentation == null) return const NotCovered();
    return _Walk(presentation, content.notCovered, input).next();
  }
}

/// One call's view of the table: the answers that count, and the causes left.
class _Walk {
  _Walk(this.table, this.notCovered, EngineInput input)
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

  /// The not-covered card's content (C10), weighed at the cap (rule 7).
  final NotCoveredContent notCovered;
  final Set<String> unsure;
  final int questionsShown;

  /// Question id to answer id: answers in the bank, unsure ones left out.
  final Map<String, String> held;
  final List<Differential> causes;
  late final _Tally tally;

  /// The bank's questions by id.
  late final Map<String, Question> _questions = {
    for (final q in table.questions) q.id: q,
  };

  /// For each cause, the evidence rows that rule it out, in file order.
  late final Map<String, List<Evidence>> _rowsRulingOut = {
    for (final d in causes)
      d.id: [
        for (final row in table.evidence)
          if (row.rulesOut.contains(d.id)) row,
      ],
  };

  /// The ids of the causes left.
  late final Set<String> _remainingIds = {
    for (final d in tally.remaining) d.id,
  };

  /// The ids of the must-not-miss causes left.
  late final Set<String> _mustNotMissIds = {
    for (final d in tally.remaining)
      if (d.mustNotMiss) d.id,
  };

  /// For each question not answered and not unsure, the answers held plus
  /// its way there: the answers its gates still unanswered need, to any
  /// depth. Null when the buttons can never reach it.
  late final Map<String, Map<String, String>?> _wayTo = {
    for (final q in table.questions)
      if (!held.containsKey(q.id) && !unsure.contains(q.id))
        q.id: switch (_withGates(q.askIf, held)) {
          // A gate that leads back to the question itself never opens it.
          final way? when !way.containsKey(q.id) => way,
          _ => null,
        },
  };

  /// [_couldRuleOutOnceReached], for the causes left and for the
  /// must-not-miss ones, and [_neededOnceReached], by question id: worked out
  /// once per call however many gates lead to the question.
  final Map<String, bool> _couldOnceReachedMemo = {};
  final Map<String, bool> _couldMustNotMissOnceReachedMemo = {};
  final Map<String, bool> _neededOnceReachedMemo = {};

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
    final shared = {for (final d in remaining) (d.band, d.service)}.length == 1;
    final open = [
      for (final q in table.questions)
        if (_isOpen(q) && (!shared || _couldRuleOutAll(q))) q,
    ];
    // Once the emergency card is settled (#89), its band, service and likely
    // test are fixed. Later answers could change only its warning signs
    // (D6), of which stopping now leaves a superset, and the doctor summary
    // (D7). So stop, even with questions still open. The cap didn't end it.
    if (open.isEmpty || _emergencySettled()) return _outcome(capped: false);
    if (questionsShown >= table.questionCap) {
      // At the cap, the not-covered card could still have followed if rows
      // that agree rule out every remaining cause; rule 7 weighs it then.
      return _outcome(
        capped: true,
        weighNotCovered: _cover(_remainingIds, held, (_) => true),
      );
    }

    // Rule 6: questions that could rule out a must-not-miss cause first, or
    // that are on the way to one that could, at any depth (#70); then the
    // fewest causes left after the worst answer; ties to file order. The
    // first tier only picks from the open questions, so it moves a question
    // earlier and never drops or adds one.
    final firstTier = [
      for (final q in open)
        if (_toward(q, _mustNotMissIds, _couldMustNotMissOnceReachedMemo)) q,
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

  /// Whether the emergency card is settled (#89): an emergency-band cause is
  /// left, every emergency-band cause left has the same service and the same
  /// likely test, and no answers still possible rule them all out. That is
  /// the search the cap runs before weighing the not-covered card: rows that
  /// agree with one another and with the answers held, gates on the way
  /// followed to any depth.
  ///
  /// Emergency is the most urgent band, so whatever else is answered the
  /// card keeps it, and the lead cause, whichever emergency cause it is,
  /// gives the same service and likely test (D4). Later answers could change
  /// only two things on the card. The warning signs (D6): every remaining
  /// cause adds its own, so stopping now leaves a superset of the signs a
  /// longer interview would show. And the doctor summary (D7), which lists
  /// the answers given, so it has fewer lines. Asking on would only delay "go
  /// now" (E3).
  ///
  /// While answers could still rule them all out, or the emergency causes
  /// left differ in service or likely test, nothing changes: every open
  /// question stays open and rule 6 orders them as before. With a service or
  /// test that differs, an answer could still change which cause leads, by a
  /// rule-out or by points, and with it what the card says.
  ///
  /// Only the emergency band, the narrowest change that ends the delay. On a
  /// lower band later answers still change the card: ruling a milder cause
  /// out takes its warning signs off (D6) and, where the presentation has
  /// the line switched on, its name out of the possible causes (D9), and
  /// nobody is waiting to leave for the emergency unit. A card in the emergency band shows no
  /// possible causes (D9).
  ///
  /// The not-covered card at the cap (rule 7) is never lost: once no answers
  /// could rule out every emergency cause, none could leave no cause, so the
  /// cap would not have weighed it, and its band can't be more urgent.
  bool _emergencySettled() {
    final emergency = [
      for (final d in tally.remaining)
        if (d.band == UrgencyBand.emergency) d,
    ];
    if (emergency.isEmpty) return false;
    final cards = {for (final d in emergency) (d.service, d.likelyTest)};
    if (cards.length > 1) return false;
    return !_cover({for (final d in emergency) d.id}, held, (_) => true);
  }

  /// Not answered, not unsure, and its `ask_if` holds in [answers].
  bool _askable(Question q, Map<String, String> answers) =>
      !answers.containsKey(q.id) &&
      !unsure.contains(q.id) &&
      _holds(q.askIf, answers);

  /// Open, as the contract defines it: askable, and either one of its answers
  /// could rule out a remaining cause, or it is on the way to a question
  /// that could, at any depth.
  bool _isOpen(Question q) =>
      _askable(q, held) && _toward(q, _remainingIds, _couldOnceReachedMemo);

  /// Whether one of [q]'s answers could rule out one of [targets], or [q] is
  /// on the way to another question that could once its way there is given,
  /// at any depth. [memo] keeps the answer for each question on the way, and
  /// is only ever used with the same [targets].
  bool _toward(Question q, Set<String> targets, Map<String, bool> memo) =>
      targets.isNotEmpty &&
      (_couldRuleOut(q, held, targets) ||
          table.questions.any(
            (f) =>
                _onTheWay(q, f) && _couldRuleOutOnceReached(f, targets, memo),
          ));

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

  /// Whether [q] could change a shared band and service, by leading to no
  /// cause: one of its answers is needed to rule out every remaining cause,
  /// or it is on the way to a question whose answer is.
  bool _couldRuleOutAll(Question q) =>
      _neededToRuleOutAll(q, held, _remainingIds) ||
      table.questions.any((f) => _onTheWay(q, f) && _neededOnceReached(f));

  /// Whether [q], not answered yet, is a gate on [f]'s way there, at any
  /// depth.
  bool _onTheWay(Question q, Question f) =>
      f.id != q.id &&
      !held.containsKey(q.id) &&
      (_wayTo[f.id]?.containsKey(q.id) ?? false);

  /// Whether [f] could rule out one of [targets] once its way there is
  /// given, kept in [memo].
  bool _couldRuleOutOnceReached(
    Question f,
    Set<String> targets,
    Map<String, bool> memo,
  ) => memo[f.id] ??= switch (_wayTo[f.id]) {
    final way? => _couldRuleOut(f, way, targets),
    null => false,
  };

  /// Whether one of [f]'s answers is needed to rule out every remaining
  /// cause once its way there is given.
  bool _neededOnceReached(Question f) =>
      _neededOnceReachedMemo[f.id] ??= switch (_wayTo[f.id]) {
        final way? => _neededToRuleOutAll(f, way, _remainingIds),
        null => false,
      };

  /// Whether one of [q]'s answers is needed to rule out every one of
  /// [targets]: it is in an evidence row that rules out one of them, rows
  /// agreeing with that one and with [answers] rule out the rest, and
  /// without [q]'s answer one of [targets] would stay. The answers the rows'
  /// gates need are evidence too, so they stay in.
  bool _neededToRuleOutAll(
    Question q,
    Map<String, String> answers,
    Set<String> targets,
  ) {
    bool needsQ(Map<String, String> cover) {
      final without = {...cover}..remove(q.id);
      return _tally(without).remaining.any((d) => targets.contains(d.id));
    }

    for (final row in table.evidence) {
      final answer = row.when[q.id];
      if (answer == null || q.answer(answer) == null) continue;
      if (!row.rulesOut.any(targets.contains)) continue;
      final assumed = _assume(row, answers);
      if (assumed == null) continue;
      final left = targets.difference(row.rulesOut.toSet());
      if (_cover(left, assumed, needsQ)) return true;
    }
    return false;
  }

  /// Whether evidence rows that agree with one another and with [answers]
  /// rule out every one of [targets], giving answers that [accept] takes:
  /// for the first target, tries each row that rules it out, then the
  /// targets still left. Every target needs a row that agrees: if one has
  /// none, no choice below can help, so the search stops there.
  bool _cover(
    Set<String> targets,
    Map<String, String> answers,
    bool Function(Map<String, String>) accept,
  ) {
    if (targets.isEmpty) return accept(answers);
    for (final target in targets) {
      final rows = _rowsRulingOut[target] ?? const <Evidence>[];
      if (!rows.any((row) => _assume(row, answers) != null)) return false;
    }
    for (final row in _rowsRulingOut[targets.first] ?? const <Evidence>[]) {
      final assumed = _assume(row, answers);
      if (assumed == null) continue;
      final left = targets.difference(row.rulesOut.toSet());
      if (_cover(left, assumed, accept)) return true;
    }
    return false;
  }

  /// [answers] with [row]'s pairs added, and the way to each question in it
  /// not answered yet; or null when the buttons could never make [row] hold
  /// with [answers]. [answers] already holds the way to each question it
  /// gives that isn't held, so a row whose questions need a gate answered
  /// otherwise than a row assumed before doesn't agree with it.
  Map<String, String>? _assume(Evidence row, Map<String, String> answers) =>
      _withGates(row.when, answers);

  /// [answers] with [pairs] added, and for each question added, the answers
  /// its `ask_if` needs, followed through each gate's own `ask_if` to any
  /// depth: what the buttons would have to give for every pair to hold. A
  /// question already in [answers] isn't followed further. Null when they
  /// can't: a question unsure or outside the bank, an answer outside the
  /// bank, or one question needing two answers. Each question is added at
  /// most once, so a chain that loops still ends.
  Map<String, String>? _withGates(
    Map<String, String> pairs,
    Map<String, String> answers,
  ) {
    final out = {...answers};
    bool add(String question, String answer) {
      if (out[question] case final given?) return given == answer;
      if (unsure.contains(question)) return false;
      final q = _questions[question];
      if (q == null || q.answer(answer) == null) return false;
      out[question] = answer;
      for (final MapEntry(key: gate, value: needed) in q.askIf.entries) {
        if (!add(gate, needed)) return false;
      }
      return true;
    }

    for (final MapEntry(key: question, value: answer) in pairs.entries) {
      if (!add(question, answer)) return null;
    }
    return out;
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
  ///
  /// [weighNotCovered] when the cap ended the interview and answers still
  /// possible could leave no cause: the not-covered card could still have
  /// followed (C10). Then the band is the more urgent of the two, and
  /// service and test come from the not-covered content if its band is
  /// strictly more urgent. Its warning signs follow the causes', without
  /// repeats, and no possible causes are named. Still an outcome, never
  /// [NotCovered], which would claim no cause fits.
  EngineOutcome _outcome({required bool capped, bool weighNotCovered = false}) {
    final remaining = tally.remaining;
    final causesBand = remaining
        .map((d) => d.band)
        .reduce((a, b) => a.moreUrgent(b));
    final ranked = _ranked(remaining);
    final lead = ranked.firstWhere((d) => d.band == causesBand);
    final warningSigns = <LocalizedText>[];
    for (final sign in [
      for (final d in remaining) ...d.warningSigns,
      if (weighNotCovered) ...notCovered.warningSigns,
    ]) {
      if (!warningSigns.contains(sign)) warningSigns.add(sign);
    }
    // On a tie, moreUrgent keeps the causes' band, so the lead cause keeps
    // service and test.
    final band = weighNotCovered
        ? causesBand.moreUrgent(notCovered.band)
        : causesBand;
    final fromNotCovered = band != causesBand;
    return EngineOutcome(
      band: band,
      service: fromNotCovered ? notCovered.service : lead.service,
      likelyTest: fromNotCovered ? notCovered.likelyTest : lead.likelyTest,
      warningSigns: List.unmodifiable(warningSigns),
      possibleCauseIds: weighNotCovered ? const [] : _possibleCauseIds(ranked),
      capped: capped,
    );
  }

  /// The causes the possible-causes line may name (D9), from [ranked]: the
  /// first cause of each name, three at most.
  ///
  /// Causes that are one disease to the patient share one label
  /// ([Differential.label]), and the line shows a name once. So the walk
  /// keeps the first cause of each label and passes over the rest before it
  /// cuts to three: a second cause of one disease never takes the place of
  /// another disease, and three causes of one disease never fill the line.
  ///
  /// None when fewer than two names would show, because one name reads as a
  /// conclusion (D3). The names that would show are these and the table's
  /// other common causes ([Presentation.otherCommonCauses]), which the card
  /// builder adds after them. They are counted here and nothing more: no
  /// cause is picked, ordered or dropped because of one, and none is
  /// returned. Where the table lists none, as most do, this is "fewer than
  /// two diseases left, no names".
  List<String> _possibleCauseIds(List<Differential> ranked) {
    final names = <LocalizedText>{};
    final first = [
      for (final d in ranked)
        if (names.add(d.label)) d.id,
    ];
    final others = {
      for (final other in table.otherCommonCauses)
        if (!names.contains(other)) other,
    };
    if (names.length + others.length < 2) return const [];
    return List.unmodifiable(first.take(3));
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
