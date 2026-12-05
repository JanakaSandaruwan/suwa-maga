import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/engine/redflags/normalize.dart';

void main() {
  group('normalizeForMatching', () {
    // (what it shows, input, expected)
    const cases = [
      // Latin script: case, spacing, punctuation.
      ('lower-cases Latin', 'Vomiting BLOOD', 'vomiting blood'),
      (
        'collapses spaces, tabs and newlines',
        '  chest \t\n pain  ',
        'chest pain',
      ),
      (
        'treats a non-breaking space as a space',
        'chest\u00A0pain',
        'chest pain',
      ),
      (
        'treats other Unicode spaces as a space',
        'chest\u2003\u3000pain',
        'chest pain',
      ),
      ('treats a zero-width space as a space', 'chest\u200Bpain', 'chest pain'),
      ('turns punctuation into a space', 'chest-pain,now!!', 'chest pain now'),
      (
        'turns symbols and emoji into a space',
        'chest pain \u{1F623} #help',
        'chest pain help',
      ),
      ('drops a straight apostrophe', "can't", 'cant'),
      ('drops a curly apostrophe', 'can\u2019t', 'cant'),
      ('drops a modifier-letter apostrophe', 'can\u02BCt', 'cant'),
      ('drops quotation marks', '\u2018chest pain\u2019', 'chest pain'),
      ('keeps digits', 'Fever 3 days', 'fever 3 days'),
      // Latin accents, as in romanised Sinhala and Tamil.
      ('drops a precomposed macron', 'L\u0113', 'le'),
      ('drops a combining macron', 'le\u0304', 'le'),
      (
        'drops ISO 15919 dots',
        'Ra\u1E6D\u1E6Dam va\u1E37i \u1E47',
        'rattam vali n',
      ),
      ('drops common European accents', 'Caf\u00E9 NA\u00CFVE', 'cafe naive'),
      // Invisible format characters.
      ('drops direction marks', '\u200Echest pain\u200F', 'chest pain'),
      ('drops a soft hyphen', 'bleed\u00ADing', 'bleeding'),
      ('drops a byte order mark', '\uFEFFchest pain', 'chest pain'),
    ];

    for (final (what, input, expected) in cases) {
      test(what, () => expect(normalizeForMatching(input), expected));
    }

    test('is empty for blank or punctuation-only text', () {
      const blanks = ['', '   ', '\n\t', '!?.,', '\u200D\u200C', '\u{1F623}'];
      for (final blank in blanks) {
        expect(normalizeForMatching(blank), isEmpty, reason: blank);
      }
    });
  });

  group('normalizeForMatching, Sinhala', () {
    test('ignores the zero-width joiner in a conjunct', () {
      // ප්\u200Dරමාණය with and without the joiner that makes the rakaransaya.
      const withJoiner = '\u0DB4\u0DCA\u200D\u0DBB\u0DB8\u0DCF\u0DAB\u0DBA';
      const withoutJoiner = '\u0DB4\u0DCA\u0DBB\u0DB8\u0DCF\u0DAB\u0DBA';
      expect(normalizeForMatching(withJoiner), withoutJoiner);
      expect(normalizeForMatching(withoutJoiner), withoutJoiner);
    });

    test('ignores the zero-width non-joiner', () {
      // හුස්ම with a non-joiner after the virama.
      expect(
        normalizeForMatching('\u0DC4\u0DD4\u0DC3\u0DCA\u200C\u0DB8'),
        '\u0DC4\u0DD4\u0DC3\u0DCA\u0DB8',
      );
    });

    // (vowel sign, one code point, the parts a keyboard may type)
    const twoWays = [
      ('ේ', '\u0DBD\u0DDA', '\u0DBD\u0DD9\u0DCA'),
      ('ො', '\u0DC4\u0DDC', '\u0DC4\u0DD9\u0DCF'),
      ('ෝ', '\u0DBB\u0DDD', '\u0DBB\u0DD9\u0DCF\u0DCA'),
      ('ෞ', '\u0D9A\u0DDE', '\u0D9A\u0DD9\u0DDF'),
    ];
    for (final (sign, composed, parts) in twoWays) {
      test('reads $sign typed either way as the same', () {
        expect(normalizeForMatching(composed), parts);
        expect(normalizeForMatching(parts), parts);
      });
    }

    test('keeps vowel signs and the virama', () {
      // ලේ (blood) is not ල; හුස්ම is not හුසම.
      expect(normalizeForMatching('ලේ'), isNot(normalizeForMatching('ල')));
      expect(
        normalizeForMatching('හුස්ම'),
        isNot(normalizeForMatching('හුසම')),
      );
    });

    test('leaves Sinhala text otherwise unchanged', () {
      expect(
        normalizeForMatching('  හුස්ම   ගන්න\nඅමාරුයි. '),
        'හුස්ම ගන්න අමාරුයි',
      );
    });
  });

  group('normalizeForMatching, Tamil', () {
    // (vowel sign, one code point, the two parts)
    const twoWays = [
      ('ொ', '\u0B95\u0BCA', '\u0B95\u0BC6\u0BBE'),
      ('ோ', '\u0BAA\u0BCB', '\u0BAA\u0BC7\u0BBE'),
      ('ௌ', '\u0BB5\u0BCC', '\u0BB5\u0BC6\u0BD7'),
      ('ஔ', '\u0B94', '\u0B92\u0BD7'),
    ];
    for (final (sign, composed, parts) in twoWays) {
      test('reads $sign typed either way as the same', () {
        expect(normalizeForMatching(composed), parts);
        expect(normalizeForMatching(parts), parts);
      });
    }

    test('keeps vowel signs and the pulli', () {
      expect(
        normalizeForMatching('வாந்தி'),
        isNot(normalizeForMatching('வந்தி')),
      );
      expect(
        normalizeForMatching('இரத்தம்'),
        isNot(normalizeForMatching('இரத்தம')),
      );
    });

    test('ignores zero-width joiners', () {
      // இரத்தம் with a joiner after the first pulli.
      expect(
        normalizeForMatching(
          '\u0B87\u0BB0\u0BA4\u0BCD\u200D\u0BA4\u0BAE\u0BCD',
        ),
        '\u0B87\u0BB0\u0BA4\u0BCD\u0BA4\u0BAE\u0BCD',
      );
    });

    test('leaves Tamil text otherwise unchanged', () {
      expect(normalizeForMatching('நெஞ்சு  வலி!'), 'நெஞ்சு வலி');
    });
  });

  test('normalising twice changes nothing', () {
    const samples = [
      "I CAN'T breathe!!",
      'L\u0113  vamane',
      '\u0DBD\u0DDA \u0DC0\u0DB8\u0DB1\u0DBA',
      '\u0DB4\u0DCA\u200D\u0DBB\u0DB8\u0DCF\u0DAB\u0DBA',
      '\u0B87\u0BB0\u0BA4\u0BCD\u0BA4\u0BAA\u0BCD\u0BAA\u0BCB\u0B95\u0BCD\u0B95\u0BC1',
      'mata\u00A0papuwe pain ekak \u{1F623}',
    ];
    for (final s in samples) {
      final once = normalizeForMatching(s);
      expect(normalizeForMatching(once), once, reason: s);
    }
  });

  group('isLatinWordCharAt', () {
    test('is true for Latin letters and ASCII digits', () {
      expect(isLatinWordCharAt('a', 0), isTrue);
      expect(isLatinWordCharAt('z9', 1), isTrue);
      expect(isLatinWordCharAt('\u00DF', 0), isTrue);
    });

    test('is false for spaces, Sinhala and Tamil', () {
      expect(isLatinWordCharAt(' ', 0), isFalse);
      expect(isLatinWordCharAt('\u0DBD', 0), isFalse);
      expect(isLatinWordCharAt('\u0DCA', 0), isFalse);
      expect(isLatinWordCharAt('\u0B87', 0), isFalse);
    });
  });
}
