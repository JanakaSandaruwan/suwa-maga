/// Text folding for red-flag matching (R3). Patterns and answers go through
/// the same function, so two spellings a patient would call the same compare
/// equal.
library;

/// Folds [text] for matching:
///
/// - Latin script is lower-cased and its accents dropped, so `Lē`, `LE` and
///   `le` are the same. Sinhala and Tamil have no case.
/// - Sinhala and Tamil vowel signs that Unicode writes two ways (one code
///   point, or the two parts a keyboard may type) become the two parts, e.g.
///   `ේ` (U+0DDA) and `ෙ` + `්`, or `ோ` (U+0BCB) and `ே` + `ா`. Vowel signs
///   are otherwise kept: they change the word.
/// - Invisible format characters are dropped: the zero-width joiner and
///   non-joiner Sinhala uses for conjuncts, direction marks, soft hyphens.
/// - Apostrophes are dropped (`can't` is `cant`); any other run of
///   punctuation, symbols or whitespace becomes one space, trimmed at the ends.
///
/// The result is a pure function of [text]: no locale, clock or state.
String normalizeForMatching(String text) {
  final visible = text
      .replaceAll('\u200B', ' ') // a zero-width space is a word break
      .replaceAll(_ignorable, '')
      .toLowerCase();
  final folded = StringBuffer();
  for (final rune in visible.runes) {
    folded.write(_fold[rune] ?? String.fromCharCode(rune));
  }
  return folded.toString().replaceAll(_separators, ' ').trim();
}

/// A Latin letter or an ASCII digit, as a RegExp character class for
/// `unicode: true`. A Latin-script pattern must not start right after one.
const latinWordChar = r'[\p{Script=Latin}0-9]';

/// Whether the character at [index] of normalised text is a [latinWordChar].
bool isLatinWordCharAt(String normalized, int index) =>
    _latinWordChar.hasMatch(normalized[index]);

/// Format characters (zero-width joiner and non-joiner, direction marks, soft
/// hyphen, byte order mark), Latin combining accents, and apostrophes.
final _ignorable = RegExp(
  r"[\p{Cf}\u0300-\u036F'`\u00B4\u02BC\u2018\u2019]",
  unicode: true,
);

/// Everything but letters, vowel signs and other marks, and digits.
final _separators = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

final _latinWordChar = RegExp(latinWordChar, unicode: true);

/// Code point to its folded form: canonical decompositions for Sinhala and
/// Tamil, and accented lower-case Latin letters to their base letter
/// (including the ISO 15919 letters romanised Sinhala and Tamil use).
final Map<int, String> _fold = {
  // Sinhala vowel signs (Unicode canonical decompositions).
  0x0DDA: '\u0DD9\u0DCA', // ේ
  0x0DDC: '\u0DD9\u0DCF', // ො
  0x0DDD: '\u0DD9\u0DCF\u0DCA', // ෝ
  0x0DDE: '\u0DD9\u0DDF', // ෞ
  // Tamil vowel signs and the letter AU.
  0x0BCA: '\u0BC6\u0BBE', // ொ
  0x0BCB: '\u0BC7\u0BBE', // ோ
  0x0BCC: '\u0BC6\u0BD7', // ௌ
  0x0B94: '\u0B92\u0BD7', // ஔ
  for (final (base, accented) in _latinAccents)
    for (final rune in accented.runes) rune: base,
};

const _latinAccents = [
  ('a', 'àáâãäåāăąǎ'),
  ('c', 'çćĉċč'),
  ('d', 'ďđḍ'),
  ('e', 'èéêëēĕėęě'),
  ('g', 'ĝğġģ'),
  ('h', 'ĥħḥ'),
  ('i', 'ìíîïĩīĭįıǐ'),
  ('j', 'ĵ'),
  ('k', 'ķ'),
  ('l', 'ĺļľŀłḷḻ'),
  ('m', 'ṁṃ'),
  ('n', 'ñńņňṅṇṉ'),
  ('o', 'òóôõöøōŏőǒ'),
  ('r', 'ŕŗřṛṟ'),
  ('s', 'śŝşšṣ'),
  ('t', 'ţťŧṭ'),
  ('u', 'ùúûüũūŭůűųǔ'),
  ('w', 'ŵ'),
  ('y', 'ýÿŷ'),
  ('z', 'źżž'),
];
