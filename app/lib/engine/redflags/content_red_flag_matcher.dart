import '../../core/contracts/contracts.dart';
import 'normalize.dart';

/// The red-flag matcher over the clinician's rules from the content bundle
/// (R1–R5). Plain Dart: no model, network, clock or randomness, so it works
/// offline and never waits on a model call (R4, E2, E3), and the same input
/// always gives the same rule (T4).
///
/// Rules are tried in the order given, which is file order, and the first
/// hit wins. A rule is skipped when the person's age band is not one of its
/// [RedFlagRule.ageBands] (R5).
///
/// **Text** ([matchText], R3). Every pattern is tried against the whole
/// answer, whatever its language key and the app language, because patients
/// mix languages. Both sides are folded by [normalizeForMatching] first:
/// case, accents, spacing, punctuation, apostrophes, zero-width joiners and
/// the two ways of writing a Sinhala or Tamil vowel sign don't matter.
///
/// - A pattern that starts with a Latin letter or digit must start a word, and
///   may end inside one; each space in it may be left out: `vomit` matches
///   "vomiting", `nenju vali` matches "nenjuvali", and `fits` does not match
///   "benefits". This has costs for whoever writes the patterns:
///   - The pattern must be distinctive as the start of a word, because it
///     fires on every word it starts: `le` matches "my left leg".
///   - A spelling with something in front needs its own pattern:
///     `ratha vaanthi` misses "iratha vaanthi".
///   - So does an English compound: `bleed` misses "nosebleed".
/// - A Sinhala or Tamil pattern matches anywhere, with spaces ignored on both
///   sides, since case endings attach to the word and spaces are often left
///   out: `ரத்த வாந்தி` matches "இரத்தவாந்தி".
/// - A pattern with no letters or digits is ignored, so it can never match
///   every answer.
///
/// **Answers** ([matchAnswers]). A rule matches when every question id and
/// answer in its `when` is in the answer set; other answers don't matter. A
/// rule with an empty `when` is text-only and never matches answers.
class ContentRedFlagMatcher implements RedFlagMatcher {
  /// Usually `bundle.redFlags.rules`. The rules are read once, here.
  ContentRedFlagMatcher(Iterable<RedFlagRule> rules)
    : _rules = List.unmodifiable(rules.map(_CompiledRule.new));

  final List<_CompiledRule> _rules;

  @override
  RedFlagRule? matchText(String rawAnswer, {required AgeBand ageBand}) {
    final text = normalizeForMatching(rawAnswer);
    if (text.isEmpty) return null;
    final answer = (text: text, joined: text.replaceAll(' ', ''));
    for (final r in _rules) {
      if (r.rule.appliesTo(ageBand) && r.patterns.any((p) => p.isIn(answer))) {
        return r.rule;
      }
    }
    return null;
  }

  @override
  RedFlagRule? matchAnswers(
    Map<String, String> answers, {
    required AgeBand ageBand,
  }) {
    for (final r in _rules) {
      if (r.when.isNotEmpty &&
          r.rule.appliesTo(ageBand) &&
          r.when.entries.every((e) => answers[e.key] == e.value)) {
        return r.rule;
      }
    }
    return null;
  }
}

/// A rule with its patterns folded once and its answers copied, so later
/// changes to the rule's maps can't change a result.
class _CompiledRule {
  _CompiledRule(this.rule)
    : when = Map.unmodifiable(rule.when),
      patterns = List.unmodifiable(
        {
          for (final list in rule.patterns.values)
            for (final p in list) normalizeForMatching(p),
        }.where((p) => p.isNotEmpty).map(_Pattern.new),
      );

  final RedFlagRule rule;
  final Map<String, String> when;
  final List<_Pattern> patterns;
}

/// A normalised answer, as typed and with its spaces removed.
typedef _Answer = ({String text, String joined});

/// One normalised, non-empty pattern.
class _Pattern {
  _Pattern(String text)
    : _latin = isLatinWordCharAt(text, 0) ? _startOfWord(text) : null,
      _joined = text.replaceAll(' ', '');

  /// For a pattern starting with a Latin letter or digit: it must not follow
  /// one, and each of its spaces may be left out.
  final RegExp? _latin;

  /// For any other pattern: its text without spaces, found anywhere in the
  /// answer without spaces.
  final String _joined;

  bool isIn(_Answer answer) =>
      _latin?.hasMatch(answer.text) ?? answer.joined.contains(_joined);

  static RegExp _startOfWord(String text) => RegExp(
    '(?<!$latinWordChar)${text.split(' ').map(RegExp.escape).join(' ?')}',
    unicode: true,
  );
}
