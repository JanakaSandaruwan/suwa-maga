/// The script checks on the text of a Gemini-written table (#160): whether a
/// string is text of its language at all, and, for Sinhala and Tamil,
/// whether its letters and signs are put together the way the script allows.
///
/// Plain Dart over code points: no model, no locale and no font, so the same
/// text always gets the same answer. It cannot tell whether a word is a word:
/// a string that passes may still be misspelt or mean nothing.
library;

import '../core/contracts/common.dart';
import '../engine/redflags/normalize.dart';
import 'generated_table_limits.dart';

/// What is wrong with [text] as text in [language], in words that follow the
/// name of the place it is in ("holds ..."), or null when nothing is.
///
/// An allowlist, so anything not named here is a fault:
///
/// - **English:** Latin letters (the accented ones too), ASCII digits, spaces
///   and the punctuation plain text uses.
/// - **Sinhala and Tamil:** the code points Unicode has assigned in that
///   script's block, the zero-width joiners the script needs, ASCII digits,
///   spaces and the same punctuation. Every string must also be well formed:
///   see [malformedScript].
/// - **Latin letters in Sinhala or Tamil** only as an abbreviation:
///   [GeneratedTableLimits.minAbbreviation] to
///   [GeneratedTableLimits.maxAbbreviation] capital letters or digits
///   standing as a word of its own ("DVT", "ECG", "NS1"), in a string that
///   also has letters of its own script. Any other Latin letter is a fault:
///   a lower-case word, one capital alone, a longer run, or an abbreviation
///   joined to a Sinhala or Tamil word.
///
/// The message names at most one code point of [text], as `U+0DD3`, and
/// never quotes it.
String? scriptFault(String text, AppLanguage language) {
  final script = _indic[language];
  if (script == null) {
    for (final rune in text.runes) {
      if (!_isLatinLetter(rune) && !_isNeutral(rune)) {
        return 'holds a character that is not English text: '
            '${_codePoint(rune)}';
      }
    }
    return null;
  }

  final runes = text.runes.toList();
  final clusters = _Clusters(script);
  var ownLetters = 0;
  var abbreviations = 0;
  for (var i = 0; i < runes.length; i++) {
    final rune = runes[i];
    if (_isAsciiLetter(rune) || _isAsciiDigit(rune)) {
      // A Latin word: the letters and digits up to the next other character.
      var end = i;
      var letters = 0;
      var lowerCase = false;
      while (end < runes.length &&
          (_isAsciiLetter(runes[end]) || _isAsciiDigit(runes[end]))) {
        if (_isAsciiLetter(runes[end])) letters++;
        if (runes[end] >= 0x61 && runes[end] <= 0x7A) lowerCase = true;
        end++;
      }
      if (letters > 0) {
        final length = end - i;
        if (lowerCase ||
            length < GeneratedTableLimits.minAbbreviation ||
            length > GeneratedTableLimits.maxAbbreviation) {
          return 'holds Latin letters that are not an abbreviation of '
              '${GeneratedTableLimits.minAbbreviation} to '
              '${GeneratedTableLimits.maxAbbreviation} capital letters or '
              'digits';
        }
        final joined =
            (i > 0 && script.joinsTo(runes[i - 1])) ||
            (end < runes.length && script.joinsTo(runes[end]));
        if (joined) {
          return 'holds a Latin abbreviation joined to a ${script.name} word';
        }
        abbreviations++;
      }
      clusters.close();
      i = end - 1;
    } else if (script.inBlock(rune)) {
      final fault = clusters.take(rune);
      if (fault != null) return fault;
      if (script.kindOf(rune) == _Kind.letter) ownLetters++;
    } else if (_joiners.contains(rune)) {
      // Joins what is on either side: it neither opens nor closes a letter.
    } else if (_isNeutral(rune)) {
      clusters.close();
    } else {
      return 'holds a character that is not ${script.name} text: '
          '${_codePoint(rune)}';
    }
  }
  if (abbreviations > 0 && ownLetters == 0) {
    return 'holds a Latin abbreviation and no ${script.name} letter';
  }
  return null;
}

