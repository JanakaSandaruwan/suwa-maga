import '../../core/contracts/contracts.dart';

/// Builds the cards from the content bundle only: reviewed text from the
/// presentation and the not-covered content, facility details from directory
/// rows (D3, D5). Same inputs, same card (T4).
///
/// The one card that also holds words from outside the bundle is the card
/// after a Gemini-written table (#161): see [outcome].
class ContentCardBuilder implements CardBuilder {
  /// Builds whatever the content holds, so [emergency] always works (E1–E3).
  /// A card that would have no warning signs throws instead (D6).
  ContentCardBuilder(this.content, {this.emergencyService = 'etu'});

  final ContentBundle content;

  /// The directory service type of an emergency unit, listed on the emergency
  /// card.
  final String emergencyService;

  /// For a presentation that is [Presentation.aiWritten], the card of
  /// [_afterGeneratedTable].
  @override
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  }) => presentation.aiWritten
      ? _afterGeneratedTable(presentation, result, answers)
      : OutcomeCard(
          band: result.band,
          service: result.service,
          facilities: _facilities(result.service),
          likelyTest: result.likelyTest,
          warningSigns: _warningSigns(result.warningSigns),
          summary: _summary(presentation.questions, answers),
          possibleCauses: _possibleCauses(presentation, result),
          capped: result.capped,
        );

  /// Never carries possible causes (D9). After a Gemini-written table the
  /// summary may hold its question labels, so the card says who wrote them.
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
      aiWritten: presentation?.aiWritten ?? false,
    );
  }

  /// The card after a Gemini-written table (#161): the not-covered card,
  /// which is reviewed, with the table's own words added apart from it.
  ///
  /// - **Band:** the more urgent of the outcome's and the not-covered
  ///   card's, so never below that card's, whatever ran the table.
  /// - **Where to go:** the not-covered card's service and its directory
  ///   rows. No likely test.
  /// - **Warning signs:** the not-covered card's, whole and first, in
  ///   [OutcomeCard.warningSigns]. The table's own go in
  ///   [OutcomeCard.aiWarningSigns], each once, and none whose text one of
  ///   the reviewed signs already has.
  /// - **Possible causes:** the table's labels, under the same rules as any
  ///   presentation's ([_possibleCauses]).
  ///
  /// The flow shows the emergency card for an outcome in the emergency band.
  /// Should one reach here all the same, the card is in that band, names the
  /// emergency unit, and holds no warning sign or name the table wrote.
  OutcomeCard _afterGeneratedTable(
    Presentation presentation,
    EngineOutcome result,
    Map<String, String> answers,
  ) {
    final reviewed = _warningSigns(content.notCovered.warningSigns);
    final band = result.band.moreUrgent(content.notCovered.band);
    final emergency = band == UrgencyBand.emergency;
    final service = emergency ? emergencyService : content.notCovered.service;
    final written = <LocalizedText>[];
    if (!emergency) {
      for (final sign in result.warningSigns) {
        final shown =
            written.contains(sign) ||
            reviewed.any(
              (r) => r.en == sign.en || r.si == sign.si || r.ta == sign.ta,
            );
        if (!shown) written.add(sign);
      }
    }
    return OutcomeCard(
      band: band,
      service: service,
      facilities: _facilities(service),
      warningSigns: reviewed,
      aiWarningSigns: List.unmodifiable(written),
      summary: _summary(presentation.questions, answers),
      possibleCauses: emergency
          ? const []
          : _possibleCauses(presentation, result),
      capped: result.capped,
      aiWritten: true,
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
