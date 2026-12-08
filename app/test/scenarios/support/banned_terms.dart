/// `content/banned-terms.yaml`, scanned over every card a scenario reaches
/// (D3, and the acceptance list: no condition named outside the
/// possible-causes line, no medicine, dose, diet or fluid advice).
///
/// `tools/bundle` scans the content statically and fails the build on a
/// match; this checks the cards the app actually built, across every
/// scenario. The matching rules are the bundler's
/// (`tools/bundle/lib/src/banned_terms.dart`), restated here because the app
/// can't depend on the bundler: text and terms folded by the app's own
/// [normalizeForMatching]; a Latin term matches whole words (a trailing `*`
/// the start of a word); a Sinhala or Tamil term matches anywhere, spaces
/// ignored; patterns are regular expressions over the lower-case text.
library;

import 'package:suwa_maga/engine/redflags/normalize.dart';
import 'package:yaml/yaml.dart';

/// The lists in `banned-terms.yaml`.
enum BannedKind {
  conditions('names a condition'),
  conclusions('states a conclusion'),
  medicines('names a medicine'),
  doses('gives a dose'),
  dietAndFluids('gives diet or fluid advice');

  const BannedKind(this.does);

  final String does;

  String get key => this == dietAndFluids ? 'diet_and_fluids' : name;

  /// Card text: warning signs, the likely test, the red-flag reason.
  static const card = {...BannedKind.values};

  /// The names in the possible-causes line (D9): cause labels and a
  /// presentation's other common causes. They show nowhere else, and may
  /// name a condition, nothing else.
  static const causeLabel = {conclusions, medicines, doses, dietAndFluids};
}

class BannedTerms {
  BannedTerms._(this._terms, this._patterns);

  /// Reads the YAML text of `banned-terms.yaml`. Throws [FormatException] if
  /// a list is missing, which would turn its check off in silence, or on a
  /// key the bundler would reject: a new list fails here until it is
  /// restated.
  factory BannedTerms.parse(String yaml) {
    final doc = loadYaml(yaml);
    if (doc is! Map) throw const FormatException('Expected a map');
    final known = {for (final kind in BannedKind.values) kind.key};
    for (final key in doc.keys) {
      if (!known.contains(key)) {
        throw FormatException(
          'Unknown list "$key": restate it in BannedKind, as in tools/bundle',
        );
      }
    }
    final terms = <BannedKind, List<BannedTerm>>{};
    final patterns = <BannedKind, List<RegExp>>{};
    for (final kind in BannedKind.values) {
      final lists = doc[kind.key];
      if (lists is! Map) {
        throw FormatException('Missing list "${kind.key}"');
      }
      for (final key in lists.keys) {
        if (key != 'terms' && key != 'patterns') {
          throw FormatException(
            'Unknown key "$key" in "${kind.key}": only terms and patterns',
          );
        }
      }
      terms[kind] = [
        for (final t in lists['terms'] as List? ?? const [])
          ?BannedTerm.parse('$t'),
      ];
      patterns[kind] = [
        for (final p in lists['patterns'] as List? ?? const [])
          RegExp('$p', unicode: true),
      ];
    }
    return BannedTerms._(terms, patterns);
  }

  final Map<BannedKind, List<BannedTerm>> _terms;
  final Map<BannedKind, List<RegExp>> _patterns;

  /// The first term or pattern of [kind] in [text], or null.
  String? find(BannedKind kind, String text) {
    final folded = normalizeForMatching(text);
    for (final term in _terms[kind]!) {
      if (term.isIn(folded)) return term.source;
    }
    final lower = text.toLowerCase();
    for (final pattern in _patterns[kind]!) {
      if (pattern.firstMatch(lower) case final match?) return match[0];
    }
    return null;
  }
}

/// One term, folded the way the red-flag matcher folds text. Also used for
/// the content's cause labels and other common causes: no card string
/// outside the possible-causes line may contain one.
class BannedTerm {
  BannedTerm._(this.source, this.folded, {required this.prefix})
    : latin = isLatinWordCharAt(folded, 0),
      joined = folded.replaceAll(' ', '');

  /// Null when [source] has no letter or digit.
  static BannedTerm? parse(String source) {
    final trimmed = source.trim();
    final prefix = trimmed.endsWith('*');
    final body = prefix ? trimmed.substring(0, trimmed.length - 1) : trimmed;
    final folded = normalizeForMatching(body);
    return folded.isEmpty ? null : BannedTerm._(source, folded, prefix: prefix);
  }

  final String source;
  final String folded;
  final String joined;
  final bool prefix;
  final bool latin;

  /// Whether the term is in [text], already folded.
  bool isIn(String text) {
    if (!latin) return text.replaceAll(' ', '').contains(joined);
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