/// The well-formedness part of [scriptFault] on its own: what is wrong with
/// the Sinhala or Tamil letters and signs of [text], or null. Characters of
/// any other kind are passed over, so this can be run on reviewed text, which
/// may hold what a generated table may not. Always null for English.
///
/// Three things are faults. They are what a model that loses track of a word
/// produces, and each shows on screen as a broken letter:
///
/// - a code point Unicode has not assigned in the script's block;
/// - a vowel sign, a virama or another combining sign with no letter before
///   it;
/// - two vowel signs on one letter, except the vowels Unicode writes in two
///   parts, which a keyboard may type as their parts. Those are the ones
///   [normalizeForMatching] folds: in Sinhala U+0DD9 with U+0DCF or U+0DDF,
///   in Tamil U+0BC6 or U+0BC7 with U+0BBE, and U+0BC6 with U+0BD7.
String? malformedScript(String text, AppLanguage language) {
  final script = _indic[language];
  if (script == null) return null;
  final clusters = _Clusters(script);
  for (final rune in text.runes) {
    if (script.inBlock(rune)) {
      final fault = clusters.take(rune);
      if (fault != null) return fault;
    } else if (!_joiners.contains(rune)) {
      clusters.close();
    }
  }
  return null;
}

/// Whether [text] holds anything a patient can read: a letter of [language]
/// or a digit. Punctuation alone, signs alone and invisible characters alone
/// are a blank button or a blank question.
bool hasSomethingToRead(String text, AppLanguage language) {
  final script = _indic[language];
  for (final rune in text.runes) {
    if (_isAsciiDigit(rune)) return true;
    if (script == null) {
      if (_isLatinLetter(rune)) return true;
    } else if (script.inBlock(rune)) {
      final kind = script.kindOf(rune);
      if (kind == _Kind.letter || script.digits.holds(rune)) return true;
    }
  }
  return false;
}

/// The vowels of [language] that may be written as two vowel signs on one
/// letter, each as its two code points. Empty for English.
List<List<int>> twoPartVowels(AppLanguage language) => [
  for (final pair in _indic[language]?.twoPartVowels ?? const <String>{})
    [for (final part in pair.split(' ')) int.parse(part)],
];

/// What a code point of a Sinhala or Tamil block is.
enum _Kind { unassigned, letter, vowelSign, virama, modifier, other }

/// Code points [from] to [to], both included.
class _Range {
  const _Range(this.from, [int? to]) : to = to ?? from;

  final int from;
  final int to;
}

extension on List<_Range> {
  bool holds(int rune) => any((r) => rune >= r.from && rune <= r.to);
}

/// One script's Unicode block, by hand from the Unicode charts; a test checks
/// every code point against the Unicode data the Dart runtime carries.
class _Indic {
  _Indic({
    required this.name,
    required this.block,
    required this.letters,
    required this.vowelSigns,
    required this.virama,
    required this.modifiers,
    required this.digits,
    required this.others,
  });

  final String name;
  final _Range block;

  /// Vowels and consonants: what a sign is written on.
  final List<_Range> letters;
  final List<_Range> vowelSigns;
  final int virama;

  /// The other combining signs (anusvara, visarga, candrabindu).
  final List<_Range> modifiers;

  /// The script's own digits and number signs.
  final List<_Range> digits;

  /// Punctuation and symbols of the block.
  final List<_Range> others;

  bool inBlock(int rune) => rune >= block.from && rune <= block.to;

  /// Whether [rune] is part of a word of this script, so a Latin
  /// abbreviation next to it is not a word of its own.
  bool joinsTo(int rune) => inBlock(rune) || _joiners.contains(rune);

  _Kind kindOf(int rune) {
    if (letters.holds(rune)) return _Kind.letter;
    if (rune == virama) return _Kind.virama;
    if (vowelSigns.holds(rune)) return _Kind.vowelSign;
    if (modifiers.holds(rune)) return _Kind.modifier;
    if (digits.holds(rune) || others.holds(rune)) return _Kind.other;
    return _Kind.unassigned;
  }

  /// The vowel signs [rune] stands for: itself, or the parts
  /// [normalizeForMatching] folds it into, without the virama some end in.
  List<int> vowelParts(int rune) => _parts[rune] ??= [
    for (final part in normalizeForMatching(String.fromCharCode(rune)).runes)
      if (part != virama) part,
  ];
  final _parts = <int, List<int>>{};

  /// The two-part vowels, each as its code points joined by a space: every
  /// vowel sign of the block that [normalizeForMatching] folds into two.
  late final Set<String> twoPartVowels = {
    for (final range in vowelSigns)
      for (var rune = range.from; rune <= range.to; rune++)
        if (vowelParts(rune).length > 1) vowelParts(rune).join(' '),
  };
}

/// Follows the letters and signs of one script through a string.
class _Clusters {
  _Clusters(this.script);

