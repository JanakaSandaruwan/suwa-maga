import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'translations.dart' as translations;

void main() {
  group('on sample ARB files', () {
    late Directory dir;

    void write(String locale, Map<String, Object?> arb) =>
        File('${dir.path}/app_$locale.arb').writeAsStringSync(jsonEncode(arb));

    setUp(() {
      dir = Directory.systemTemp.createTempSync('t13_arb_');
      write('en', {
        '@@locale': 'en',
        'common_call_1990': '1990',
        '@common_call_1990': {'description': 'The number.'},
        'emergency_reason': 'You told us about {reason}.',
        '@emergency_reason': {
          'description': 'Why.',
          'placeholders': {
            'reason': {'type': 'String'},
          },
        },
        'home_title': 'How do you feel today?',
        '@home_title': {'description': 'The opening question.'},
        'tips_title': 'Health tips',
        '@tips_title': {'description': 'Tips screen.'},
      });
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('lists English copies, not translations or same-in-every-language '
        'keys', () {
      write('si', {
        '@@locale': 'si',
        'common_call_1990': '1990',
        'emergency_reason': '[si] {reason}',
        'home_title': 'How do you feel today?',
        'tips_title': '[si] tips',
      });

      final left = translations.untranslated('si', dir: dir.path);

      expect(left.map((u) => u.key), ['home_title']);
      expect(left.single.english, 'How do you feel today?');
      expect(left.single.description, 'The opening question.');
      expect(
        translations.listing(['si'], dir: dir.path),
        'locale\tkey\tenglish\tdescription\n'
        'si\thome_title\tHow do you feel today?\tThe opening question.',
      );
    });

    test('finds a placeholder a translation lost', () {
      write('ta', {
        '@@locale': 'ta',
        'common_call_1990': '1990',
        'emergency_reason': '[ta] no reason here',
        'home_title': '[ta] { reason }',
        'tips_title': '[ta] tips',
      });

      expect(translations.missingPlaceholders('ta', dir: dir.path), [
        'emergency_reason: {reason}',
      ]);
    });
  });

  group('the app\'s ARB files', () {
    final en = translations.readArb('en');

    for (final locale in translations.translatedLocales) {
      test('$locale keeps every placeholder', () {
        expect(translations.missingPlaceholders(locale), isEmpty);
      });

      test('$locale is marked Untranslated exactly while it holds English '
          'copies (L5)', () {
        final status = translations.readArb(locale)['@@x-status'];
        if (translations.untranslated(locale).isEmpty) {
          expect(status, isNot(startsWith('Untranslated')));
        } else {
          expect(status, startsWith('Untranslated'));
          // It names the keys that are meant to equal the English, so a
          // translator leaves them alone.
          for (final key in translations.sameInEveryLanguage) {
            expect(status, contains(key));
          }
        }
      });
    }

    test('every same-in-every-language key exists', () {
      expect(en.keys, containsAll(translations.sameInEveryLanguage));
    });
  });
}
