import '../core/contracts/contracts.dart';

/// Runs one Gemini-written table (#169): asks its questions, raises the band
/// only on an answer that supports a cause, and never ends below a floor.
///
/// It is given the table once, as the [Presentation] `generatedPresentation`
/// makes, and the floor band. `GeneratedTree`, in
/// `app/lib/flow/generated_tree.dart` (#161), builds it, with the
/// not-covered card's band as the floor.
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
///   them. Before anything below, so also when the answers held already give
///   the emergency outcome.
/// - **Evidence.** A row holds when every pair in its `when` is among the
///   answers. Each row that holds gives each cause in its `supports` one
///   count, and rules out each cause in its `rules_out`, **except** a cause
///   whose band is emergency or that is must-not-miss: no answer rules those
///   out (3). The causes not ruled out are the possible ones.
/// - **The emergency outcome** (4, as changed by #180): one answer is not
///   enough. An emergency-band cause gives it when two or more of its
///   supporting rows hold. One row that holds is enough only when no two of
///   the cause's supporting rows could hold together: the table has one such
///   row, or all of them are answers to one question, so the table asks one
///   question about that cause. Then stop at once. The supporting rows are
///   counted over the whole table, also those an answer or a "not sure" has
///   put out of reach, so what a cause needs does not change during an
///   interview. Two rows could hold together when no question is given two
///   answers between them. Every row is counted as one that can hold, which
///   relies on `parseGeneratedTable`: it lets no row through that names a
///   question or an answer outside the bank (its check 3).
///
///   Why: a row may support a cause by absence. "No" to "did the pain start
///   after a fall?" makes a blood clot more likely, and nothing in a
///   generated answer says whether it is a danger sign or an absence. With
///   one row enough, a try-out gave the emergency card to a patient who had
///   answered no to every question (#180).
/// - **The next question** (2): the first in table order that is not a
///   screening question, is not answered or unsure, and has a row naming a
///   cause still possible, in `supports` or in `rules_out`. A row counts for
///   a question when its `when` gives one of the question's answers and no
///   other pair of it is answered otherwise or unsure, so the row could
///   still hold. With no such question, stop (4).
/// - **No question cap** (4, as changed after the review of #177). The
///   table's `questionCap` and [EngineInput.questionsShown] are not read,
///   and no outcome is `capped`. With a cap, one question shown again could
///   cost the patient the question about an emergency cause's danger sign.
///   The interview ends without one: a question answered or unsure is never
///   asked again, and the parser limits how many a table may have
///   (`GeneratedTableLimits.maxQuestions`).
/// - **The outcome**, always an [EngineOutcome], never `capped`:
///   - band: emergency when the entry above gives it. Otherwise the most
///     urgent among [floor], the bands of the supported possible causes that
///     are not in the emergency band, and "see a doctor today" for a
///     supported emergency-band cause with too few rows. So never less
///     urgent than [floor], and [floor] itself when no possible cause is
///     supported (5). And one answer that points at an emergency cause is
///     never less than "see a doctor today", whatever the floor: without
///     that, at a lower floor, it would add nothing to the band while one
///     row for a "see a doctor soon" cause raised it. A cause's band is the
///     table's; [floor] is applied here whatever floor the table was
///     converted with.
///   - the order of the possible causes: most supporting rows first, then
///     the more urgent band, then table order (6). A row that holds counts
///     here for an emergency-band cause too, also when it is not enough for
///     the emergency outcome. The warning signs follow this order, and so do
///     the supported causes among the names.
///   - possible-cause ids, the names the card may show (6, as changed by
///     #188). First the possible causes an answer supports, in that order.
///     Then the possible causes that no answer supports, that are outside
///     the emergency band, and that no row that holds lists in `rules_out`,
///     in table order. The first three of that list: the line is two or
///     three names, never one (D9).
///
///     When that list has fewer than two: with no cause supported, no
///     names. With a cause supported, the names of before #188: the first
///     three of all the possible causes in the order above, and none when
///     fewer than two are possible. So nobody who had names before #188
///     loses them.
///
///     So, but for that fallback, a cause no answer supports is named only
///     when it is outside the emergency band and no answer speaks against
///     it. An emergency-band cause, and a must-not-miss cause that a row
///     rules out and that stays possible all the same, keep their place for
///     the warning signs and for the questions still to ask about them.
///
///     Why the unsupported ones are named at all: until #188 nothing was
///     named when no possible cause was supported, and most tables support a
///     cause only on "yes". So every patient with none of the signs the
///     table asks about got no names.
///
///     The ids are not checked for causes that share a label: two such
///     causes would both be listed. This relies on `parseGeneratedTable`,
///     which lets no table through with two causes of one label (its check
///     5, "Nothing twice").
///   - warning signs: those of every possible cause, in the order of the
///     possible causes, each once (7). Also those of a cause that is not
///     named. None when every cause is ruled out; the card builder then
///     shows the not-covered card's.
///   - service: [service], the one the table's causes share. No likely
///     test (7).
///
/// A row with an empty `when`, which the contract calls an error and
/// `generatedPresentation` never writes, holds for every patient, as in the
/// reviewed engine.
///
/// What this cannot do:
///
/// - It cannot know an emergency the table does not name.
/// - A wrong `supports` row can send a patient to the emergency card who did
///   not need it: the only row of an emergency cause, or two rows together.
///   Two rows that hold on absence still give the emergency card, and one
///   gives "see a doctor today" as in the next entry: this class cannot tell
///   an absence from a danger sign.
/// - One answer about a danger sign of an emergency cause does not give the
///   emergency card when the table has another row for that cause on
///   another question. From that answer alone the outcome is "see a doctor
///   today", or the floor if that is more urgent, with its warning signs on
///   the card. The cause is among the names when it is one of the first
///   three supported causes and a second cause is still possible to stand
///   beside it.
/// - **A name is not a finding** (#188). The names of a patient no answer
///   points anywhere are the table's causes outside the emergency band, the
///   first three in table order, but for any a row that holds rules out:
///   its everyday causes, and any "see a doctor today" or must-not-miss
///   cause the table lists among them. Nothing the patient said supports
///   any of them, and the first can be a serious one. The order is the one
///   Gemini happened to write the causes in: the prompt asks for no order,
///   so which three come first is not measured. The same holds for a name
///   that fills the list after one or two supported causes.
/// - **An emergency-band cause no answer supports is named in one case
///   only.** An emergency-band cause is among the names when an answer
///   supports it, as the entry above on one answer about a danger sign says:
///   when it is one of the first three supported causes and a second cause
///   is still possible. With no answer that supports it, its warning signs
///   are on the card and it is not named, where until #188 it could stand
///   beside a supported cause. The one case is the fallback of the names
///   above: one cause is supported and nothing else may stand beside it, so
///   the names are the first three possible causes by rank, as before #188,
///   and none when that cause is the only one possible. There every name
///   after the first is an emergency-band cause no answer supports, or a
///   must-not-miss cause no answer supports and a row that holds rules out.
///   So the patient with fewer everyday causes left can see more serious
///   names than the patient with more.
/// - "I am not sure" to the question about an emergency cause supports
///   nothing (8). So unless another answer supports something more urgent,
///   the outcome is the floor, with that cause's warning signs on it. The
///   reviewed engine would give the most urgent cause left, which there is
///   the emergency one. In a table that works by support, counting "not
///   sure" as a yes would send every unsure patient to the emergency card.
///   When the table asks two questions about the cause, "not sure" to one
///   leaves a danger sign given to the other one row short, as in the entry
///   above.
/// - **The reviewed red-flag rules are no net for an answer to a generated
///   question.** They run outside this class. A rule's `when` names reviewed
///   question ids, and every generated id starts with `_gen_`. So a rule can
///   fire on an answer to a screening question and on typed or spoken words,
///   never on an answer to a generated question. The patient with one
///   danger-sign answer to a generated question gets the emergency card only
///   if a screening question passed in asks about that sign, or their own
///   words match a rule's pattern.
///
/// Plain Dart: no model, clock, randomness or network, and nothing kept
/// between calls, so the same [EngineInput] always gives the same
/// [EngineStep] (T4).
class GeneratedTableEvaluator implements DifferentialEngine {
  /// Throws [ArgumentError] when [table] is a shape this class cannot run:
  ///
  /// - it has no cause, or its causes name more than one service: the
  ///   outcome's service is the table's, and then there is none to give;
  /// - a question that is not a screening question has `ask_if`: a gate is
  ///   followed for screening questions only, so with no row naming the gate
  ///   question neither it nor the question that waits on it would be asked.
  ///
  /// A converted table never fails this: `generatedPresentation` gives every
  /// cause one service and no generated question an `ask_if`, and the parser
  /// lets no table through with fewer than two causes.
  GeneratedTableEvaluator(this.table, {required this.floor})
    : service = _serviceOf(table) {
    for (final q in table.questions) {
      if (!q.askFirst && q.askIf.isNotEmpty) {
        throw ArgumentError.value(
          q.id,
          'table',
          'Not a screening question, and has ask_if',
        );
      }
    }
  }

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

