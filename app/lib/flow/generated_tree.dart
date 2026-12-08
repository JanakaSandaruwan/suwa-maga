import '../core/contracts/contracts.dart';
import '../gemini/generated_presentation.dart';
import '../gemini/generated_table.dart';
import '../generated/generated_table_evaluator.dart';

/// A Gemini-written table made ready for one interview (#161): the
/// presentation the screens and the card builder read, and the engine that
/// runs it.
///
/// Nothing here calls a model. The table has already passed every check of
/// `parseGeneratedTable`; this turns it into the contract's types.
class GeneratedTree {
  GeneratedTree._(this.presentation, this.engine);

  /// Converts [table] and gives it its evaluator.
  ///
  /// - **Screening first:** [sharedScreening] of [content], unchanged, so the
  ///   reviewed screening questions are asked before any of Gemini's and the
  ///   red-flag rules still see their reviewed ids.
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
  /// The evaluator (`GeneratedTableEvaluator`, #169) asks the screening
  /// questions first and then Gemini's, with no question cap, gives the
  /// emergency band only when an answer supports an emergency-band cause,
  /// and otherwise never less than its floor.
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
      screening: sharedScreening(content),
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

  /// The converted table: the reviewed screening questions, then Gemini's.
  final Presentation presentation;

  /// Runs [presentation], and only it.
  final DifferentialEngine engine;
}

/// The reviewed screening questions asked before a Gemini-written table's
/// own (#161).
///
/// The bundle carries screening questions only inside each presentation, as
/// that presentation's `ask_first` questions, and the presentations differ:
/// in M1 the fever table asks nine and the cough table seven. A problem with
/// no table belongs to neither, so this takes the ones **every** reviewed
/// presentation asks first: the first presentation's `ask_first` questions,
/// in its order, that are `ask_first` in all the others too. A question that
/// waits (`ask_if`) on one left out is left out as well, since it could then
/// never be asked.
///
/// Empty when the bundle has no presentation. The red-flag rules do not
/// depend on this list: they run on every answer, whatever was asked.
List<Question> sharedScreening(ContentBundle content) {
  final presentations = content.presentations;
  if (presentations.isEmpty) return const [];
  final shared = [
    for (final question in presentations.first.questions)
      if (question.askFirst &&
          presentations.every(
            (p) => p.question(question.id)?.askFirst ?? false,
          ))
        question,
  ];
  // Until nothing more goes: a question may wait on one that went.
  while (true) {
    final ids = {for (final question in shared) question.id};
    final before = shared.length;
    shared.removeWhere((q) => !q.askIf.keys.every(ids.contains));
    if (shared.length == before) return shared;
  }
}
