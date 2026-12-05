import 'package:suwa_maga/core/contracts/contracts.dart';

/// Returns [textHits] rules when the raw answer contains their key, and
/// [answerHit] for answer sets. Appends to [log] so tests can check that red
/// flags run before extraction (E3).
class FakeRedFlagMatcher implements RedFlagMatcher {
  FakeRedFlagMatcher({
    this.textHits = const {},
    this.answerHit,
    List<String>? log,
  }) : log = log ?? [];

  final Map<String, RedFlagRule> textHits;
  final RedFlagRule? Function(Map<String, String> answers)? answerHit;
  final List<String> log;

  @override
  RedFlagRule? matchText(String rawAnswer, {required AgeBand ageBand}) {
    log.add('matchText');
    for (final MapEntry(:key, :value) in textHits.entries) {
      if (rawAnswer.contains(key)) return value;
    }
    return null;
  }

  @override
  RedFlagRule? matchAnswers(
    Map<String, String> answers, {
    required AgeBand ageBand,
  }) {
    log.add('matchAnswers');
    return answerHit?.call(answers);
  }
}