  /// Question id to answer id: answers in the bank, unsure ones left out.
  final Map<String, String> held;
  final List<Differential> causes;

  /// For each cause, the rows that hold and name it in `supports`: each row
  /// once, however often it names the cause.
  late final Map<String, int> _support = _countSupport();

  /// The causes a row that holds lists in `rules_out`. One of them that is
  /// still possible is in the emergency band or must-not-miss.
  late final Set<String> _spokenAgainst = {
    for (final row in table.evidence)
      if (_holds(row.when, held)) ...row.rulesOut,
  };

  /// The causes no answer has ruled out, in table order. A cause in the
  /// emergency band or marked must-not-miss is never ruled out.
  late final List<Differential> _possible = [
    for (final d in causes)
      if (_protected(d) || !_spokenAgainst.contains(d.id)) d,
  ];

  late final Set<String> _possibleIds = {for (final d in _possible) d.id};

  /// Whether enough rows hold for an emergency-band cause still possible.
  /// Such a cause is never ruled out, so it is always among the possible
  /// ones.
  late final bool _emergency = _possible.any(_enoughForEmergency);

  EngineStep next() {
    // Screening questions first, in table order, whatever the answers held
    // or the screens shown. One still waiting on its `ask_if` has its gate
    // questions asked first, so it is never skipped.
    for (final q in table.questions) {
      if (!q.askFirst) continue;
      final ask = _towardScreening(q, {});
      if (ask != null) return AskQuestion(ask);
    }

    // Enough answers support one emergency-band cause: stop at once.
    if (_emergency) return _outcome();

    // The next generated question, in table order, however many screens
    // have been shown: there is no question cap.
    for (final q in table.questions) {
      if (q.askFirst || !_askable(q) || !_namesPossibleCause(q)) continue;
      return AskQuestion(q.id);
    }
    return _outcome();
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

  /// Not answered and not unsure. A question that is not a screening
  /// question has no `ask_if`: the constructor refuses a table where one has.
  bool _askable(Question q) =>
      !held.containsKey(q.id) && !unsure.contains(q.id);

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

  /// No answer rules out a cause in the emergency band or a must-not-miss
  /// one, whatever a row says.
  bool _protected(Differential d) =>
      d.band == UrgencyBand.emergency || d.mustNotMiss;

  int _supportOf(Differential d) => _support[d.id] ?? 0;

  /// Whether the rows that hold are enough for emergency-band cause [d] to
  /// give the emergency outcome: two or more of its supporting rows, or one
  /// when no two of them could hold together (#180). One answer is not
  /// enough while the table has a second question about the cause: a row may
  /// support by absence, and nothing tells that from a danger sign.
  bool _enoughForEmergency(Differential d) {
    if (d.band != UrgencyBand.emergency) return false;
    final holding = _supportOf(d);
    return holding >= 2 || (holding == 1 && !_twoCouldHold(d.id));
  }

  /// Whether two of the rows that name [causeId] in `supports` could hold
  /// together. Every row of the table counts, also one an answer held or a
  /// "not sure" has put out of reach, so the result is the same at every
  /// step of an interview.
  ///
  /// A row is not checked against the bank here: one that names a question
  /// the table does not have, or an answer its question does not have, can
  /// never hold and is still counted, so its cause could be left needing two
  /// rows where only one can hold. This relies on `parseGeneratedTable`,
  /// which lets no such row through (its check 3).
  bool _twoCouldHold(String causeId) {
    final rows = [
      for (final row in table.evidence)
        if (row.supports.contains(causeId)) row,
    ];
    for (final (i, a) in rows.indexed) {
      for (final b in rows.skip(i + 1)) {
        if (_agree(a, b)) return true;
      }
    }
    return false;
  }

  /// The band is emergency when enough rows hold for an emergency-band
  /// cause. Otherwise it starts at the floor and moves only to a more urgent
  /// band: that of a supported cause not in the emergency band, and "see a
  /// doctor today" for a supported emergency-band cause, which then has too
  /// few rows for more. So no outcome is below the floor, and one answer
  /// that points at an emergency cause is never less than "see a doctor
  /// today". Never `capped`: there is no cap.
  EngineOutcome _outcome() {
    final ranked = _ranked();
    var band = _emergency ? UrgencyBand.emergency : floor;
    for (final d in _possible) {
      if (_supportOf(d) == 0) continue;
      band = band.moreUrgent(
        d.band == UrgencyBand.emergency ? UrgencyBand.seeDoctorToday : d.band,
      );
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
      possibleCauseIds: _names(ranked),
    );
  }

  /// The causes the card may name (D9; #188): the possible causes an answer
  /// supports, in the order of [ranked], then the possible causes that no
  /// answer supports, that are outside the emergency band and that no row
  /// that holds rules out, in table order. The first three.
  ///
  /// The names after the supported ones have nothing behind them but the
  /// table listing them.
  ///
  /// When that gives fewer than two: no names when no cause is supported.
  /// When one is, the names of before #188, the first three of [ranked] and
  /// none when fewer than two causes are possible, so nobody who had names
  /// then loses them. Only there is a cause named that no answer supports
  /// and that is in the emergency band, or that a row rules out.
  List<String> _names(List<Differential> ranked) {
    final supported = [
      // [ranked] has every supported cause before any unsupported one.
      for (final d in ranked)
        if (_supportOf(d) > 0) d.id,
    ];
    final names = [
      ...supported,
      for (final d in _possible)
        if (_supportOf(d) == 0 &&
            d.band != UrgencyBand.emergency &&
            !_spokenAgainst.contains(d.id))
          d.id,
    ];
    if (names.length >= 2) return List.unmodifiable(names.take(3));
    if (supported.isEmpty || ranked.length < 2) return const [];
    return List.unmodifiable(ranked.take(3).map((d) => d.id));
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

/// No question is given two answers between rows [a] and [b], so one set of
/// answers could make both hold.
bool _agree(Evidence a, Evidence b) =>
    a.when.entries.every((e) => (b.when[e.key] ?? e.value) == e.value);