  final _Indic script;

  /// A letter has come, and nothing but signs since.
  var _open = false;

  /// The vowel signs on that letter, in parts.
  final _vowels = <int>[];

  /// Anything that is not a letter or a sign of the script ends the letter.
  void close() {
    _open = false;
    _vowels.clear();
  }

  /// Takes the next code point of the script's block: the fault it makes, or
  /// null.
  String? take(int rune) {
    switch (script.kindOf(rune)) {
      case _Kind.unassigned:
        return 'holds a code point Unicode has not assigned: '
            '${_codePoint(rune)}';
      case _Kind.letter:
        _open = true;
        _vowels.clear();
      case _Kind.virama || _Kind.modifier:
        if (!_open) return _noLetter(rune);
      case _Kind.vowelSign:
        if (!_open) return _noLetter(rune);
        _vowels.addAll(script.vowelParts(rune));
        if (_vowels.length > 1 &&
            !script.twoPartVowels.contains(_vowels.join(' '))) {
          return 'holds two vowel signs on one letter: ${_codePoint(rune)}';
        }
      case _Kind.other:
        close();
    }
    return null;
  }

  String _noLetter(int rune) =>
      'holds a sign with no letter before it: ${_codePoint(rune)}';
}

final _indic = {
  AppLanguage.si: _Indic(
    name: 'Sinhala',
    block: const _Range(0x0D80, 0x0DFF),
    letters: const [
      _Range(0x0D85, 0x0D96),
      _Range(0x0D9A, 0x0DB1),
      _Range(0x0DB3, 0x0DBB),
      _Range(0x0DBD),
      _Range(0x0DC0, 0x0DC6),
    ],
    vowelSigns: const [
      _Range(0x0DCF, 0x0DD4),
      _Range(0x0DD6),
      _Range(0x0DD8, 0x0DDF),
      _Range(0x0DF2, 0x0DF3),
    ],
    virama: 0x0DCA,
    modifiers: const [_Range(0x0D81, 0x0D83)],
    digits: const [_Range(0x0DE6, 0x0DEF)],
    others: const [_Range(0x0DF4)],
  ),
  AppLanguage.ta: _Indic(
    name: 'Tamil',
    block: const _Range(0x0B80, 0x0BFF),
    letters: const [
      _Range(0x0B83),
      _Range(0x0B85, 0x0B8A),
      _Range(0x0B8E, 0x0B90),
      _Range(0x0B92, 0x0B95),
      _Range(0x0B99, 0x0B9A),
      _Range(0x0B9C),
      _Range(0x0B9E, 0x0B9F),
      _Range(0x0BA3, 0x0BA4),
      _Range(0x0BA8, 0x0BAA),
      _Range(0x0BAE, 0x0BB9),
      _Range(0x0BD0),
    ],
    vowelSigns: const [
      _Range(0x0BBE, 0x0BC2),
      _Range(0x0BC6, 0x0BC8),
      _Range(0x0BCA, 0x0BCC),
      _Range(0x0BD7),
    ],
    virama: 0x0BCD,
    modifiers: const [_Range(0x0B82)],
    digits: const [_Range(0x0BE6, 0x0BF2)],
    others: const [_Range(0x0BF3, 0x0BFA)],
  ),
};

/// The zero-width non-joiner and joiner: Sinhala writes its conjuncts with
/// the joiner, and Tamil text may hold either.
const _joiners = {0x200C, 0x200D};

bool _isAsciiLetter(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

bool _isAsciiDigit(int rune) => rune >= 0x30 && rune <= 0x39;

/// A to Z, and the accented Latin letters of Latin-1 and Latin Extended-A
/// and B, without the two signs (× and ÷) that sit among them.
bool _isLatinLetter(int rune) =>
    _isAsciiLetter(rune) ||
    (rune >= 0xC0 && rune <= 0x24F && rune != 0xD7 && rune != 0xF7);

/// A space, an ASCII digit, or one of the punctuation marks plain text uses.
bool _isNeutral(int rune) =>
    rune == 0x20 || _isAsciiDigit(rune) || _punctuation.contains(rune);

/// ASCII punctuation, and the marks a model writes in their place.
final _punctuation = {
  ...'.,?!\'"()-/:;%+&'.runes,
  0x00B0, // degree sign
  0x2018, 0x2019, 0x201C, 0x201D, // curly quotes
  0x2013, 0x2014, // en and em dash
  0x2026, // ellipsis
};

String _codePoint(int rune) =>
    'U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')}';
