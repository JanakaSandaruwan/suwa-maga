import '../core/contracts/common.dart';
import '../core/contracts/content_bundle.dart';
import 'report_values.dart';

/// Everything a table request may carry to the model (X1, X2): the patient's
/// words for the problem, the language, the age band and the sex; and since
/// #164 two optional parts, [known] and [testValues]. Nothing else: no name,
/// phone number, email, uid, profile id, device id, year of birth or history,
/// and no question bank, since there is none to send.
///
/// With neither optional part, the request is what it was before #164, to
/// the byte.
///
/// Adding a field is a change a person reviews, as for `ExtractionRequest`.
class TableRequest {
  const TableRequest({
    required this.problem,
    required this.language,
    required this.ageBand,
    required this.sex,
    this.known = const [],
    this.testValues,
  });

  /// The patient's own words for the problem, sent as they are: the typed
  /// text, or the transcript of a clip. The caller runs the red-flag matcher
  /// on them before asking for a table, as it does before an extraction (E3).
  final String problem;

  /// The app language, which the table is written in.
  final AppLanguage language;
  final AgeBand ageBand;
  final Sex sex;

  /// What is already known: the reviewed questions the app has asked this
  /// patient, each with the answer they chose, so the table does not ask
  /// them again. Empty when none was asked.
  ///
  /// Each is made by [KnownAnswer.of] from a question and one of its
  /// answers, never from a text the caller wrote.
  final List<KnownAnswer> known;

  /// The patient's test results: read from a report photo or typed by the
  /// patient, each in its standard unit and inside its bounds
  /// ([standardValue]), and the dengue NS1 result. Null, or with nothing in
  /// it, when there are none.
  ///
  /// The type can say a test, a number, a unit and a yes or no. It has no
  /// text, so a name, a date, a hospital or a report number cannot be put in
  /// it. The refused results it lists are not sent, and neither are the
  /// number and unit each result was read as ([ReportValue.numberAsRead]):
  /// the request carries the standard value only.
  final ReportValues? testValues;
}

/// One question the app has already asked, with the answer chosen: the two
/// texts the patient read, in the language they read them in.
///
/// **Made one way only,** by [KnownAnswer.of], from a [Question] and one of
/// its own [AnswerOption]s: [question] is that question's text and [answer]
/// the label of that choice. There is no other constructor, so a caller
/// cannot hand over a text of its own: not the patient's typed or spoken
/// words, and not a name (the review of #181, finding 4). A typed or spoken
/// answer is sent to an extraction, which maps it onto a choice, and the
/// choice goes here. The only words of the patient's own in a table request
/// are [TableRequest.problem].
///
/// What the type does not promise. [Question] and [AnswerOption] have public
/// constructors, so code that builds one by hand around a text of its own
/// gets that text through; nothing in the app does that. And the content
/// types also hold the questions of a generated table, whose text is
/// Gemini's, checked by `parseGeneratedTable` and read by no clinician: the
/// type takes those as it takes a reviewed question. Pass the reviewed
/// questions the patient answered; a change that passes any other is one a
/// person reviews (#163, #176).
final class KnownAnswer {
  const KnownAnswer._(this.question, this.answer);

  /// [question] as it reads in [language], with the label of [answer], the
  /// choice the patient made.
  ///
  /// The label is read from the question's own answer with that id, so the
  /// text sent is always one of the question's. Throws [ArgumentError] when
  /// the question has no answer with the id of [answer].
  factory KnownAnswer.of(
    Question question,
    AnswerOption answer,
    AppLanguage language,
  ) {
    final own = question.answer(answer.id);
    if (own == null) {
      throw ArgumentError.value(
        answer.id,
        'answer',
        'Not an answer of the question ${question.id}',
      );
    }
    return KnownAnswer._(question.text.of(language), own.label.of(language));
  }

  /// The question's text, in the language the patient read it in.
  final String question;

  /// The label of the answer chosen, in the same language.
  final String answer;
}
