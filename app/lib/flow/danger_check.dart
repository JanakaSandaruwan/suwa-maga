import '../core/contracts/contracts.dart';

/// The band every cause outside the emergency band has in the danger check's
/// copy of a table: the one right below emergency. Never shown: the danger
/// check only says "emergency" or "not an emergency".
const dangerCheckBand = UrgencyBand.seeDoctorToday;

/// [content] as the danger check of #176 reads it: each reviewed table with
/// one thing left to find out, whether to go to hospital now
/// ([dangerCheckTable]). Everything else in the bundle is as it was.
///
/// The reviewed engine over this bundle is the danger check. No rule of the
/// engine is changed, and nothing under `lib/engine/` is: it walks a table
/// that asks for less. Since #212 the flow asks none of the questions it
/// would ask: it runs it only on the reviewed answers there are, for an
/// emergency they already settle.
ContentBundle dangerCheckContent(ContentBundle content) => ContentBundle(
  contentVersion: content.contentVersion,
  redFlags: content.redFlags,
  presentations: [
    for (final table in content.presentations)
      dangerCheckTable(table, service: content.notCovered.service),
  ],
  notCovered: content.notCovered,
  tipTopics: content.tipTopics,
  tips: content.tips,
  directory: content.directory,
  model: content.model,
  bannedTerms: content.bannedTerms,
);

/// A copy of the reviewed [table] in which only the emergency band is still
/// to be settled (#176). Two changes, and no other:
///
/// 1. **One band and one service** for every cause that is not in the
///    emergency band: [dangerCheckBand] and [service]. The engine asks on
///    while an answer could change the card's band or service (its rule 5).
///    With these causes alike, no answer about them can.
/// 2. **No row rules such a cause out.** The ids of those causes are taken
///    out of every row's `rules_out`; a row keeps the emergency causes it
///    rules out, its `when` and its `supports`. Without this the engine
///    would still ask every question that can rule a milder cause out while
///    an emergency cause is left, and afterwards the questions that could
///    leave no cause at all: most of the table, which is what the
///    Gemini-written questions are asked instead of.
///
/// What the reviewed engine then does with the copy:
///
/// - It asks the table's screening questions first, in file order, as
///   always (its rule 3).
/// - Then only a question whose answer could rule out an emergency cause
///   still left, or a gate on the way to one, in the engine's own order.
///   Every row that rules an emergency cause out is in the copy unchanged,
///   so an emergency cause is ruled out here by exactly the answers that
///   rule it out in [table].
/// - It stops with an outcome in the emergency band when an emergency cause
///   is left and the card is settled, no such question is open, or the
///   question cap is reached, as in [table].
/// - It stops with an outcome in [dangerCheckBand] once every emergency
///   cause is ruled out. That outcome's warning signs are those of every
///   cause of [table] outside the emergency band that applies to the
///   patient, whole and in file order: reviewed text, and none taken off by
///   an answer, since the questions that would narrow them are not asked.
///   The outcome's service, likely test and possible causes are not used.
/// - `NotCovered` only when no cause applies to the patient at all.
///
/// The causes keep their ids, labels, warning signs, likely tests and who
/// they apply to; the questions and the question cap are [table]'s.
Presentation dangerCheckTable(Presentation table, {required String service}) {
  final emergency = {
    for (final cause in table.differentials)
      if (cause.band == UrgencyBand.emergency) cause.id,
  };
  return Presentation(
    id: table.id,
    reviewedBy: table.reviewedBy,
    label: table.label,
    hint: table.hint,
    questionCap: table.questionCap,
    differentials: [
      for (final cause in table.differentials)
        if (emergency.contains(cause.id))
          cause
        else
          Differential(
            id: cause.id,
            label: cause.label,
            mustNotMiss: cause.mustNotMiss,
            band: dangerCheckBand,
            service: service,
            likelyTest: cause.likelyTest,
            warningSigns: cause.warningSigns,
            ageBands: cause.ageBands,
            sexes: cause.sexes,
          ),
    ],
    questions: table.questions,
    evidence: [
      for (final row in table.evidence)
        Evidence(
          when: row.when,
          supports: row.supports,
          rulesOut: [
            for (final id in row.rulesOut)
              if (emergency.contains(id)) id,
          ],
        ),
    ],
    showPossibleCauses: table.showPossibleCauses,
    otherCommonCauses: table.otherCommonCauses,
  );
}
