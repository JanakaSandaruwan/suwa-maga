// Onboarding with the assessment flow above the app, as main.dart wires it:
// the profile the patient saves is the one the flow reads (A3, P2, X2), and
// a Google account's email reaches no storage, screen or request (A2).
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/core/content/content_loader.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';
import 'package:suwa_maga/flow/assessment_flow.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/main.dart' show loadAssessmentFlow;
import 'package:suwa_maga/storage/stores.dart';

import '../../auth/firebase_fakes.dart';
import '../../fakes/fakes.dart';
import '../../flow/flow_support.dart'
    show LoggingEngine, ScriptedExtractor, flowContent, typeAnswer;
import '../../gemini/gemini_test_support.dart' show contentWithModel;
import 'onboarding_test_support.dart';

/// The flow over the flow tests' content, reading [onboarding]'s profiles.
class _Rig {
  _Rig(this.onboarding) {
    flow = AssessmentFlow(
      content: content,
      redFlags: ContentRedFlagMatcher(content.redFlags.rules),
      engine: engine,
      cards: ContentCardBuilder(content),
      extractor: model,
      profiles: onboarding.profiles,
      year: () => thisYear,
    );
  }

  final Onboarding onboarding;
  final content = flowContent();
  final log = <String>[];
  late final engine = LoggingEngine(TableDifferentialEngine(content), log);
  late final model = ScriptedExtractor(log);
  late final AssessmentFlow flow;

  /// Pumps [app] with the flow above it, after whatever was on screen.
  Future<void> pump(WidgetTester tester, Widget app) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: FakeUrlOpener(),
        child: AssessmentScope(driver: flow, child: app),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> launch(WidgetTester tester, LanguageStore languages) async =>
      pump(
        tester,
        await SuwaMagaApp.load(
          languageStore: languages,
          onboarding: onboarding,
        ),
      );
}

Future<void> fillProfile(
  WidgetTester tester, {
  required String name,
  required int birthYear,
  required String sex,
}) async {
  expect(find.byType(ProfileScreen), findsOneWidget);
  await typeIn(tester, name);
  await tapText(tester, english.profile_next);
  await typeIn(tester, '$birthYear');
  await tapText(tester, english.profile_next);
  await tapText(tester, sex);
}

void main() {
  testWidgets('a patient the flow sends to the profile (no profile yet) is '
      'back home once it is saved, and the next tap starts the assessment '
      'with it (A3)', (tester) async {
    final rig = _Rig(fakeOnboarding(signedIn: signedIn));
    await rig.pump(tester, SuwaMagaApp(onboarding: rig.onboarding));

    await tapText(tester, 'Fever');
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(rig.engine.inputs, isEmpty, reason: 'no guessed age or sex');

    await fillProfile(
      tester,
      name: 'Sunil',
      birthYear: thisYear - 70,
      sex: english.profile_male,
    );
    expect(find.byType(HomeView), findsOneWidget);

    await tapText(tester, 'Fever');
    expect(find.byType(QuestionView), findsOneWidget);
    // The age band from the year of birth, and the sex (P2, X2).
    final input = rig.engine.inputs.single;
    expect(input.ageBand, AgeBand.age65Plus);
    expect(input.sex, Sex.male);
  });

  testWidgets('first open to the first question: language, sign-in, '
      'profile, home, assessment with that profile', (tester) async {
    final rig = _Rig(fakeOnboarding());
    await rig.launch(tester, InMemoryLanguageStore());

    await tapText(tester, english.language_english);
    await tapText(tester, english.auth_google);
    await fillProfile(
      tester,
      name: 'Kamala',
      birthYear: thisYear - 4,
      sex: english.profile_female,
    );
    await tapText(tester, 'Fever');

    expect(find.byType(QuestionView), findsOneWidget);
    expect(rig.engine.inputs.single.ageBand, AgeBand.under5);
    expect(rig.engine.inputs.single.sex, Sex.female);
  });

  testWidgets('main.dart\'s flow reads the profile kept on this phone', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final flow = (await loadAssessmentFlow(
      assets: _Assets({ContentLoader.assetPath: sampleContentJson()}),
    ))!;
    final presentation = flow.home.presentations.single.label.en;
    Future<void> open() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        UrlOpenerScope(
          opener: FakeUrlOpener(),
          child: AssessmentScope(driver: flow, child: const SuwaMagaApp()),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open();
    await tapText(tester, presentation);
    expect(
      find.byType(ProfileScreen),
      findsOneWidget,
      reason: 'a store with no profile, not the fallback patient',
    );

    await createProfileStore().save(manOf40());
    await open();
    await tapText(tester, presentation);
    expect(find.byType(QuestionView), findsOneWidget);
  });

  testWidgets('A2: a Google account\'s email reaches no storage, screen or '
      'model request, and is never even read', (tester) async {
    const email = 'kamala.private@example.com';
    SharedPreferences.setMockInitialValues({});
    personalReads.clear();
    final firebase = FakeFirebaseAuth(email: email);
    final rig = _Rig(
      Onboarding(
        auth: FirebaseAuthService(
          firebase: () => firebase,
          google: () async => FakeGoogleAccount(email: email),
        ),
        profiles: createProfileStore(),
      ),
    );
    final shown = <String>[];
    void readScreen() {
      for (final element in find.byType(RichText).evaluate()) {
        shown.add(
          (element.widget as RichText).text.toPlainText(
            includePlaceholders: false,
          ),
        );
      }
      for (final element in find.byType(EditableText).evaluate()) {
        shown.add((element.widget as EditableText).controller.text);
      }
    }

    await rig.launch(tester, createLanguageStore());
    readScreen();
    await tapText(tester, english.language_english);
    expect(find.byType(SignInScreen), findsOneWidget);
    readScreen();
    await tapText(tester, english.auth_google);
    readScreen();
    await fillProfile(
      tester,
      name: 'Kamala',
      birthYear: thisYear - 30,
      sex: english.profile_female,
    );
    readScreen();
    await tapText(tester, english.profile_no);
    readScreen();
    await tapText(tester, 'Fever');
    await tapText(tester, 'No');
    rig.model.reply(const ExtractionResult(answers: {'q_days': 'under_3'}));
    await typeAnswer(tester, 'two days');
    await tester.pumpAndSettle();
    readScreen();

    // Signed in with Google, and the email was never read.
    expect(firebase.credentials.single.providerId, 'google.com');
    expect(personalReads, isEmpty);

    // Not on any screen along the way.
    expect(shown, isNotEmpty);
    expect(shown.where((text) => text.contains(email)), isEmpty);

    // Not on the phone: the language and the profile, and nothing else.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {
      OnDeviceLanguageStore.key,
      OnDeviceProfileStore.key,
    });
    for (final key in prefs.getKeys()) {
      expect('${prefs.get(key)}', isNot(contains(email)), reason: key);
    }

    // Not in the model request, built as the app builds it.
    final request = rig.model.requests.single;
    expect(request.ageBand, AgeBand.age18To64);
    expect(request.sex, Sex.female);
    final built = RequestBuilder(contentWithModel()).build(request);
    final body = jsonEncode({
      'system': built.systemInstruction,
      'context': built.context,
      'schema': built.responseSchema,
      'answer': 'two days',
    });
    expect(body, isNot(contains(email)));
    expect(body, isNot(contains('@')));
  });
}

/// Assets holding only [files].
class _Assets extends CachingAssetBundle {
  _Assets(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_text(key))));

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      _text(key);

  String _text(String key) =>
      files[key] ?? (throw FlutterError('Unable to load asset: $key'));
}
