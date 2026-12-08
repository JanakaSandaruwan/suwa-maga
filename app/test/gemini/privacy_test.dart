// X1, X2: nothing identifying reaches the model, in the body or the headers.
// Only the answer, language, age band, sex, the bank's ids (with their
// reviewed text) and the current question may. A table request (#160) may
// carry less: the problem text, language, age band and sex.
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/firebase_gemini_transport.dart';
import 'package:suwa_maga/gemini/gemini_model.dart';
import 'package:suwa_maga/gemini/header_filter.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/gemini/table_prompt.dart';
import 'package:suwa_maga/gemini/table_request.dart';
import 'package:suwa_maga/gemini/table_schema.dart';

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

/// A Firebase ID token as the SDK would attach it: it holds the uid and the
/// phone number (here base64 of `{"user_id": …, "phone_number": …}`).
final _idToken =
    'eyJhbGciOiJSUzI1NiJ9.'
    '${base64Url.encode(utf8.encode(jsonEncode({'user_id': _uid, 'phone_number': _phone})))}'
    '.c2lnbmF0dXJl';
const _appCheckToken = 'app-check-token-for-the-app';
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

/// [_forbidden] for a whole table request. The table prompt and schema name
/// the four bands, the same for every patient, so the band of the earlier
/// session cannot be looked for as a string in the whole request. It is
/// looked for in the parts that differ from patient to patient instead.
final _forbiddenInTableRequest = [
  for (final identifier in _forbidden)
    if (identifier != _history.single.band!.json) identifier,
];

