import '../core/contracts/common.dart';
import '../core/contracts/content_bundle.dart';
import 'generated_table.dart';

/// Starts every cause, question and answer id a Gemini-written table brings
/// into the app, so none can equal a reviewed id.
///
/// Red-flag rules key on question ids (`when: {chest_pain: "yes"}`), and
/// Gemini is as likely as a clinician to call a question `chest_pain`. Without
/// the prefix that generated question would fire the reviewed rule, or take
/// the place of the reviewed screening question with the same id.
///
/// The leading underscore is what makes it certain rather than a convention:
/// `tools/bundle` accepts only ids that start with a lower-case letter or a
/// digit, so no id in the content bundle can start with `_`. If that rule
/// ever changes, this prefix changes with it. [generatedPresentation] also
/// refuses a screening question that carries the prefix.
const generatedIdPrefix = '_gen_';

/// The id of every converted table. Like the ids inside it, no reviewed
/// presentation can have it.
const generatedPresentationId = '${generatedIdPrefix}table';

/// What a converted table's `reviewedBy` says (T2). The field is never empty,
/// and never claims a review.
const generatedReviewedBy =
    'Not reviewed: written by Gemini for one patient and checked only by '
    'code. No clinician and no translator has read it.';

/// Turns a checked [table] into the contract's [Presentation], so the
/// existing differential engine can walk it. The engine still picks every
/// question and the outcome (T3), and the same table and answers always give
/// the same questions and outcome (T4).
///
/// - **Ids.** Every cause, question and answer id gets [generatedIdPrefix],
///   in the evidence rows too.
/// - **Screening first.** [screening], the reviewed `ask_first` questions,
///   come first and unchanged, so the engine asks them before any generated
///   question and the red-flag matcher still sees their reviewed ids.
/// - **The floor.** Each cause's band becomes the more urgent of its own and
///   [floor], and its service is [service]. The engine's outcome band is the
///   most urgent among the causes left, so no answer set can end below
///   [floor], whatever the evidence rows rule out. A row that wrongly rules
///   out a dangerous cause can lower the outcome to the floor and no further.
///   Pass the not-covered card's band and service: when every cause is ruled
///   out the engine returns `NotCovered`, which is that card.
/// - **Text.** A [LocalizedText] needs `en`, `si` and `ta`, and the table has
///   one language, so each generated string goes into all three: asking for
///   another language returns the same words, never a translation. The
///   contract says a [LocalizedText] is never written by a model; for this
///   presentation that is no longer true, and #161 changes that line.
/// - **No likely test**, and the possible-causes line stays off (D9): the
///   cause labels are Gemini's, not a clinician's.
/// - **The question cap** is the number of questions, so it never cuts the
///   interview short on its own; asking one again counts against it (C11).
/// - `reviewedBy` is [generatedReviewedBy].
///
/// [label] and [hint] are the home-screen texts a [Presentation] must have.
/// A generated table is not a home-screen choice, so the caller passes
/// reviewed text; [hint] is [label] when left out.
///
/// Throws [ArgumentError] when the caller's own arguments are wrong: a blank
/// [service], or a [screening] question that is not `ask_first`, is listed
/// twice, carries [generatedIdPrefix], or waits (`ask_if`) on a question that
/// is not in [screening], which the engine could then never ask.
Presentation generatedPresentation(
  GeneratedTable table, {
  required UrgencyBand floor,
  required String service,
  required List<Question> screening,
  required LocalizedText label,
  LocalizedText? hint,
}) {
  if (service.trim().isEmpty) {
    throw ArgumentError.value(service, 'service', 'Name a service');
  }
  final screeningIds = <String>{};
  for (final question in screening) {
    if (!question.askFirst) {
      throw ArgumentError.value(
        question.id,
        'screening',
        'Not an ask_first question',
      );
    }
    if (!screeningIds.add(question.id)) {
      throw ArgumentError.value(question.id, 'screening', 'Listed twice');
    }
    final ids = [question.id, for (final a in question.answers) a.id];
    if (ids.any((id) => id.startsWith(generatedIdPrefix))) {
      throw ArgumentError.value(
        question.id,
        'screening',
        'A reviewed id starts with $generatedIdPrefix',
      );
    }
  }
  for (final question in screening) {
    if (!question.askIf.keys.every(screeningIds.contains)) {
      throw ArgumentError.value(
        question.id,
        'screening',
        'Waits on a question that is not passed in',
      );
    }
  }

  return Presentation(
    id: generatedPresentationId,
    reviewedBy: generatedReviewedBy,
    label: label,
    hint: hint ?? label,
    questionCap: screening.length + table.questions.length,
    differentials: [
      for (final cause in table.causes)
        Differential(
          id: _generated(cause.id),
          label: _inEveryLanguage(cause.label),
          mustNotMiss: cause.mustNotMiss,
          band: cause.band.moreUrgent(floor),
          service: service,
          warningSigns: [
            for (final sign in cause.warningSigns) _inEveryLanguage(sign),
          ],
        ),
    ],
    questions: [
      ...screening,
      for (final question in table.questions)
        Question(
          id: _generated(question.id),
          text: _inEveryLanguage(question.text),
          label: _inEveryLanguage(question.label),
          answers: [
            for (final answer in question.answers)
              AnswerOption(
                id: _generated(answer.id),
                label: _inEveryLanguage(answer.label),
              ),
          ],
        ),
    ],
    evidence: [
      for (final row in table.evidence)
        Evidence(
          when: {_generated(row.questionId): _generated(row.answerId)},
          supports: [for (final id in row.supports) _generated(id)],
          rulesOut: [for (final id in row.rulesOut) _generated(id)],
        ),
    ],
  );
}

String _generated(String id) => '$generatedIdPrefix$id';

LocalizedText _inEveryLanguage(String text) =>
    LocalizedText(en: text, si: text, ta: text);
