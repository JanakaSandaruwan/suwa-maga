import 'common.dart';
import 'content_bundle.dart';
import 'differential_engine.dart';

/// Builds the cards the patient reads, from reviewed content and directory
/// rows only (D3, D5). Same inputs, same card (T4).
abstract interface class CardBuilder {
  /// The outcome card for an [EngineOutcome] in [presentation].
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
  });

  final UrgencyBand band;
  final String service;

  /// Directory rows offering [service] (D5).
  final List<Facility> facilities;
  final LocalizedText? likelyTest;

  /// Never empty (D6).
  final List<LocalizedText> warningSigns;

  /// What the patient told us, for the doctor (D7). Symptoms only.
  final List<SummaryLine> summary;

  /// The names in the possible-causes line (D9): two or three different
  /// names, never one, shown behind a tap with the disclaimer. Each is
  /// content: the labels of the causes the engine returned, then the
  /// presentation's other common causes, which never show without a cause's
  /// label. Empty unless the presentation sets `show_possible_causes`, and
  /// always empty on a card in the emergency band and on the not-covered
  /// card. The emergency card has no such field.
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
