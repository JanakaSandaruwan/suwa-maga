import '../core/contracts/contracts.dart';

/// Runs one Gemini-written table (#169): asks its questions, raises the band
/// only on an answer that supports a cause, and never ends below a floor.
///
/// It is given the table once, as the [Presentation] `generatedPresentation`
/// makes, and the floor band. Nothing uses it yet: the wiring is #161.
///
/// **Why the reviewed engine does not run these tables** (the review of
/// #166, finding 1). `TableDifferentialEngine` works by ruling causes out and
/// takes the most urgent cause left. A Gemini-written table says what an
/// answer supports and rules little out. So with the table's own bands
/// almost every patient gets the emergency card, and with every band raised
/// to the floor the interview ends after one or two of the table's questions.
///
/// It implements the [DifferentialEngine] interface, so the flow drives it
/// as it drives the reviewed engine. The rules listed on that interface are
/// the reviewed engine's, not this class's. These are this class's, in the
/// order [next] applies them. The numbers in brackets are the rules on #169.
///
/// - **Another presentation.** An [EngineInput] whose `presentationId` is not
///   [table]'s gives [NotCovered], as the reviewed engine gives for an id it
///   does not know. That is the only [NotCovered]: nothing in the table's
///   evidence leads to it.
/// - **Who the causes apply to.** A cause that does not apply to the
///   patient's age band or sex is left out from the start.
/// - **What counts as an answer.** Only an answer in the table's bank, to a
///   question not in [EngineInput.unsure]. A question in `unsure` is never
///   asked again, and no row that names it holds (8).
/// - **Screening questions first** (1): every `ask_first` question still to
///   ask, in table order, `ask_if` followed, as the reviewed engine asks
///   them. Before anything below, so also at the question cap and when an
///   answer already supports an emergency cause.
/// - **Evidence.** A row holds when every pair in its `when` is among the
///   answers. Each row that holds gives each cause in its `supports` one
///   count, and rules out each cause in its `rules_out`, **except** a cause
///   whose band is emergency or that is must-not-miss: no answer rules those
///   out (3). The causes not ruled out are the possible ones.
/// - **An answer supports an emergency-band cause:** stop at once, and the
///   outcome is emergency (4).
/// - **The next question** (2): the first in table order that is not a
///   screening question, is not answered or unsure, whose `ask_if` holds
///   (`generatedPresentation` sets none), and that has a row naming a cause
///   still possible, in `supports` or in `rules_out`. A row counts for a
///   question when its `when` gives one of the question's answers and no
///   other pair of it is answered otherwise or unsure, so the row could
///   still hold. With no such question, stop (4).
/// - **The cap** (4): with a question still to ask and
///   [EngineInput.questionsShown] at or past the table's `questionCap`,
///   stop, and the outcome is `capped`. The band is worked out as for any
///   other outcome.
/// - **The outcome**, always an [EngineOutcome]:
///   - band: the most urgent among [floor] and the bands of the possible
///     causes an answer supports, so never less urgent than [floor], and
///     [floor] itself when no possible cause is supported (5). A cause's
///     band is the table's; [floor] is applied here whatever floor the table
///     was converted with.
///   - the order of the possible causes: most supporting rows first, then
///     the more urgent band, then table order (6).
///   - possible-cause ids: the first three in that order. None when fewer
///     than two causes are possible, or when no possible cause is supported:
///     with nothing pointing at any cause there is nothing to name (6).
///   - warning signs: those of every possible cause, in that order, each
///     once (7). None when every cause is ruled out; the card builder then
///     shows the not-covered card's.
///   - service: [service], the one the table's causes share. No likely
///     test (7).
///
/// A row with an empty `when`, which the contract calls an error and
/// `generatedPresentation` never writes, holds for every patient, as in the
/// reviewed engine.
///
/// What this cannot do: it cannot know an emergency the table does not name,
/// and a wrong `supports` row can send a patient to the emergency card who
/// did not need it. The reviewed red-flag rules run on every answer outside
/// this class.
///
/// Plain Dart: no model, clock, randomness or network, and nothing kept
/// between calls, so the same [EngineInput] always gives the same
/// [EngineStep] (T4).
class GeneratedTableEvaluator implements DifferentialEngine {
  /// Throws [ArgumentError] when [table] has no cause, or its causes name
  /// more than one service: the outcome's service is the table's, and then
  /// there is none to give. `generatedPresentation` gives every cause one
  /// service, and the parser lets no table through with fewer than two
  /// causes, so a converted table never fails this.
  GeneratedTableEvaluator(this.table, {required this.floor})
    : service = _serviceOf(table);

