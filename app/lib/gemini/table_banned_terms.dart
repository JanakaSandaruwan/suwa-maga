import '../engine/redflags/normalize.dart';

/// Terms and patterns a Gemini-written table must not hold (D3): the caller
/// passes the reviewed lists, `parseGeneratedTable` scans with them.
///
/// A term matches as `content/banned-terms.yaml` says, the rule `tools/bundle`
/// applies to reviewed card text (written again here, because the app cannot
/// import the bundler):
///
/// - Text and term are folded by [normalizeForMatching] first, so case,
///   accents, punctuation and spacing don't matter.
/// - A term in Latin letters matches whole words: `tb` matches "TB test" but
///   not "tablet". Ending it with `*` matches the start of a word, so
///   `antibiotic*` also matches "antibiotics".
/// - A Sinhala or Tamil term matches anywhere, spaces ignored, since case
///   endings attach to the word.
/// - A pattern is a regular expression over the lower-case text, punctuation
///   kept, so it can match "500mg" or "80%".
class TableBannedTerms {
  /// Throws [ArgumentError] for a term with no letter or digit, which could
  /// never match, and [FormatException] for a pattern that is not a regular
  /// expression: a list that cannot be read must not pass for an empty one.
  TableBannedTerms({
    Iterable<String> terms = const [],
    Iterable<String> patterns = const [],
  }) : _terms = [for (final term in terms) _Term.parse(term)],
       _patterns = [
         for (final pattern in patterns)
           (pattern, RegExp(pattern, unicode: true)),
       ];

  final List<_Term> _terms;
  final List<(String, RegExp)> _patterns;

  /// The first term or pattern found in [text], as the list writes it, or
  /// null. Never the matched text itself, so the result is safe to log.
  String? find(String text) {
    final folded = normalizeForMatching(text);
    final joined = folded.replaceAll(' ', '');
    for (final term in _terms) {
      if (term.isIn(folded, joined)) return term.source;
    }
    final lower = text.toLowerCase();
    for (final (source, pattern) in _patterns) {
      if (pattern.hasMatch(lower)) return source;
    }
    return null;
  }
}

/// One banned term, folded the way the red-flag matcher folds text.
class _Term {
  _Term(this.source, this.folded, {required this.prefix})
    : latin = isLatinWordCharAt(folded, 0),
      joined = folded.replaceAll(' ', '');

  factory _Term.parse(String source) {
    final trimmed = source.trim();
    final prefix = trimmed.endsWith('*');
    final body = prefix ? trimmed.substring(0, trimmed.length - 1) : trimmed;
    final folded = normalizeForMatching(body);
    if (folded.isEmpty) {
      throw ArgumentError.value(
        source,
        'terms',
        'A banned term needs a letter or a digit',
      );
    }
    return _Term(source, folded, prefix: prefix);
  }

  final String source;
  final String folded;
  final String joined;

  /// Ends in `*`: matches the start of a word.
  final bool prefix;

  /// Starts with a Latin letter or a digit, so it matches whole words.
  final bool latin;

  bool isIn(String text, String textJoined) {
    if (!latin) return textJoined.contains(joined);
    for (
      var at = text.indexOf(folded);
      at >= 0;
      at = text.indexOf(folded, at + 1)
    ) {
      final end = at + folded.length;
      final startsWord = at == 0 || !isLatinWordCharAt(text, at - 1);
      final endsWord =
          prefix || end == text.length || !isLatinWordCharAt(text, end);
      if (startsWord && endsWord) return true;
    }
    return false;
  }
}
