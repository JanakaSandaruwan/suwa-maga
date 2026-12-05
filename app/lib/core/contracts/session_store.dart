import 'common.dart';

/// Past assessments, kept on the phone only (X3).
abstract interface class SessionStore {
  /// Newest first.
  Future<List<AssessmentSession>> list();

  Future<void> save(AssessmentSession session);

  Future<void> clear();
}

class AssessmentSession {
  const AssessmentSession({
    required this.id,
    required this.startedAt,
    this.presentationId,
    this.answers = const {},
    this.band,
    this.redFlagRuleId,
  });

  final String id;
  final DateTime startedAt;
  final String? presentationId;

  /// Question id to answer id.
  final Map<String, String> answers;

  /// The outcome band, or null if the session ended early.
  final UrgencyBand? band;

  /// Set when a red flag ended the session.
  final String? redFlagRuleId;
}
