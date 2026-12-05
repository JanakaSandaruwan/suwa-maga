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
///   may end inside one: `vomit` matches "vomiting", `fits` does not match
///   "benefits".
/// - A Sinhala or Tamil pattern matches anywhere, since case endings attach to
///   the word and spaces are often left out: `ரத்தம்` matches "இரத்தம்".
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
    final answer = normalizeForMatching(rawAnswer);
    if (answer.isEmpty) return null;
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

class _Pattern {
  _Pattern(this.text) : startsWord = isLatinWordCharAt(text, 0);

  /// Normalised and never empty.
  final String text;

  /// Whether a match must not follow a Latin letter or digit.
  final bool startsWord;

  bool isIn(String answer) {
    for (
      var at = answer.indexOf(text);
      at >= 0;
      at = answer.indexOf(text, at + 1)
    ) {
      if (!startsWord || at == 0 || !isLatinWordCharAt(answer, at - 1)) {
        return true;
      }
    }
    return false;
  }
}
