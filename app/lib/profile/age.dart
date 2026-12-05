import '../core/contracts/common.dart';

// The profile keeps the year of birth only (P2). The age band the model and
// the red-flag rules get comes from it in the assessment flow
// (`Patient.fromProfile` in lib/flow/patient.dart, X2, R5).

/// The oldest a profile may be. Years of birth before this many years ago
/// are taken as typing mistakes.
const maxAge = 120;

/// The years of birth the profile accepts in [year]: no one older than
/// [maxAge], and no one born after this year.
({int first, int last}) birthYears(int year) =>
    (first: year - maxAge, last: year);

/// The youngest and oldest ages, reached this year, at which the profile asks
/// about pregnancy.
///
/// Wider than the usual 15 to 49 at both ends, so the question is asked
/// rather than missed. A clinician may narrow it. Nothing reads the answer in
/// M1: pregnancy changing the red flags is R6, in M2.
const pregnancyAges = (from: 12, to: 55);

/// Whether the profile asks about pregnancy for someone born in [birthYear],
/// in [year] ("a pregnancy flag where relevant", P2).
bool pregnancyRelevant(Sex sex, int birthYear, {required int year}) {
  final age = year - birthYear;
  return sex == Sex.female &&
      age >= pregnancyAges.from &&
      age <= pregnancyAges.to;
}
