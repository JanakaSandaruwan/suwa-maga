// The script checks on a Gemini-written table's text (#160): the Unicode
// tables behind them, the rule for malformed Sinhala and Tamil, and that the
// rule passes the Sinhala and Tamil text the app already shows.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/redflags/normalize.dart';
import 'package:suwa_maga/gemini/table_script.dart';

const _si = AppLanguage.si;
const _ta = AppLanguage.ta;

/// The two blocks, and a consonant and a vowel sign of each to build with.
const _blocks = {
  _si: (from: 0x0D80, to: 0x0DFF, letter: 0x0D9A, sign: 0x0DD2),
  _ta: (from: 0x0B80, to: 0x0BFF, letter: 0x0B95, sign: 0x0BBF),
};

String _char(int rune) => String.fromCharCode(rune);

String _hex(int rune) =>
    'U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')}';

/// Every string under a `si` or `ta` key of [json], by language: the text
/// itself, or each string of a list (the synonyms and red-flag patterns,
/// which are the words patients type).
void _collect(Object? json, Map<AppLanguage, List<String>> into) {
  switch (json) {
    case final Map<String, Object?> map:
      for (final MapEntry(:key, :value) in map.entries) {
        final strings = switch (key) {
          'si' => into[_si]!,
          'ta' => into[_ta]!,
          _ => null,
        };
        if (strings != null && value is String) {
          strings.add(value);
        } else if (strings != null && value is List<Object?>) {
          strings.addAll(value.whereType<String>());
        } else {
          _collect(value, into);
        }
      }
    case final List<Object?> list:
      for (final item in list) {
        _collect(item, into);
      }
    default:
      break;
  }
}

