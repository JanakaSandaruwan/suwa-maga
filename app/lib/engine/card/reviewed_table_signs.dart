import '../../core/contracts/contracts.dart';

/// The warning signs a Gemini-written table adds to a card (#161): [written],
/// each once, and none whose text one of the [reviewed] signs already has in
/// any of the three languages. A generated sign holds one language's words
/// in all three, so it is compared with each.
List<LocalizedText> writtenSignsApart(
  List<LocalizedText> written,
  List<LocalizedText> reviewed,
) {
  final apart = <LocalizedText>[];
  for (final sign in written) {
    final shown =
        apart.contains(sign) ||
        reviewed.any(
          (r) => r.en == sign.en || r.si == sign.si || r.ta == sign.ta,
        );
    if (!shown) apart.add(sign);
  }
  return List.unmodifiable(apart);
}

/// [card], the card after a Gemini-written table, for a problem that has a
/// reviewed table whose danger check ran first (#176): the same card with
/// that table's warning signs in front of its own reviewed ones.
///
/// `CardBuilder.outcome` gives the card after a Gemini-written table the
/// not-covered card's warning signs, because a problem with no table has no
/// others. Here there is a reviewed table too, and [reviewed] are its signs
/// as the danger check's outcome gives them: those of every cause outside
/// the emergency band that applies to the patient. The card gets both lists,
/// because neither holds the other: a table's list lacks some of the
/// not-covered card's signs, and the not-covered card is what a patient
/// whom none of the table's causes fits gets today.
///
/// - **Reviewed signs,** in [OutcomeCard.warningSigns], which the screen
///   shows first: [reviewed], whole and in that order, then each of [card]'s
///   own signs (the not-covered card's) that is not already among them, in
///   their order. A sign is the same sign only when it reads the same in all
///   three languages, and none shows twice. So the card never has fewer
///   reviewed warning signs than the not-covered card, and none that card
///   has is missing.
/// - **Gemini's:** [written], the signs of the engine outcome the card was
///   built from, sorted apart again against that whole list
///   ([writtenSignsApart]), in [OutcomeCard.aiWarningSigns].
/// - Everything else is [card]'s: the band, the service and its directory
///   rows, no likely test, the summary, the possible causes and the marks.
///
/// [card] is returned as it is when it is not such a card (not
/// [OutcomeCard.aiWritten], or the not-covered card), when it is in the
/// emergency band, where it holds no sign Gemini wrote, and when [reviewed]
/// is empty: then the not-covered card's signs stay, so a card never shows
/// without reviewed warning signs (D6).
OutcomeCard withReviewedTableSigns(
  OutcomeCard card, {
  required List<LocalizedText> reviewed,
  required List<LocalizedText> written,
}) {
  if (!card.aiWritten || card.notCovered) return card;
  if (card.band == UrgencyBand.emergency || reviewed.isEmpty) return card;
  final signs = <LocalizedText>[];
  for (final sign in [...reviewed, ...card.warningSigns]) {
    if (!signs.contains(sign)) signs.add(sign);
  }
  return OutcomeCard(
    band: card.band,
    service: card.service,
    facilities: card.facilities,
    likelyTest: card.likelyTest,
    warningSigns: List.unmodifiable(signs),
    aiWarningSigns: writtenSignsApart(written, signs),
    summary: card.summary,
    possibleCauses: card.possibleCauses,
    capped: card.capped,
    aiWritten: true,
  );
}
