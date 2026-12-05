import 'common.dart';
import 'content_bundle.dart';

/// Checks every turn for red flags (R1–R5). Plain code, never a model (R4).
///
/// The flow calls [matchText] on a typed answer before any model call (E3)
/// and on a spoken answer's transcript as soon as it comes back, then
/// [matchAnswers] on every answer set, tapped or extracted. A hit ends the
/// interview and shows the emergency card (R2).
abstract interface class RedFlagMatcher {
  /// The first rule whose patterns match [rawAnswer] in any language or
  /// romanised form (R3), or null.
  RedFlagRule? matchText(String rawAnswer, {required AgeBand ageBand});

  /// The first rule whose `when` answers all hold in [answers]
  /// (question id to answer id), or null. A rule with an empty `when` never
  /// matches here.
  RedFlagRule? matchAnswers(
    Map<String, String> answers, {
    required AgeBand ageBand,
  });
}
