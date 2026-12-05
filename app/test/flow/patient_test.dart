import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/flow/patient.dart';

void main() {
  test('age bands, with the under-5 and 65 boundaries on the side that '
      'escalates earlier (R5)', () {
    expect(
      {
        for (final age in [0, 4, 5, 6, 17, 18, 64, 65, 90])
          age: ageBandFor(age),
      },
      {
        0: AgeBand.under5,
        4: AgeBand.under5,
        5: AgeBand.under5,
        6: AgeBand.age5To17,
        17: AgeBand.age5To17,
        18: AgeBand.age18To64,
        64: AgeBand.age18To64,
        65: AgeBand.age65Plus,
        90: AgeBand.age65Plus,
      },
    );
  });

  test('from the profile: the band, the sex and the age, never the name or '
      'year of birth (X2)', () {
    final patient = Patient.fromProfile(
      const Profile(name: 'Nimal Perera', birthYear: 1959, sex: Sex.male),
      year: 2026,
    );

    expect(patient.ageBand, AgeBand.age65Plus);
    expect(patient.sex, Sex.male);
    expect(patient.age, 67);
  });

  test('with no profile, an adult and no age for the profile line', () {
    expect(Patient.fallback.ageBand, AgeBand.age18To64);
    expect(Patient.fallback.age, isNull);
  });
}
