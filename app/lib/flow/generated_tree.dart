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
  /// - **Screening first:** [reviewedScreening] of [content], unchanged, so
  ///   every reviewed screening question is asked before any of Gemini's and
  ///   the red-flag rules still see their reviewed ids.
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
  /// questions first and then Gemini's, with no question cap, and never ends
  /// below its floor. Its class doc says when it gives the emergency band.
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
      screening: reviewedScreening(content),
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
/// own (#161): every one the bundle carries.
///
/// The bundle carries screening questions only inside each presentation, as
/// that presentation's `ask_first` questions, and the presentations differ:
/// in M1 the cough table asks seven and the fever table nine, ten different
/// ones between them. The app does not know what a problem with no table
/// is, so it asks every reviewed danger question: each `ask_first` question
/// of each presentation, in bundle order, each id once, as the first
/// presentation that asks it first has it. A Gemini-written table cannot be
/// relied on to ask about a danger sign, or to end on the emergency card
/// for one answer about it; the reviewed questions and the red-flag rules
/// on their answers carry that.
///
/// A question that waits (`ask_if`) on a question outside this list is left
/// out, and so is one that waits on it, since neither could ever be asked.
///
/// Empty when the bundle has no presentation. The red-flag rules do not
/// depend on this list: they run on every answer, whatever was asked.
List<Question> reviewedScreening(ContentBundle content) {
  final byId = <String, Question>{};
  for (final presentation in content.presentations) {
    for (final question in presentation.questions) {
      if (question.askFirst) byId.putIfAbsent(question.id, () => question);
    }
  }
  final screening = byId.values.toList();
  // Until nothing more goes: a question may wait on one that went.
  while (true) {
    final ids = {for (final question in screening) question.id};
    final before = screening.length;
    screening.removeWhere((q) => !q.askIf.keys.every(ids.contains));
    if (screening.length == before) return screening;
  }
}
