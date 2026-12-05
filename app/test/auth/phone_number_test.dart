import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/auth/phone_number.dart';

void main() {
  test('takes a Sri Lankan mobile number however it is typed', () {
    for (final typed in [
      '0771234567',
      '077 123 4567',
      '077-123-4567',
      '771234567',
      '+94771234567',
      '+94 77 123 4567',
      '94771234567',
      '0094 77 123 4567',
      ' (077) 123 4567 ',
    ]) {
      expect(sriLankanMobile(typed), '+94771234567', reason: typed);
    }
  });

  test('refuses what an SMS cannot reach', () {
    for (final typed in [
      '',
      '07712345',
      '07712345678',
      '0112345678', // a Colombo landline
      '+447700900123', // not Sri Lankan
      '077 123 456a',
      'my number',
    ]) {
      expect(sriLankanMobile(typed), isNull, reason: typed);
    }
  });

  test('shows the number back in groups', () {
    expect(displayMobile('+94771234567'), '+94 77 123 4567');
  });
}
