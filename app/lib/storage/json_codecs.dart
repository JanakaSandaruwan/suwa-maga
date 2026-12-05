import '../core/contracts/contracts.dart';

// How the profile and past sessions are written on the phone. Each reader
// takes only what its writer wrote and throws a FormatException on anything
// else.

Map<String, Object?> profileToJson(Profile profile) => {
  'name': profile.name,
  'birth_year': profile.birthYear,
  'sex': profile.sex.json,
  'pregnant': ?profile.pregnant,
};

Profile profileFromJson(Object? json) {
  if (json case final Map<String, Object?> map) {
    if (map
        case {
          'name': String name,
          'birth_year': int birthYear,
          'sex': String sex,
        }
        when map['pregnant'] is bool?) {
      return Profile(
        name: name,
        birthYear: birthYear,
        sex: Sex.fromJson(sex),
        pregnant: map['pregnant'] as bool?,
      );
    }
  }
  throw const FormatException('Not a saved profile');
}

Map<String, Object?> sessionToJson(AssessmentSession session) => {
  'id': session.id,
  'started_at': session.startedAt.toUtc().toIso8601String(),
  'presentation_id': ?session.presentationId,
  'answers': session.answers,
  'band': ?session.band?.json,
  'red_flag_rule_id': ?session.redFlagRuleId,
};

AssessmentSession sessionFromJson(Object? json) {
  if (json case final Map<String, Object?> map) {
    if (map case {
      'id': String id,
      'started_at': String startedAt,
      'answers': Map<String, Object?> answers,
    }) {
      final presentationId = map['presentation_id'];
      final band = map['band'];
      final redFlagRuleId = map['red_flag_rule_id'];
      final started = DateTime.tryParse(startedAt);
      if (started != null &&
          answers.values.every((a) => a is String) &&
          presentationId is String? &&
          band is String? &&
          redFlagRuleId is String?) {
        return AssessmentSession(
          id: id,
          startedAt: started,
          presentationId: presentationId,
          answers: answers.cast<String, String>(),
          band: band == null ? null : UrgencyBand.fromJson(band),
          redFlagRuleId: redFlagRuleId,
        );
      }
    }
  }
  throw const FormatException('Not a saved session');
}
