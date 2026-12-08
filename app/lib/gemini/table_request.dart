import '../core/contracts/common.dart';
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
  /// Reviewed text only: see [KnownAnswer].
  final List<KnownAnswer> known;

  /// The patient's test results: read from a report photo or typed by the
  /// patient, each in its standard unit and inside its bounds
  /// ([standardValue]), and the dengue NS1 result. Null, or with nothing in
  /// it, when there are none.
  ///
  /// The type can say a test, a number, a unit and a yes or no. It has no
  /// text, so a name, a date, a hospital or a report number cannot be put in
  /// it. The refused results it lists are not sent.
  final ReportValues? testValues;
}

/// One question the app has already asked, with the answer chosen: the two
/// texts the patient read, in the language they read them in.
///
/// **Reviewed text only.** [question] is a question's text and [answer] the
/// label of the choice the patient tapped, both from the content bundle.
/// Never the patient's own words: a typed or spoken answer is sent to an
/// extraction, which maps it onto a choice, and the choice's label goes
/// here. The only words of the patient's own in a table request are
/// [TableRequest.problem].
///
/// The type cannot check that: both are text. Whoever builds one passes
/// reviewed content and nothing else, and the review of that change checks
/// it (#163, #176).
class KnownAnswer {
  const KnownAnswer({required this.question, required this.answer});

  final String question;
  final String answer;
}
