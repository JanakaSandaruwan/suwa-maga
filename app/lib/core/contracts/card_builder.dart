import 'common.dart';
import 'content_bundle.dart';
import 'differential_engine.dart';

/// Builds the cards the patient reads, from reviewed content and directory
/// rows only (D3, D5). Same inputs, same card (T4).
///
/// One exception to "reviewed content only" (#161): the card after a
/// Gemini-written table ([Presentation.aiWritten]) also carries that table's
/// words, apart from the reviewed ones and marked ([OutcomeCard.aiWritten]).
abstract interface class CardBuilder {
  /// The outcome card for an [EngineOutcome] in [presentation].
  ///
  /// For a presentation that is [Presentation.aiWritten], the card is the
  /// not-covered card's with the table's words added to it: never less
  /// urgent than the not-covered band, the not-covered service and its
  /// directory rows, no likely test, and the not-covered warning signs whole
  /// in [OutcomeCard.warningSigns]. The table's own warning signs go in
  /// [OutcomeCard.aiWarningSigns], its cause labels in
  /// [OutcomeCard.possibleCauses] under the rules of D9, and
  /// [OutcomeCard.aiWritten] is true. The flow shows the emergency card, not
  /// this one, for an outcome in the emergency band.
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  });

  /// The card for answers no presentation covers (C10, D1).
  OutcomeCard notCovered({
    Presentation? presentation,
    Map<String, String> answers = const {},
  });

  /// The emergency card (R2, E2). [rule] is null when the patient opened it
  /// themselves. Works offline.
  EmergencyCard emergency(RedFlagRule? rule);
}

/// The outcome card, in reading order (D2): urgency, where to go, what to
/// bring, the likely test, when to worry.
class OutcomeCard {
  const OutcomeCard({
    required this.band,
    required this.service,
    required this.facilities,
    required this.warningSigns,
    required this.summary,
    this.likelyTest,
    this.possibleCauses = const [],
    this.capped = false,
    this.notCovered = false,
    this.aiWarningSigns = const [],
    this.aiWritten = false,
  });

  final UrgencyBand band;
  final String service;

  /// Directory rows offering [service] (D5).
  final List<Facility> facilities;
  final LocalizedText? likelyTest;

  /// Never empty (D6). Reviewed text on every card, also when [aiWritten].
  final List<LocalizedText> warningSigns;

  /// Warning signs Gemini wrote for this patient's problem (#161): the signs
  /// of the table's causes still possible, none of them also in
  /// [warningSigns]. No clinician and no translator has read them, and each
  /// holds one language's words in all three. The screen shows them after
  /// [warningSigns], apart from them, under words that say AI wrote them.
  /// Empty unless [aiWritten], and on a card in the emergency band.
  final List<LocalizedText> aiWarningSigns;

  /// True when the card follows a Gemini-written table (#161): AI wrote the
  /// questions about the problem, the labels in [summary] that come from
  /// them, [aiWarningSigns] and the names in [possibleCauses], and no doctor
  /// has checked any of them. The screen says so beside each. Everything
  /// else on the card is reviewed content, as on any other card.
  final bool aiWritten;

  /// What the patient told us, for the doctor (D7). Symptoms only.
  final List<SummaryLine> summary;

  /// The names in the possible-causes line (D9): two or three different
  /// names, never one, shown behind a tap with the disclaimer. Each is
  /// content: the labels of the causes the engine returned, then the
  /// presentation's other common causes, which never show without a cause's
  /// label. Empty unless the presentation sets `show_possible_causes`, and
  /// always empty on a card in the emergency band and on the not-covered
  /// card. The emergency card has no such field. When [aiWritten], the names
  /// are Gemini's, and the line says so.
  final List<LocalizedText> possibleCauses;
  final bool capped;
  final bool notCovered;
}

/// One answered question, e.g. "How long: 3 to 5 days".
class SummaryLine {
  const SummaryLine({required this.question, required this.answer});

  final LocalizedText question;
  final LocalizedText answer;
}

class EmergencyCard {
  const EmergencyCard({required this.facilities, this.reason});

  /// The red flag's reviewed reason text, or null.
  final LocalizedText? reason;

  /// Emergency units from the directory (D5).
  final List<Facility> facilities;
}
