/// The banned-terms scan over card text (D3): `content/banned-terms.yaml`.
library;

import 'package:suwa_maga/engine/redflags/normalize.dart';

import 'read.dart';
import 'report.dart';

/// The lists in `banned-terms.yaml`, and what a match means.
enum BannedKind {
  conditions(
    'names a condition',
    'card text never names one; only the names in the possible-causes '
        'line may: cause labels and other_common_causes (D3, D9)',
  ),
  conclusions('states a conclusion', 'nothing may read as a diagnosis (D3)'),
  medicines('names a medicine', 'no medicine advice'),
  doses('gives a dose', 'no doses'),
  dietAndFluids('gives diet or fluid advice', 'no diet or fluid advice');

  const BannedKind(this.does, this.rule);

  final String does;
  final String rule;

  /// The key in `banned-terms.yaml`.
  String get key => switch (this) {
    dietAndFluids => 'diet_and_fluids',
    _ => name,
  };
}

/// What each kind of text is scanned for.
abstract final class Scan {
  /// Warning signs, likely tests, red-flag reasons, the not-covered card.
  static const card = {...BannedKind.values};

  /// The names in the possible-causes line (D9), and nothing else: each
  /// cause's `label` and each of a pathway's `other_common_causes`. They
  /// appear only in that line, so they may name a condition; they are
  /// scanned for the rest, and for wording that states a conclusion.
  static const possibleCauseName = {
    BannedKind.conclusions,
    BannedKind.medicines,
    BannedKind.doses,
    BannedKind.dietAndFluids,
  };

  /// A tip may name a condition (how to avoid dengue), but gives no advice
  /// on medicines, doses, diet or fluids.
  static const tip = {
    BannedKind.medicines,
    BannedKind.doses,
    BannedKind.dietAndFluids,
  };
}

class BannedTerms {
  BannedTerms._(this._terms, this._patterns);

  final Map<BannedKind, List<_Term>> _terms;
  final Map<BannedKind, List<RegExp>> _patterns;

  /// Reads `banned-terms.yaml`. Every list must be there: a missing one would
  /// turn its check off in silence.
  static BannedTerms? read(Object? doc, Loc at, Report report) {
    final map = readMap(
      doc,
      at,
      report,
      allowed: {for (final kind in BannedKind.values) kind.key},
    );
    if (map == null) return null;
    final terms = <BannedKind, List<_Term>>{};
    final patterns = <BannedKind, List<RegExp>>{};
    var ok = true;
    for (final kind in BannedKind.values) {
      final kindAt = at.key(kind.key);
      final lists = map[kind.key] == null
          ? null
          : readMap(
              map[kind.key],
              kindAt,
              report,
              allowed: {'terms', 'patterns'},
            );
      if (lists == null) {
        if (map[kind.key] == null) {
          report.error(kindAt, 'missing: every list must be present');
        }
        ok = false;
        continue;
      }

      final termsAt = kindAt.key('terms');
      terms[kind] = [];
      for (final (i, source) in _strings(lists['terms'], termsAt, report)) {
        if (_Term.parse(source) case final term?) {
          terms[kind]!.add(term);
        } else {
          report.error(
            termsAt.item(i),
            '"$source" has no letter or digit, so it can never match',
          );
          ok = false;
        }
      }

      final patternsAt = kindAt.key('patterns');
      patterns[kind] = [];
      for (final (i, source) in _strings(
        lists['patterns'],
        patternsAt,
        report,
      )) {
        try {
          patterns[kind]!.add(RegExp(source, unicode: true));
        } on FormatException catch (e) {
          report.error(
            patternsAt.item(i),
            'not a valid regular expression: ${e.message}',
          );
          ok = false;
        }
      }
    }
    return ok ? BannedTerms._(terms, patterns) : null;
  }

  /// The first term or pattern of [kind] found in [text], or null. Terms
  /// match the text folded by [normalizeForMatching]; patterns match it in
  /// lower case, punctuation kept, so `%` can be matched.
  String? find(BannedKind kind, String text) {
    final folded = normalizeForMatching(text);
    final joined = folded.replaceAll(' ', '');
    for (final term in _terms[kind]!) {
      if (term.isIn(folded, joined)) return term.source;
    }
    final lower = text.toLowerCase();
    for (final pattern in _patterns[kind]!) {
      if (pattern.firstMatch(lower) case final match?) return match[0];
    }
    return null;
  }

  /// The lists as `banned-terms.yaml` writes them, for the bundle's
  /// `banned_terms` (`BannedTermLists` in the app's contract): every list,
  /// each with its terms and its patterns, in file order. The app scans a
  /// Gemini-written table with them (#161, #167), by the matching rule above,
  /// which `TableBannedTerms` in the app writes again.
  Map<String, Object?> toJson() => {
    for (final kind in BannedKind.values)
      kind.key: {
        'terms': [for (final term in _terms[kind]!) term.source],
        'patterns': [for (final pattern in _patterns[kind]!) pattern.pattern],
      },
  };
}

/// The strings in a list, each with its index; anything else is reported.
List<(int, String)> _strings(Object? value, Loc at, Report report) {
  final strings = <(int, String)>[];
  for (final (i, item) in (readList(value, at, report) ?? const []).indexed) {
    if (item is String) {
      strings.add((i, item));
    } else {
      report.error(at.item(i), 'expected text');
    }
  }
  return strings;
}

final _latinWordChar = RegExp(latinWordChar, unicode: true);

/// One banned term, folded the way the red-flag matcher folds text.
class _Term {
  _Term(this.source, this.folded, {required this.prefix})
    : latin = _latinWordChar.hasMatch(folded[0]),
      joined = folded.replaceAll(' ', '');

  /// Null when the term has no letter or digit.
  static _Term? parse(String source) {
    final trimmed = source.trim();
    final prefix = trimmed.endsWith('*');
    final body = prefix ? trimmed.substring(0, trimmed.length - 1) : trimmed;
    final folded = normalizeForMatching(body);
    return folded.isEmpty ? null : _Term(source, folded, prefix: prefix);
  }

  final String source;
  final String folded;
  final String joined;

  /// Ends in `*`: matches the start of a word, so `antibiotic*` matches
  /// "antibiotics".
  final bool prefix;

  /// Starts with a Latin letter or digit, so it matches whole words. A
  /// Sinhala or Tamil term matches anywhere, spaces ignored, since case
  /// endings attach to the word.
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
