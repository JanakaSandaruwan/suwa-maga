// X1, X2: nothing identifying reaches the model. Only the answer, language,
// age band, sex, the bank's ids (with their reviewed text) and the current
// question may.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/firebase_gemini_transport.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

import 'gemini_test_support.dart';

// Everything the app holds about one person, which must never be sent.
const _name = 'Kamala Wijesinghe';
const _phone = '+94771234567';
const _email = 'kamala.w@example.com';
const _uid = 'firebase-uid-Zq81LmN0x';
const _profileId = 'profile-5c2e9a17';
const _deviceId = 'android-id-3f9b2c71e0';
const _birthYear = 1987;
final _profile = const Profile(
  name: _name,
  birthYear: _birthYear,
  sex: Sex.female,
);
const _user = AuthUser(uid: _uid);
final _history = [
  AssessmentSession(
    id: 'session-earlier-41d7',
    startedAt: DateTime.utc(2026, 11, 30, 8, 15),
    presentationId: 'sample_fever',
    answers: const {'q_days': '3_plus'},
    band: UrgencyBand.seeDoctorToday,
    redFlagRuleId: 'rf_sample_bleeding',
  ),
];

final _forbidden = <String>[
  _name,
  'Kamala',
  'Wijesinghe',
  _phone,
  '771234567',
  _email,
  _user.uid,
  _profileId,
  _deviceId,
  '$_birthYear',
  _history.single.id,
  _history.single.startedAt.toIso8601String(),
  '2026-11-30',
  _history.single.redFlagRuleId!,
  _history.single.band!.json,
];

/// What the flow does: year of birth becomes a band on the phone first.
AgeBand _band(int birthYear, int thisYear) => switch (thisYear - birthYear) {
  < 5 => AgeBand.under5,
  < 18 => AgeBand.age5To17,
  < 65 => AgeBand.age18To64,
  _ => AgeBand.age65Plus,
};

ExtractionRequest _requestFor(PatientAnswer answer) => ExtractionRequest(
  answer: answer,
  language: AppLanguage.si,
  ageBand: _band(_profile.birthYear, 2026),
  sex: _profile.sex,
  questions: sampleBank(),
  currentQuestionId: 'q_days',
);

/// Every request the model could receive, as JSON text: the builder's body,
/// and the same request as the Firebase SDK serialises it.
List<String> _wireForms(GeminiRequest request) => [
  jsonEncode(request.toJson()),
  jsonEncode({
    'systemInstruction': systemInstructionFor(request).toJson(),
    'contents': [contentFor(request).toJson()],
    'generationConfig': generationConfigFor(request).toJson(),
  }),
];

/// Every string, key or value, in [json], with the context part decoded too.
void _collect(Object? json, Set<String> strings, List<Object?> others) {
  switch (json) {
    case final String s when s.startsWith('{'):
      // The context part: check what it holds.
      _collect(jsonDecode(s), strings, others);
    case final String s:
      strings.add(s);
    case final Map<Object?, Object?> m:
      for (final MapEntry(:key, :value) in m.entries) {
        _collect(key, strings, others);
        _collect(value, strings, others);
      }
    case final List<Object?> l:
      for (final item in l) {
        _collect(item, strings, others);
      }
    case null || bool():
      break;
    default:
      others.add(json);
  }
}

/// Strings that may reach the model: reviewed content, the request's own
/// enums and ids, and the JSON structure around them.
Set<String> _allowed(ContentBundle content, PatientAnswer answer) {
  final strings = <String>{};
  _collect(modelSpecJson(), strings, []);
  for (final q in content.presentations.single.questions) {
    strings
      ..add(q.id)
      ..addAll([q.text.en, q.text.si, q.text.ta]);
    for (final a in q.answers) {
      strings
        ..add(a.id)
        ..addAll([a.label.en, a.label.si, a.label.ta])
        ..addAll(a.synonyms.keys)
        ..addAll(a.synonyms.values.expand((s) => s));
    }
  }
  strings.addAll([
    for (final l in AppLanguage.values) l.code,
    AgeBand.age18To64.json,
    Sex.female.json,
    // Request structure.
    'systemInstruction', 'role', 'system', 'parts', 'text', 'contents',
    'user', 'generationConfig', 'responseMimeType', 'application/json',
    'responseJsonSchema', 'inlineData', 'data', 'mimeType',
    // Context structure.
    'language', 'age_band', 'sex', 'current_question', 'questions', 'id',
    'label', 'synonyms',
    // Schema structure.
    'enum', 'items', 'type', 'string', 'properties', 'required',
  ]);
  switch (answer) {
    case TypedAnswer(:final text):
      strings.add(text);
    case SpokenAnswer(:final audio, :final mimeType):
      strings.addAll([base64Encode(audio), mimeType]);
  }
  return strings;
}

void main() {
  final content = contentWithModel();
  final builder = RequestBuilder(content);

  final answers = <String, PatientAnswer Function()>{
    'typed': () => const TypedAnswer('una dawas thunai, oluwa kakkuma'),
    'spoken': () => SpokenAnswer(
      Uint8List.fromList(List.generate(64, (i) => i)),
      mimeType: 'audio/mp4',
    ),
  };

  for (final MapEntry(key: kind, value: makeAnswer) in answers.entries) {
    group('a $kind answer', () {
      test('carries no name, phone, email, uid, profile id, device id, '
          'year of birth or history', () {
        final request = builder.build(_requestFor(makeAnswer()));

        for (final wire in _wireForms(request)) {
          for (final identifier in _forbidden) {
            expect(wire, isNot(contains(identifier)), reason: identifier);
          }
        }
      });

      test('carries nothing but reviewed content, the request\'s fields and '
          'the answer', () {
        final answer = makeAnswer();
        final request = builder.build(_requestFor(answer));
        final allowed = _allowed(content, answer);

        for (final wire in _wireForms(request)) {
          final strings = <String>{};
          final others = <Object?>[];
          _collect(jsonDecode(wire), strings, others);

          expect(strings.difference(allowed), isEmpty);
          expect(others, isEmpty, reason: 'no number may reach the model');
        }
      });
    });
  }

  test('the context sends the age band, never the year of birth', () {
    final request = builder.build(
      _requestFor(const TypedAnswer('una dawas thunai')),
    );
    final context = jsonDecode(request.context) as Map<String, Object?>;

    expect(context['age_band'], '18_to_64');
    expect(context.values, isNot(contains(_birthYear)));
  });
}
