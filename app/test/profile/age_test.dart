import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/profile/age.dart';

void main() {
  const year = 2026;

  test('a year of birth is between 120 years ago and this year', () {
    expect(birthYears(year), (first: 1906, last: 2026));
  });

  test('pregnancy is asked of women aged 12 to 55 this year (P2)', () {
    for (final age in [12, 30, 55]) {
      expect(
        pregnancyRelevant(Sex.female, year - age, year: year),
        isTrue,
        reason: 'woman of $age',
      );
      expect(
        pregnancyRelevant(Sex.male, year - age, year: year),
        isFalse,
        reason: 'man of $age',
      );
    }
    for (final age in [0, 11, 56, 80]) {
      expect(
        pregnancyRelevant(Sex.female, year - age, year: year),
        isFalse,
        reason: 'woman of $age',
      );
    }
  });
}
