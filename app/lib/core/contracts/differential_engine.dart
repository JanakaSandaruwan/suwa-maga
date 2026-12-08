import 'common.dart';

/// Walks a presentation's differential table (T3). Plain code; the model never
/// picks a question, a branch or a cause. Red flags are checked before this,
/// by `RedFlagMatcher`.
///
/// Rules, matching docs/architecture.md:
/// 1. Start from the causes whose `applies_to` matches the age band and sex.
/// 2. Each evidence row whose `when` holds drops its `rules_out` causes and
///    gives its `supports` causes a point. Points never change a band.
/// 3. Ask unanswered `ask_first` questions whose `ask_if` holds first, in file
///    order, even when every cause is already ruled out, so screening
///    questions are never skipped. Questions in [EngineInput.unsure] are
///    never asked again.
/// 4. If every cause is ruled out, return [NotCovered] (C10).
/// 5. Stop with an [EngineOutcome] when no question is open, when the
///    emergency card is settled (below), or when
///    [EngineInput.questionsShown] reaches the question cap (`capped`, C11).
///    A question is open when it is unanswered, not unsure, its `ask_if`
///    holds, and either one of its answers could rule out a remaining cause
///    through an evidence row not contradicted by the answers held, or it is
///    a gate on the way to such a question. `ask_if` gates are followed to
///    any depth: the gates on a question's way are the unanswered questions
///    its `ask_if` names, and the unanswered questions theirs name, and so on.
///    A gate already answered, by tap or by extraction, isn't followed
///    further. The way is open only when every gate on it can be given the
///    answer it is needed with, all at once: none answered otherwise, unsure
///    or needed with two answers. So a question that waits on two unanswered
///    gates puts both on its way. When every remaining cause shares band and
///    service, the only answers that could change that are ones that rule
///    out every remaining cause, which gives [NotCovered]. So a question is
///    open then only if one of its answers is needed to rule out every
///    remaining cause, or it is a gate on the way to a question whose answer
///    is. An answer is needed when it is in such a row, other rows agreeing
///    with that one and with the answers held rule out the rest, and without
///    that answer a remaining cause would stay. Rows agree only when one set
///    of answers makes them all hold by button: their pairs, the answers
///    held, and the answers the gates on the way to each of their questions
///    are needed with, to any depth, with no question given two answers and
///    none unsure. Those gate answers count as evidence too. So two rows
///    whose questions need one gate answered two ways never agree. With no
///    such question, the engine stops on the shared band and service. At the
///    cap, whatever the bands, the engine checks whether answers still
///    possible could leave no cause: whether rows that agree with one another
///    and with the answers held rule out every remaining cause. If they
///    could, rule 7 weighs the not-covered card.
///    The emergency card is settled when some remaining cause is in the
///    emergency band, every remaining emergency-band cause has the same
///    service and the same likely test, and no rows that agree with one
///    another and with the answers held (as defined above) rule them all out.
///    Then no answer could change the card's band, service or test: the
///    emergency band is the most urgent, and whichever of those causes leads
///    gives the same service and test. Later answers could only narrow the
///    warning signs (D6), of which stopping leaves a superset, lengthen the
///    doctor summary (D7), and change the possible-cause ids, which an
///    emergency-band card never shows (D9). So the engine stops, even with
///    questions still open. This is checked before the cap, so the outcome
///    is not `capped`, even at or past the cap: the cap didn't end the
///    interview. Screening questions (rule 3) still come first. Only the
///    emergency band: on lower bands the questions still narrow the warning
///    signs (D6) and the possible causes (D9). While rows that agree could
///    still rule out every remaining emergency-band cause, or those causes
///    differ in service or likely test, nothing changes: every open question
///    stays open and rule 6 orders them.
/// 6. Otherwise choose among the open questions towards a remaining
///    must-not-miss cause if there are any, else among all open questions;
///    within that group take the one whose worst answer leaves the fewest
///    causes. Ties go to file order. An open question is towards a
///    must-not-miss cause when one of its answers could rule one out, as in
///    rule 5, or it is a gate on the way to a question that could, at any
///    depth, with the way followed as in rule 5 (#70). So a must-not-miss
///    question behind gates is reached before questions about milder causes
///    use up the cap. The group only orders the open questions: it never adds
///    or drops one. A question that can only add points is never chosen.
/// 7. Build the [EngineOutcome] from the causes left. The band is the most
///    urgent among them, never a less urgent one, which is also how the cap
///    routes to the more cautious band (C11). Service and likely test come
///    from the lead cause in that band: must-not-miss first, then most
///    points, then file order (D4). Warning signs are every remaining
///    cause's, without repeats (D6). Possible-cause ids, at most three (D9):
///    in the lead-cause order, the first cause of each label, since causes
///    of one disease share a label ([Differential.label]) and the line shows
///    a name once; and none when fewer than two names would show, counting
///    the presentation's other common causes, which the card builder adds
///    after them and which the engine never picks or returns
///    ([Presentation.otherCommonCauses]). When the cap ended the interview and
///    answers still possible could leave no cause (rule 5), the not-covered
///    card could still have followed (C10), so the outcome weighs it: the
///    band is the more urgent of the causes' band and the not-covered
///    card's; if the not-covered band is more urgent, service and likely test
///    come from the not-covered content; warning signs are the remaining
///    causes' and then the not-covered card's, without repeats; and there
///    are no possible-cause ids. It is still an [EngineOutcome], `capped`,
///    never [NotCovered], which would claim no cause fits.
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
    required this.questionsShown,
    this.unsure = const {},
  });

  final String presentationId;

  /// Answers so far, tapped or extracted: question id to answer id. Uncertain
  /// extractions are left out rather than guessed (C6).
  final Map<String, String> answers;
  final AgeBand ageBand;
  final Sex sex;

  /// Question screens shown so far, re-asks included; the cap counts these
  /// (C11). Answers extracted for questions never shown don't count. The
  /// flow keeps the count, so the engine stays pure.
  final int questionsShown;

  /// Questions the patient couldn't answer: "I am not sure", or still
  /// uncertain after being asked again (C6). Never asked again, and they
  /// give no evidence.
  final Set<String> unsure;
}

sealed class EngineStep {
  const EngineStep();
}

/// Ask this question next.
final class AskQuestion extends EngineStep {
  const AskQuestion(this.questionId);

  final String questionId;
}

/// Stop asking, with what the card says (rule 7). [band] is the most urgent
/// band among the causes left. [service] and [likelyTest] come from the lead
/// cause in that band: must-not-miss first, then most points, then file
/// order. [warningSigns] are every remaining cause's, without repeats (D2,
/// D4, D6). When the cap ended the interview and answers still possible
/// could leave no cause, the not-covered card is weighed as well: its band if
/// more urgent, with its service and likely test; its warning signs added;
/// and no possible causes.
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

  /// The causes the possible-causes line may name (D9): at most three, no two
  /// with the same label, must-not-miss first, then points, then file order.
  /// Of the causes left that share a label, only the first in that order is
  /// here. None when fewer than two names would show: these causes' labels
  /// and the presentation's other common causes, which are never in this
  /// list. So one id alone is here only where the presentation lists an
  /// other common cause to show beside it. None when the not-covered card is
  /// weighed (rule 7). The card builder shows them only if the presentation
  /// sets `show_possible_causes`.
  final List<String> possibleCauseIds;

  /// True when the question cap ended the interview (C11).
  final bool capped;
}

/// No cause in the table fits: show the not-covered card (C10).
final class NotCovered extends EngineStep {
  const NotCovered();
}