/// What the flow would pass for a table: the patient's words for the
/// problem, and the same language, age band and sex as for an extraction.
TableRequest _tableRequestFor(String problem) => TableRequest(
  problem: problem,
  language: AppLanguage.si,
  ageBand: _band(_profile.birthYear, 2026),
  sex: _profile.sex,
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

/// Takes the thinking setting out of a wire form, after checking it is
/// exactly the app's constant. Nothing else is taken out. Until #136 a
/// temperature and a thinking budget came out here, the only numbers a
/// request could carry. `gemini-3.5-flash-lite` ignores a temperature and
/// takes a thinking level, not a budget, so a request now carries no number
/// at all.
///
/// [level] is the constant the request must carry: an extraction's unless a
/// table request's is passed, which has had its own since #174.
Map<String, Object?> _withoutThinking(
  String wire, {
  String level = geminiThinkingLevel,
}) {
  final json = jsonDecode(wire) as Map<String, Object?>;
  final config = json['generationConfig']! as Map<String, Object?>;
  expect(config.remove('thinkingConfig'), {'thinkingLevel': level});
  return json;
}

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

/// Strings that may reach the model in a table request: the prompt, the
/// schema, the request's own enums, the JSON structure around them, and the
/// problem text. No reviewed content and no question bank: there is none.
Set<String> _allowedForTable(String problem) {
  final strings = <String>{tablePrompt, problem};
  _collect(tableResponseSchema(), strings, []);
  strings.addAll([
    AppLanguage.si.code,
    AgeBand.age18To64.json,
    Sex.female.json,
    // Request structure.
    'systemInstruction', 'role', 'system', 'parts', 'text', 'contents',
    'user', 'generationConfig', 'responseMimeType', 'application/json',
    'responseJsonSchema',
    // Context structure.
    'language', 'age_band', 'sex',
  ]);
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
          _collect(_withoutThinking(wire), strings, others);

          expect(strings.difference(allowed), isEmpty);
          expect(others, isEmpty, reason: 'no number may reach the model');
        }
      });
    });
  }

  group('a table request', () {
    const problem = 'mage kakula ridenawa, dawas dekak';

    test('carries no name, phone, email, uid, profile id, device id, '
        'year of birth or history', () {
      final request = builder.buildTable(_tableRequestFor(problem));

      expect(_forbiddenInTableRequest, hasLength(_forbidden.length - 1));
      for (final wire in _wireForms(request)) {
        for (final identifier in _forbiddenInTableRequest) {
          expect(wire, isNot(contains(identifier)), reason: identifier);
        }
      }
    });

    test('carries nothing of the history: outside the prompt and the '
        'schema, which are the same for every patient, not even a band', () {
      final request = builder.buildTable(_tableRequestFor(problem));

      for (final wire in _wireForms(request)) {
        final json = jsonDecode(wire) as Map<String, Object?>;
        expect(json.remove('systemInstruction'), isNotNull);
        expect(
          (json['generationConfig']! as Map<String, Object?>).remove(
            'responseJsonSchema',
          ),
          tableResponseSchema(),
        );
        final rest = jsonEncode(json);

        expect(rest, contains(problem));
        for (final identifier in _forbidden) {
          expect(rest, isNot(contains(identifier)), reason: identifier);
        }
      }
    });

    test('carries nothing but the prompt, the schema, the language, age '
        'band and sex, and the problem text', () {
      final request = builder.buildTable(_tableRequestFor(problem));
      final allowed = _allowedForTable(problem);

      for (final wire in _wireForms(request)) {
        final strings = <String>{};
        final others = <Object?>[];
        _collect(
          _withoutThinking(wire, level: geminiTableThinkingLevel),
          strings,
          others,
        );

        expect(strings.difference(allowed), isEmpty);
        expect(others, isEmpty, reason: 'no number may reach the model');
      }
    });

    test('holds the problem text, language, age band and sex and nothing '
        'else', () {
      final request = builder.buildTable(_tableRequestFor(problem));

      expect(jsonDecode(request.context), {
        'language': 'si',
        'age_band': '18_to_64',
        'sex': 'female',
      });
      expect((request.answer as GeminiText).text, problem);
      // The four parts of a request: the prompt and the schema are constants
      // of the app, the same for every patient.
      expect(request.systemInstruction, tablePrompt);
      expect(request.responseSchema, tableResponseSchema());
    });

    test('carries nothing from the content bundle or the question bank', () {
      final wire = jsonEncode(
        builder.buildTable(_tableRequestFor(problem)).toJson(),
      );

      for (final q in content.presentations.single.questions) {
        expect(wire, isNot(contains(q.text.en)), reason: q.id);
        expect(wire, isNot(contains('"${q.id}"')), reason: q.id);
      }
      expect(wire, isNot(contains(content.model!.prompt)));
      expect(wire, isNot(contains('current_question')));
    });
  });

  test('the context sends the age band, never the year of birth', () {
    final request = builder.build(
      _requestFor(const TypedAnswer('una dawas thunai')),
    );
    final context = jsonDecode(request.context) as Map<String, Object?>;

    expect(context['age_band'], '18_to_64');
    expect(context.values, isNot(contains(_birthYear)));
  });

  group('the headers of a call', () {
    late FirebaseApp app;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      setupFirebaseCoreMocks();
      app = await Firebase.initializeApp(
        name: 'gemini-privacy-test',
        options: const FirebaseOptions(
          apiKey: 'test-api-key',
          appId: 'test-app-id',
          messagingSenderId: 'test-sender',
          projectId: 'test-project',
        ),
      );
      // A patient is signed in, and App Check is on, as after T03 and T12.
      app.registerService<FirebaseAuth>(_SignedInAuth());
      app.registerService<FirebaseAppCheck>(_FakeAppCheck());
    });

    /// Answers every call with an empty extraction and keeps the requests.
    MockClient recorder(List<http.Request> sent) => MockClient((request) async {
      sent.add(request);
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'role': 'model',
                'parts': [
                  {
                    'text':
                        '{"answers":{},"uncertain":[],"nothing_matched":true}',
                  },
                ],
              },
              'finishReason': 'STOP',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    test('without the filter, firebase_ai would send the patient\'s ID '
        'token', () async {
      final sent = <http.Request>[];
      final unfiltered = FirebaseAI.agentPlatform(
        app: app,
        location: vertexLocation,
      ).generativeModel(model: geminiModel, httpClient: recorder(sent));

      await unfiltered.generateContent([Content.text('sample')]);

      expect(sent.single.headers['Authorization'], 'Firebase $_idToken');
    });

    test('carry no ID token, uid, phone, email or other identifier', () async {
      final sent = <http.Request>[];
      final transport = FirebaseGeminiTransport(
        app: app,
        httpClient: recorder(sent),
      );

      await transport.send(
        RequestBuilder(contentWithModel())
            .build(_requestFor(const TypedAnswer('una dawas thunai'))),
      );

      final headers = sent.single.headers;
      expect(
        headers.keys.map((name) => name.toLowerCase()),
        everyElement(isIn(allowedGeminiHeaders)),
      );
      expect(
        headers.keys.map((name) => name.toLowerCase()),
        isNot(contains('authorization')),
      );
      final wire = jsonEncode(headers);
      for (final identifier in [
        _idToken,
        'Firebase ',
        ..._forbidden,
        'test-sender',
      ]) {
        expect(wire, isNot(contains(identifier)), reason: identifier);
      }
      // App Check stays: it attests the app, not the person.
      expect(headers['X-Firebase-AppCheck'], _appCheckToken);
    });

    test('of a table request carry no ID token, uid, phone, email or other '
        'identifier', () async {
      final sent = <http.Request>[];
      final transport = FirebaseGeminiTransport(
        app: app,
        httpClient: recorder(sent),
      );

      await transport.send(
        RequestBuilder(contentWithModel())
            .buildTable(_tableRequestFor('mage kakula ridenawa')),
      );

      final headers = sent.single.headers;
      expect(
        headers.keys.map((name) => name.toLowerCase()),
        everyElement(isIn(allowedGeminiHeaders)),
      );
      final wire = jsonEncode(headers);
      for (final identifier in [
        _idToken,
        'Firebase ',
        ..._forbidden,
        'test-sender',
      ]) {
        expect(wire, isNot(contains(identifier)), reason: identifier);
      }
      // The body that went out is the builder's request and nothing more.
      final body = sent.single.body;
      for (final identifier in [_idToken, ..._forbiddenInTableRequest]) {
        expect(body, isNot(contains(identifier)), reason: identifier);
      }
      expect(body, contains('mage kakula ridenawa'));
    });
  });
}

class _SignedInAuth implements FirebaseAuth {
  @override
  User? get currentUser => _SignedInUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedInUser implements User {
  @override
  String get uid => _uid;

  @override
  String? get phoneNumber => _phone;

  @override
  String? get email => _email;

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => _idToken;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAppCheck implements FirebaseAppCheck {
  @override
  Future<String?> getToken([bool? forceRefresh]) async => _appCheckToken;

  @override
  Future<String> getLimitedUseToken() async => _appCheckToken;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