  /// The converted table: the reviewed screening questions, then Gemini's.
  final Presentation table;

  /// No outcome is less urgent than this, whatever the table says.
  final UrgencyBand floor;

  /// The service of every outcome: the one [table]'s causes share.
  final String service;

  @override
  EngineStep next(EngineInput input) {
    if (input.presentationId != table.id) return const NotCovered();
    return _Walk(table, floor, service, input).next();
  }
}

String _serviceOf(Presentation table) {
  final services = {for (final d in table.differentials) d.service};
  if (services.length != 1) {
    throw ArgumentError.value(
      table.id,
      'table',
      services.isEmpty ? 'Has no cause' : 'Its causes name several services',
    );
  }
  return services.single;
}

/// One call's view of the table: the answers that count, the rows that hold,
/// and the causes still possible.
class _Walk {
  _Walk(this.table, this.floor, this.service, EngineInput input)
    : unsure = input.unsure,
      questionsShown = input.questionsShown,
      held = _held(table, input),
      // The causes that apply to this person, in table order.
      causes = [
        for (final d in table.differentials)
          if (d.appliesTo(input.ageBand, input.sex)) d,
      ];

  final Presentation table;
  final UrgencyBand floor;
  final String service;
  final Set<String> unsure;
  final int questionsShown;

  /// Question id to answer id: answers in the bank, unsure ones left out.
  final Map<String, String> held;
  final List<Differential> causes;

  /// For each cause, the rows that hold and name it in `supports`: each row
  /// once, however often it names the cause.
  late final Map<String, int> _support = _countSupport();

  /// The causes no answer has ruled out, in table order. A cause in the
  /// emergency band or marked must-not-miss is never ruled out.
  late final List<Differential> _possible = _stillPossible();

  late final Set<String> _possibleIds = {for (final d in _possible) d.id};

  EngineStep next() {
    // Screening questions first, in table order, whatever the answers held
    // or the screens shown. One still waiting on its `ask_if` has its gate
    // questions asked first, so it is never skipped.
    for (final q in table.questions) {
      if (!q.askFirst) continue;
      final ask = _towardScreening(q, {});
      if (ask != null) return AskQuestion(ask);
    }

    // An answer supports an emergency-band cause: stop at once. Such a cause
    // is never ruled out, so it is always among the possible ones.
    final emergency = _possible.any(
      (d) => d.band == UrgencyBand.emergency && _supportOf(d) > 0,
    );
    if (emergency) return _outcome(capped: false);

    // The next generated question, in table order.
    Question? ask;
    for (final q in table.questions) {
      if (q.askFirst || !_askable(q) || !_namesPossibleCause(q)) continue;
      ask = q;
      break;
    }
    if (ask == null) return _outcome(capped: false);
    if (questionsShown >= table.questionCap) return _outcome(capped: true);
    return AskQuestion(ask.id);
  }

  /// The question to ask now on the way to screening question [q]: [q] itself
  /// once its `ask_if` holds, otherwise the first unanswered gate question in
  /// file order, followed the same way through the gate's own `ask_if`. Null
  /// when [q] is answered or unsure, or its `ask_if` can no longer hold: a
  /// gate answered otherwise, or unsure.
  ///
  /// The reviewed engine's `_towardScreening`, line for line: it is private
  /// there, and `app/lib/engine/` is not this task's to change.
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

  /// Not answered, not unsure, and its `ask_if` holds.
  bool _askable(Question q) =>
      !held.containsKey(q.id) &&
      !unsure.contains(q.id) &&
      _holds(q.askIf, held);

