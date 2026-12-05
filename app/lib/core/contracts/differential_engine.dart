import 'common.dart';

/// Walks a presentation's differential table (T3). Plain code; the model never
/// picks a question, a branch or a cause. Red flags are checked before this,
/// by `RedFlagMatcher`.
///
/// Rules, matching docs/architecture.md:
/// 1. Start from the causes whose `applies_to` matches the age band and sex.
/// 2. Each evidence row whose `when` holds drops its `rules_out` causes and
///    gives its `supports` causes a point. Points never change a band.
/// 3. If every cause is ruled out, return [NotCovered].
/// 4. Ask unanswered `ask_first` questions first, in file order.
/// 5. Stop with an [EngineOutcome] when every remaining cause shares band and
///    service, when no unanswered question whose `ask_if` holds could rule out
///    a remaining cause, or at the question cap (`capped`, C11).
/// 6. Otherwise ask a question that could rule out a remaining must-not-miss
///    cause; failing that, the one whose worst answer leaves the fewest
///    causes. Ties go to file order. Never a question whose `ask_if` fails.
///
/// Pure: the same [EngineInput] always gives the same [EngineStep] (T4). No
/// clock, randomness or network.
abstract interface class DifferentialEngine {
  EngineStep next(EngineInput input);
}

class EngineInput {
  const EngineInput({
    required this.presentationId,
    required this.answers,
    required this.ageBand,
    required this.sex,
  });

  final String presentationId;

  /// Answers so far: question id to answer id. Uncertain answers are left out
  /// rather than guessed (C6).
  final Map<String, String> answers;
  final AgeBand ageBand;
  final Sex sex;
}

sealed class EngineStep {
  const EngineStep();
}

/// Ask this question next.
final class AskQuestion extends EngineStep {
  const AskQuestion(this.questionId);

  final String questionId;
}

/// Stop asking. [band] is the most urgent band among the causes left.
/// [service] and [likelyTest] come from the lead cause in that band:
/// must-not-miss first, then most points, then file order. [warningSigns]
/// are every remaining cause's, without repeats (D2, D4, D6).
final class EngineOutcome extends EngineStep {
  const EngineOutcome({
    required this.band,
    required this.service,
    required this.warningSigns,
    this.likelyTest,
    this.possibleCauseIds = const [],
    this.capped = false,
  });

  final UrgencyBand band;
  final String service;
  final LocalizedText? likelyTest;
  final List<LocalizedText> warningSigns;

  /// At most three, and only when two or more causes remain (D9): must-not-miss
  /// first, then points, then file order. The card builder shows them only if
  /// the presentation sets `show_possible_causes`.
  final List<String> possibleCauseIds;

  /// True when the question cap ended the interview (C11).
  final bool capped;
}

/// No cause in the table fits: show the not-covered card (C10).
final class NotCovered extends EngineStep {
  const NotCovered();
}
