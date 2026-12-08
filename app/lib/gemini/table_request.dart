import '../core/contracts/common.dart';

/// Everything a table request may carry to the model (X1, X2): the patient's
/// words for the problem, the language, the age band and the sex. Nothing
/// else: no name, phone number, email, uid, profile id, device id, year of
/// birth or history, and no question bank, since there is none to send.
///
/// Adding a field is a change a person reviews, as for `ExtractionRequest`.
class TableRequest {
  const TableRequest({
    required this.problem,
    required this.language,
    required this.ageBand,
    required this.sex,
  });

  /// The patient's own words for the problem, sent as they are: the typed
  /// text, or the transcript of a clip. The caller runs the red-flag matcher
  /// on them before asking for a table, as it does before an extraction (E3).
  final String problem;

  /// The app language, which the table is written in.
  final AppLanguage language;
  final AgeBand ageBand;
  final Sex sex;
}
