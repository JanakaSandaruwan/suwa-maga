import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
        as Map<String, Object?>;

Set<String> _messageKeys(Map<String, Object?> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  final en = _arb('en');

  test('Sinhala and Tamil have exactly the English keys (L1)', () {
    for (final locale in ['si', 'ta']) {
      final arb = _arb(locale);
      expect(arb['@@locale'], locale);
      expect(_messageKeys(arb), _messageKeys(en), reason: 'app_$locale.arb');
    }
  });

  test('every key has a feature prefix and a description', () {
    for (final key in _messageKeys(en)) {
      expect(key, matches(RegExp(r'^[a-z]+_[a-z0-9_]+$')), reason: key);
      final meta = en['@$key'];
      expect(meta, isA<Map<String, Object?>>(), reason: '@$key');
      expect((meta as Map)['description'], isA<String>(), reason: '@$key');
    }
  });

  test('keys are in alphabetical order, so parallel edits merge cleanly', () {
    for (final locale in ['en', 'si', 'ta']) {
      final keys = _messageKeys(_arb(locale)).toList();
      expect(keys, [...keys]..sort(), reason: 'app_$locale.arb');
    }
  });

  test('language names are written in their own script (L2)', () {
    for (final locale in ['en', 'si', 'ta']) {
      final arb = _arb(locale);
      expect(arb['language_english'], 'English');
      expect(arb['language_sinhala'], 'සිංහල');
      expect(arb['language_tamil'], 'தமிழ்');
    }
  });
}
