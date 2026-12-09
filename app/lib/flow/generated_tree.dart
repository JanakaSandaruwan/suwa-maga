import '../core/contracts/contracts.dart';
import '../gemini/generated_presentation.dart';
import '../gemini/generated_table.dart';
import '../generated/generated_table_evaluator.dart';

/// A Gemini-written table made ready for one interview: the presentation the
/// screens and the card builder read, and the engine that runs Gemini's
/// questions. For a problem with no reviewed table (#161) it is made by
/// [GeneratedTree.from]; for one that has a reviewed table, after that
/// table's danger check (#176), by [GeneratedTree.afterDangerCheck].
///
/// Nothing here calls a model. The table has already passed every check of
/// `parseGeneratedTable`; this turns it into the contract's types.
class GeneratedTree {
  GeneratedTree._(this.presentation, this.engine);

  /// Converts [table] and gives it its evaluator.
  ///
  /// - **No screening questions** (#203): the table holds Gemini's questions
  ///   and no others, so none of the reviewed screening questions is asked.
  ///   Janaka, 9 Dec 2026: "Remove asking safety questions. no need to ask
  ///   them". The red-flag rules have run on the patient's words, and on the
  ///   answers the reading of them filled, before the tree was asked for;
  ///   from here on they have no reviewed id to fire on, so a danger sign
  ///   reaches the emergency card only through the evaluator's rows.
  /// - **The table keeps its own bands:** it is converted with the least
  ///   urgent band as the floor, which changes none. The floor that counts is
  ///   the evaluator's, the not-covered card's band: no outcome is less
  ///   urgent than that card, whatever the table says.
  /// - **Service:** the not-covered card's, for every cause.
  /// - **Marked:** the presentation is `aiWritten`, so every screen that
  ///   shows its words says who wrote them, and the possible-causes line is
  ///   on (D9). `generatedPresentation` sets neither, so this copies its
  ///   result with both set.
  ///
  /// [label] is what the check screen's "Main problem" line shows: app text,
  /// never the model's.
  ///
  /// The evaluator (`GeneratedTableEvaluator`, #169) asks Gemini's questions,
  /// with no question cap, and never ends below its floor. Its class doc says when it gives the emergency band.
  ///
  /// Throws [ArgumentError] when the content gives the conversion nothing to
  /// work with, such as a blank not-covered service, or when the evaluator
  /// refuses the table. The flow treats that like any other failure: the
  /// not-covered card.
  factory GeneratedTree.from(
    GeneratedTable table, {
    required ContentBundle content,
    required LocalizedText label,
  }) {
    final notCovered = content.notCovered;
    final converted = generatedPresentation(
      table,
      floor: UrgencyBand.selfCare,
      service: notCovered.service,
      screening: const [],
      label: label,
    );
    final presentation = Presentation(
      id: converted.id,
      reviewedBy: converted.reviewedBy,
      label: converted.label,
      hint: converted.hint,
      questionCap: converted.questionCap,
      differentials: converted.differentials,
      questions: converted.questions,
      evidence: converted.evidence,
      otherCommonCauses: converted.otherCommonCauses,
      showPossibleCauses: true,
      aiWritten: true,
    );
    return GeneratedTree._(
      presentation,
      GeneratedTableEvaluator(presentation, floor: notCovered.band),
    );
  }

  /// Converts [table], written for a problem that has the reviewed table
  /// [reviewed], after that table's danger check has run (#176).
  ///
  /// - **No screening round.** The evaluator is given Gemini's questions
  ///   and no others, and asks none of [reviewed]'s. Since #212 the danger
  ///   check asks none of them either: it reads only the reviewed answers
  ///   the patient's words filled.
  /// - **The answers are carried.** [presentation] is what the screens and
  ///   the card builder read: every question of [reviewed] as it is, then
  ///   Gemini's. So the check screen plays back the reviewed answers with
  ///   the rest, each can be fixed there, the doctor summary lists them, and
  ///   every reviewed question the danger check reads is in the bank.
  ///   A question is Gemini's when its id starts with `generatedIdPrefix`,
  ///   which no reviewed id does.
  /// - **Floor:** "see a doctor today", or the not-covered card's band if
  ///   that is more urgent. No cause of a reviewed table outside the
  ///   emergency band is more urgent than this. An emergency comes from the
  ///   red-flag rules, from the danger check on the reviewed answers the
  ///   patient's words filled (rarely: it settles an emergency only once
  ///   every screening question has an answer), or from Gemini's own rows:
  ///   since #212 the danger check asks no question, so an emergency of
  ///   [reviewed] that none of those finds is missed.
  /// - **Service, the marks and the possible causes:** as in
  ///   [GeneratedTree.from].
  /// - **The label and the hint** are [reviewed]'s: the patient chose that
  ///   problem, or their words were read as it.
  ///
  /// [engine] runs Gemini's questions only. It reads an [EngineInput] made
  /// for [presentation], whose id is the converted table's own, and takes
  /// from it only the answers to its own questions. The danger check and the
  /// red-flag rules stay the flow's to run, on every answer, before it.
  ///
  /// Throws [ArgumentError] as [GeneratedTree.from] does. The flow then goes
  /// on from [reviewed].
  factory GeneratedTree.afterDangerCheck(
    GeneratedTable table, {
    required ContentBundle content,
    required Presentation reviewed,
  }) {
    final notCovered = content.notCovered;
    final written = generatedPresentation(
      table,
      floor: UrgencyBand.selfCare,
      service: notCovered.service,
      screening: const [],
      label: reviewed.label,
      hint: reviewed.hint,
    );
    return GeneratedTree._(
      Presentation(
        id: written.id,
        reviewedBy: written.reviewedBy,
        label: written.label,
        hint: written.hint,
        questionCap: reviewed.questionCap + written.questions.length,
        differentials: written.differentials,
        questions: [...reviewed.questions, ...written.questions],
        evidence: written.evidence,
        otherCommonCauses: written.otherCommonCauses,
        showPossibleCauses: true,
        aiWritten: true,
      ),
      GeneratedTableEvaluator(
        written,
        floor: UrgencyBand.seeDoctorToday.moreUrgent(notCovered.band),
      ),
    );
  }

  /// What the screens and the card builder read: after a danger check, the
  /// reviewed table's questions, then Gemini's; for a problem with no
  /// reviewed table, Gemini's alone.
  final Presentation presentation;

  /// Runs the questions Gemini wrote, and no other table.
  final DifferentialEngine engine;
}
