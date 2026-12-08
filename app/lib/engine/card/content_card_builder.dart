import '../../core/contracts/contracts.dart';

/// Builds the cards from the content bundle only: reviewed text from the
/// presentation and the not-covered content, facility details from directory
/// rows (D3, D5). Same inputs, same card (T4).
class ContentCardBuilder implements CardBuilder {
  /// Builds whatever the content holds, so [emergency] always works (E1–E3).
  /// A card that would have no warning signs throws instead (D6).
  ContentCardBuilder(this.content, {this.emergencyService = 'etu'});

  final ContentBundle content;

  /// The directory service type of an emergency unit, listed on the emergency
  /// card.
  final String emergencyService;

  @override
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  }) => OutcomeCard(
    band: result.band,
    service: result.service,
    facilities: _facilities(result.service),
    likelyTest: result.likelyTest,
    warningSigns: _warningSigns(result.warningSigns),
    summary: _summary(presentation.questions, answers),
    possibleCauses: _possibleCauses(presentation, result),
    capped: result.capped,
  );

  /// Never carries possible causes (D9).
  @override
  OutcomeCard notCovered({
    Presentation? presentation,
    Map<String, String> answers = const {},
  }) {
    final card = content.notCovered;
    return OutcomeCard(
      band: card.band,
      service: card.service,
      facilities: _facilities(card.service),
      likelyTest: card.likelyTest,
      warningSigns: _warningSigns(card.warningSigns),
      summary: _summary(presentation?.questions ?? _allQuestions(), answers),
      notCovered: true,
    );
  }

  /// [EmergencyCard] has no possible causes at all (D9).
  @override
  EmergencyCard emergency(RedFlagRule? rule) => EmergencyCard(
    reason: rule?.reason,
    facilities: _facilities(emergencyService),
  );

  /// Directory rows offering [service], in directory order (D5).
  List<Facility> _facilities(String service) => List.unmodifiable(
    content.directory.where((f) => f.serviceTypes.contains(service)),
  );

  /// Never empty (D6): if [signs] is, the not-covered card's reviewed warning
  /// signs stand in. Throws [StateError] if those are empty too: the bundler
  /// rejects such content, and a card without warning signs must not show.
  List<LocalizedText> _warningSigns(List<LocalizedText> signs) {
    final shown = signs.isNotEmpty ? signs : content.notCovered.warningSigns;
    if (shown.isEmpty) {
      throw StateError('A card needs warning signs (D6)');
    }
    return List.unmodifiable(shown);
  }

  /// What the patient told us, for the doctor (D7): each answered question's
  /// short label and the chosen answer's label, in file order. Symptoms only:
  /// no cause, band or test. Pairs not in the bank are left out.
  List<SummaryLine> _summary(
    Iterable<Question> questions,
    Map<String, String> answers,
  ) => List.unmodifiable([
    for (final q in questions)
      if (answers[q.id] case final id?)
        if (q.answer(id) case final answer?)
          SummaryLine(question: q.label, answer: answer.label),
  ]);

  /// Every question in the bundle, first definition of each id, in file order.
  /// Question ids are global, so any presentation's definition will do.
  List<Question> _allQuestions() {
    final seen = <String>{};
    return [
      for (final p in content.presentations)
        for (final q in p.questions)
          if (seen.add(q.id)) q,
    ];
  }

  /// The names in the possible-causes line (D3, D9): only when the
  /// presentation switches the line on, and only two or three different
  /// names, because one name alone would read as a conclusion. Never in the
  /// emergency band, where the card reads like the emergency card.
  ///
  /// First the labels of the engine's possible-cause ids, in the engine's
  /// order, each name once: causes of one disease share a label. Then the
  /// presentation's other common causes, which the table does not test for,
  /// to three names in all. An other common cause never shows without a
  /// cause's label before it: with no cause to name there is no line. They
  /// are added here and nowhere else, so taking `other_common_causes` out of
  /// a pathway leaves the line with the causes' names alone.
  List<LocalizedText> _possibleCauses(
    Presentation presentation,
    EngineOutcome result,
  ) {
    if (!presentation.showPossibleCauses) return const [];
    if (result.band == UrgencyBand.emergency) return const [];
    // A set that keeps the order names were added in.
    final names = <LocalizedText>{
      for (final id in result.possibleCauseIds)
        if (presentation.differential(id) case final cause?) cause.label,
    };
    if (names.isEmpty) return const [];
    names.addAll(presentation.otherCommonCauses);
    if (names.length < 2) return const [];
    return List.unmodifiable(names.take(3));
  }
}