  /// Whether one of [q]'s rows names a cause still possible, in `supports`
  /// or in `rules_out`. A row is one of [q]'s when its `when` gives one of
  /// [q]'s answers and the row could still hold.
  bool _namesPossibleCause(Question q) {
    for (final row in table.evidence) {
      final answer = row.when[q.id];
      if (answer == null || q.answer(answer) == null) continue;
      if (_contradicted(row, q.id)) continue;
      if (row.supports.any(_possibleIds.contains) ||
          row.rulesOut.any(_possibleIds.contains)) {
        return true;
      }
    }
    return false;
  }

  /// A pair other than [except]'s is answered differently, or names an unsure
  /// question, which gives no evidence, so the row can never hold.
  bool _contradicted(Evidence row, String except) {
    for (final MapEntry(key: question, value: answer) in row.when.entries) {
      if (question == except) continue;
      if (unsure.contains(question)) return true;
      final given = held[question];
      if (given != null && given != answer) return true;
    }
    return false;
  }

  Map<String, int> _countSupport() {
    final support = <String, int>{};
    for (final row in table.evidence) {
      if (!_holds(row.when, held)) continue;
      for (final id in row.supports.toSet()) {
        support[id] = (support[id] ?? 0) + 1;
      }
    }
    return support;
  }

  List<Differential> _stillPossible() {
    final ruledOut = <String>{
      for (final row in table.evidence)
        if (_holds(row.when, held)) ...row.rulesOut,
    };
    return [
      for (final d in causes)
        if (_protected(d) || !ruledOut.contains(d.id)) d,
    ];
  }

  /// No answer rules out a cause in the emergency band or a must-not-miss
  /// one, whatever a row says.
  bool _protected(Differential d) =>
      d.band == UrgencyBand.emergency || d.mustNotMiss;

  int _supportOf(Differential d) => _support[d.id] ?? 0;

  /// The band starts at the floor and only ever moves to a more urgent one,
  /// so no outcome is below the floor.
  EngineOutcome _outcome({required bool capped}) {
    final ranked = _ranked();
    var band = floor;
    var supported = false;
    for (final d in _possible) {
      if (_supportOf(d) == 0) continue;
      supported = true;
      band = band.moreUrgent(d.band);
    }
    final warningSigns = <LocalizedText>[];
    for (final d in ranked) {
      for (final sign in d.warningSigns) {
        if (!warningSigns.contains(sign)) warningSigns.add(sign);
      }
    }
    return EngineOutcome(
      band: band,
      service: service,
      warningSigns: List.unmodifiable(warningSigns),
      possibleCauseIds: !supported || ranked.length < 2
          ? const []
          : List.unmodifiable(ranked.take(3).map((d) => d.id)),
      capped: capped,
    );
  }

  /// The possible causes: most supporting rows first, then the more urgent
  /// band, then table order. Sorted on the table position too, because
  /// [List.sort] is not stable.
  List<Differential> _ranked() {
    final entries = _possible.indexed.toList()
      ..sort((x, y) {
        final (i, a) = x;
        final (j, b) = y;
        final bySupport = _supportOf(b).compareTo(_supportOf(a));
        if (bySupport != 0) return bySupport;
        final byBand = a.band.index.compareTo(b.band.index);
        return byBand != 0 ? byBand : i.compareTo(j);
      });
    return [for (final (_, d) in entries) d];
  }
}

/// The answers that count as evidence: question and answer both in the bank,
/// and the question not unsure. Read in file order. As in the reviewed
/// engine.
Map<String, String> _held(Presentation table, EngineInput input) => {
  for (final q in table.questions)
    if (input.answers[q.id] case final answer?
        when !input.unsure.contains(q.id) && q.answer(answer) != null)
      q.id: answer,
};

/// Every pair in [pairs] holds in [answers]. An empty map always holds.
bool _holds(Map<String, String> pairs, Map<String, String> answers) =>
    pairs.entries.every((e) => answers[e.key] == e.value);