void main() {
  group('the hand-written tables agree with the Unicode data of the Dart '
      'runtime, for every code point of the block:', () {
    final unassigned = RegExp(r'\p{Cn}', unicode: true);
    final letter = RegExp(r'\p{L}', unicode: true);
    final mark = RegExp(r'\p{M}', unicode: true);
    final number = RegExp(r'\p{N}', unicode: true);

    for (final MapEntry(key: language, value: block) in _blocks.entries) {
      test(language.name, () {
        var letters = 0;
        var marks = 0;
        var gaps = 0;
        for (var rune = block.from; rune <= block.to; rune++) {
          final char = _char(rune);
          final alone = malformedScript(char, language);
          final afterLetter = malformedScript(
            '${_char(block.letter)}$char',
            language,
          );
          final beforeSign = malformedScript(
            '$char${_char(block.sign)}',
            language,
          );
          final reason = _hex(rune);

          if (unassigned.hasMatch(char)) {
            gaps++;
            expect(alone, contains('has not assigned'), reason: reason);
            expect(afterLetter, contains('has not assigned'), reason: reason);
            expect(hasSomethingToRead(char, language), isFalse, reason: reason);
          } else if (mark.hasMatch(char)) {
            // A sign: wrong alone, right on a letter.
            marks++;
            expect(alone, contains('no letter before it'), reason: reason);
            expect(afterLetter, isNull, reason: reason);
            expect(hasSomethingToRead(char, language), isFalse, reason: reason);
          } else if (letter.hasMatch(char)) {
            // A letter: right alone, and a sign may follow it.
            letters++;
            expect(alone, isNull, reason: reason);
            expect(beforeSign, isNull, reason: reason);
            expect(hasSomethingToRead(char, language), isTrue, reason: reason);
          } else {
            // A digit or a symbol: right alone, and no sign may follow it.
            expect(alone, isNull, reason: reason);
            expect(beforeSign, contains('no letter before it'), reason: reason);
            expect(
              hasSomethingToRead(char, language),
              number.hasMatch(char),
              reason: reason,
            );
          }
        }
        // The checks above ran on every kind.
        expect(letters, greaterThan(30));
        expect(marks, greaterThan(10));
        expect(gaps, greaterThan(20));
      });
    }
  });

  group('the vowels written in two parts', () {
    test('are the ones normalize.dart folds, and no others', () {
      String pairs(AppLanguage language) =>
          [for (final pair in twoPartVowels(language)) pair.map(_hex).join('+')]
              .join(' ');

      expect(pairs(_si), 'U+0DD9+U+0DCF U+0DD9+U+0DDF');
      expect(pairs(_ta), 'U+0BC6+U+0BBE U+0BC7+U+0BBE U+0BC6+U+0BD7');
      expect(twoPartVowels(AppLanguage.en), isEmpty);
    });

    test('pass as one code point and as their parts', () {
      // Every vowel sign that normalize.dart writes as more than one part.
      for (final MapEntry(key: language, value: block) in _blocks.entries) {
        var composed = 0;
        for (var rune = block.from; rune <= block.to; rune++) {
          final parts = normalizeForMatching(_char(rune));
          if (parts.runes.length < 2) continue;
          composed++;
          final base = _char(block.letter);
          expect(malformedScript('$base${_char(rune)}', language), isNull);
          expect(
            malformedScript('$base$parts', language),
            isNull,
            reason: '${_hex(rune)} as ${parts.runes.map(_hex).join(' ')}',
          );
        }
        // Sinhala: U+0DDA, U+0DDC, U+0DDD, U+0DDE. Tamil: the letter U+0B94
        // and the signs U+0BCA, U+0BCB, U+0BCC.
        expect(composed, 4, reason: language.name);
      }
    });

    test('pass with the last part typed after a composed one', () {
      // U+0DDD is U+0DDC and the virama.
      expect(malformedScript('ක\u{0DDC}\u{0DCA}', _si), isNull);
    });
  });

  group('malformed Sinhala and Tamil:', () {
    test('two vowel signs on one letter', () {
      for (final (language, text, naming) in [
        // The fault of the recorded Sinhala reply.
        (_si, 'ව\u{0DD6}\u{0DD3}ද', 'U+0DD3'),
        // The same sign twice.
        (_si, 'ක\u{0DD2}\u{0DD2}', 'U+0DD2'),
        // The parts of a two-part vowel the wrong way round.
        (_si, 'ක\u{0DCF}\u{0DD9}', 'U+0DD9'),
        // A third sign on a two-part vowel.
        (_si, 'ක\u{0DDC}\u{0DD2}', 'U+0DD2'),
        (_si, 'ක\u{0DD9}\u{0DCF}\u{0DDF}', 'U+0DDF'),
        (_ta, 'க\u{0BBE}\u{0BBF}', 'U+0BBF'),
        (_ta, 'க\u{0BCA}\u{0BBE}', 'U+0BBE'),
        (_ta, 'க\u{0BBE}\u{0BC6}', 'U+0BC6'),
      ]) {
        expect(
          malformedScript(text, language),
          'holds two vowel signs on one letter: $naming',
          reason: text.runes.map(_hex).join(' '),
        );
      }
    });

    test('a sign with no letter before it', () {
      for (final (language, text, naming) in [
        (_si, '\u{0DD2}ක', 'U+0DD2'),
        (_si, 'ක \u{0DCA}', 'U+0DCA'),
        (_si, '3\u{0DD9}', 'U+0DD9'),
        (_si, 'DVT\u{0DCA}', 'U+0DCA'),
        (_si, '(\u{0D82})', 'U+0D82'),
        (_si, 'ක\u{0DEA}\u{0DD2}', 'U+0DD2'),
        (_ta, '\u{0BCD}', 'U+0BCD'),
        (_ta, 'க, \u{0BBE}', 'U+0BBE'),
        (_ta, '\u{0B82}க', 'U+0B82'),
      ]) {
        expect(
          malformedScript(text, language),
          'holds a sign with no letter before it: $naming',
          reason: text.runes.map(_hex).join(' '),
        );
      }
    });

    test('a code point Unicode has not assigned', () {
      for (final (language, rune) in [
        (_si, 0x0D80),
        (_si, 0x0D84),
        (_si, 0x0DB2),
        (_si, 0x0DD5),
        (_si, 0x0DFF),
        (_ta, 0x0B80),
        (_ta, 0x0B84),
        (_ta, 0x0B91),
        (_ta, 0x0BC9),
        (_ta, 0x0BFF),
      ]) {
        expect(
          malformedScript(
            '${_char(_blocks[language]!.letter)}${_char(rune)}',
            language,
          ),
          'holds a code point Unicode has not assigned: ${_hex(rune)}',
        );
      }
    });

    test('but not the ways the scripts do join letters and signs', () {
      for (final text in [
        // Conjuncts and the repaya, written with the zero-width joiner.
        'ශ්\u{200D}රී ලංකාව',
        'ප්\u{200D}රදේශය',
        'ව්\u{200D}යායාමය',
        'අර්\u{200D}ථය',
        // The anusvara after a vowel sign, and the visarga.
        'සිංහල',
        'දුඃඛ',
        // A vowel sign and the virama after it: the long vowel as typed.
        'වේදනාව',
      ]) {
        expect(malformedScript(text, _si), isNull, reason: text);
      }
      for (final text in [
        'ஸ்ரீ',
        'க்ஷ',
        // The aytham is a letter, and starts loan words.
        'ஃபோன்',
        'கால்\u{200C}வலி',
        'மூச்சு விட மிகவும் சிரமமாக இருக்கிறது',
      ]) {
        expect(malformedScript(text, _ta), isNull, reason: text);
      }
    });

    test('passes over everything that is not the script\'s own', () {
      expect(malformedScript('Take 2 **now**\n<b>', _si), isNull);
      expect(malformedScript('ක\u{0DD2}\u{0DD2}', AppLanguage.en), isNull);
      // Tamil signs are not looked at in Sinhala text, nor the other way.
      expect(malformedScript('\u{0BBE}', _si), isNull);
      expect(malformedScript('\u{0DD2}', _ta), isNull);
    });
  });

  group(
    'the rule passes the Sinhala and Tamil text the app already shows:',
    () {
      /// Checks every string and fails naming the place of the first fault.
      void expectWellFormed(Map<AppLanguage, List<String>> texts) {
        for (final MapEntry(key: language, value: strings) in texts.entries) {
          // Not vacuous: the strings are there and are in the script.
          expect(strings, isNotEmpty, reason: language.name);
          expect(
            strings.where((s) => hasSomethingToRead(s, language)),
            isNotEmpty,
            reason: language.name,
          );
          for (final (i, text) in strings.indexed) {
            expect(
              malformedScript(text, language),
              isNull,
              reason: '${language.name} string $i',
            );
          }
        }
      }

      test(
        'the reviewed content: every si and ta string of the built bundle',
        skip: File('assets/content.json').existsSync()
            ? false
            : 'app/assets/content.json is not built: run tools/bundle',
        () {
          final texts = {_si: <String>[], _ta: <String>[]};
          _collect(
            jsonDecode(File('assets/content.json').readAsStringSync()),
            texts,
          );

          // The two reviewed tables, the red flags, the tips, the
          // not-covered card and every synonym: 3,138 Sinhala strings and
          // 5,379 Tamil ones when this was written.
          expect(texts[_si]!.length, greaterThan(1000));
          expect(texts[_ta]!.length, greaterThan(1000));
          expectWellFormed(texts);
        },
      );

      test('the app\'s own strings: every value of app_si.arb and '
          'app_ta.arb', () {
        List<String> values(String locale) {
          final arb = jsonDecode(
            File('lib/l10n/app_$locale.arb').readAsStringSync(),
          ) as Map<String, Object?>;
          return [
            for (final MapEntry(:key, :value) in arb.entries)
              if (!key.startsWith('@') && value is String) value,
          ];
        }

        expectWellFormed({_si: values('si'), _ta: values('ta')});
      });

      test('the Sinhala and Tamil terms of content/banned-terms.yaml', () {
        final texts = {_si: <String>[], _ta: <String>[]};
        // The banned list is reviewed content that is not in the bundle.
        for (final line in File(
          '../content/banned-terms.yaml',
        ).readAsLinesSync()) {
          if (RegExp(r'[\u{0D80}-\u{0DFF}]', unicode: true).hasMatch(line)) {
            texts[_si]!.add(line);
          }
          if (RegExp(r'[\u{0B80}-\u{0BFF}]', unicode: true).hasMatch(line)) {
            texts[_ta]!.add(line);
          }
        }

        expectWellFormed(texts);
      });
    },
  );

  group('something to read', () {
    test('is a letter of the language or a digit', () {
      for (final (language, text) in [
        (AppLanguage.en, 'a'),
        (AppLanguage.en, 'É'),
        (AppLanguage.en, '7'),
        (_si, 'ඔ'),
        (_si, '(3)'),
        (_si, '\u{0DE9}'),
        (_ta, 'ஆ'),
        (_ta, '1-3'),
        (_ta, '\u{0BE9}'),
      ]) {
        expect(hasSomethingToRead(text, language), isTrue, reason: text);
      }
    });

    test('is not punctuation, signs, joiners or another script\'s letters', () {
      for (final (language, text) in [
        (AppLanguage.en, ''),
        (AppLanguage.en, '?!'),
        (AppLanguage.en, ' - '),
        (AppLanguage.en, 'ඔව්'),
        (_si, '...'),
        (_si, '\u{200D}\u{200D}'),
        (_si, '\u{0DCA}\u{0DD2}'),
        (_si, 'DVT'),
        (_si, 'ஆம்'),
        (_ta, '\u{0BCD}'),
        (_ta, 'yes'),
      ]) {
        expect(hasSomethingToRead(text, language), isFalse, reason: text);
      }
    });
  });
}
