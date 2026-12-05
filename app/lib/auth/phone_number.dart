/// A Sri Lankan mobile number in the form Firebase needs, E.164
/// (`+94771234567`), from the way a patient types it: `077 123 4567`,
/// `77 123 4567`, `+94 77 123 4567` or `0094 77 123 4567`, with or without
/// spaces and dashes. Null if it is not a mobile number, since only a mobile
/// gets the SMS.
String? sriLankanMobile(String typed) {
  var digits = typed.replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  }
  if (digits.startsWith('94')) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return RegExp(r'^7\d{8}$').hasMatch(digits) ? '+94$digits' : null;
}

/// A number from [sriLankanMobile] as the code step shows it back:
/// `+94 77 123 4567`.
String displayMobile(String e164) {
  final digits = e164.substring(3);
  return '+94 ${digits.substring(0, 2)} ${digits.substring(2, 5)} '
      '${digits.substring(5)}';
}
