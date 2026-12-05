import '../core/contracts/contracts.dart';

/// Who the assessment is for, as far as the flow needs: the age band and sex
/// that the red-flag matcher, the engine and the model get (X2), and the age
/// for the check screen's profile line. Never the name or year of birth.
class Patient {
  const Patient({required this.ageBand, required this.sex, this.age});

  /// From the profile (P2), in [year]. Only the year of birth is known, so
  /// [age] is the age reached this year and the band follows [ageBandFor].
  factory Patient.fromProfile(Profile profile, {required int year}) {
    final age = year - profile.birthYear;
    return Patient(ageBand: ageBandFor(age), sex: profile.sex, age: age);
  }

  /// Until a profile exists (T12 builds the profile store), an adult woman.
  /// Female rather than male, so causes the clinician limits to women stay
  /// in the differential. No profile line is shown for it.
  static const fallback = Patient(ageBand: AgeBand.age18To64, sex: Sex.female);

  final AgeBand ageBand;
  final Sex sex;

  /// Null for [fallback]: the check screen then shows no profile line.
  final int? age;
}

/// The band for [age], the age reached this year. The patient may still be a
/// year younger, so at the under-5 and 65 boundaries the band is the one that
/// escalates earlier (R5): 5 counts as under 5, and 65 as 65 and over.
AgeBand ageBandFor(int age) {
  if (age <= 5) return AgeBand.under5;
  if (age < 18) return AgeBand.age5To17;
  if (age < 65) return AgeBand.age18To64;
  return AgeBand.age65Plus;
}
