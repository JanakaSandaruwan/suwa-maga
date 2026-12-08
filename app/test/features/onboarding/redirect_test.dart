import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';
import 'package:suwa_maga/storage/stores.dart';

import '../../fakes/fakes.dart';
import 'onboarding_test_support.dart';

void main() {
  Locale localeOf(WidgetTester tester, Type screen) =>
      Localizations.localeOf(tester.element(find.byType(screen)));

  group('where a launch opens', () {
    testWidgets('a saved language but no account: sign-in, not home, in '
        'that language (A1)', (tester) async {
      await launch(
        tester,
        onboarding: fakeOnboarding(profile: manOf40()),
        languages: InMemoryLanguageStore(AppLanguage.si),
      );

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(localeOf(tester, SignInScreen), const Locale('si'));
    });

    testWidgets('an account but no profile: the profile (A3)', (tester) async {
      await launch(tester, onboarding: fakeOnboarding(signedIn: signedIn));

      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('an account and a profile: home', (tester) async {
      await launch(
        tester,
        onboarding: fakeOnboarding(signedIn: signedIn, profile: manOf40()),
      );

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('no language yet: the language first, account or not (L2)', (
      tester,
    ) async {
      for (final onboarding in [
        fakeOnboarding(),
        fakeOnboarding(signedIn: signedIn, profile: manOf40()),
      ]) {
        await launch(
          tester,
          onboarding: onboarding,
          languages: InMemoryLanguageStore(),
        );

        expect(find.byType(LanguageScreen), findsOneWidget);
      }
    });

    testWidgets('a profile that cannot be read: the profile, asked again', (
      tester,
    ) async {
      await launch(
        tester,
        onboarding: fakeOnboarding(
          signedIn: signedIn,
          profiles: UnreadableProfileStore(),
        ),
      );

      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('while sign-in cannot work (Firebase not started), home, as '
        'before T12, rather than a screen that can only fail', (tester) async {
      await launch(
        tester,
        onboarding: Onboarding(
          auth: FakeAuthService(),
          profiles: InMemoryProfileStore(),
          requireSignIn: false,
        ),
      );

      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  testWidgets('a first open goes language, sign-in, profile, home; the next '
      'launch opens home', (tester) async {
    final languages = InMemoryLanguageStore();
    final onboarding = fakeOnboarding();
    await launch(tester, onboarding: onboarding, languages: languages);

    await tapText(tester, english.language_english);
    expect(find.byType(SignInScreen), findsOneWidget);
    await typeIn(tester, '0771234567');
    await tapText(tester, english.auth_send_code);
    await typeIn(tester, '123456');
    await tapText(tester, english.auth_confirm);
    expect(find.byType(ProfileScreen), findsOneWidget);
    await typeIn(tester, 'Nimal');
    await tapText(tester, english.profile_next);
    await typeIn(tester, '1980');
    await tapText(tester, english.profile_next);
    await tapText(tester, english.profile_male);
    expect(find.byType(HomeScreen), findsOneWidget);

    await launch(tester, onboarding: onboarding, languages: languages);

    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a first open before Firebase starts (T03) goes language, '
      'profile, home: never a sign-in that can only fail', (tester) async {
    final profiles = InMemoryProfileStore();
    final onboarding = Onboarding(
      // The app's own service, as it is until bootstrap starts Firebase.
      auth: FirebaseAuthService(firebase: () => null),
      profiles: profiles,
      requireSignIn: false,
    );
    await launch(
      tester,
      onboarding: onboarding,
      languages: InMemoryLanguageStore(),
    );

    await tapText(tester, english.language_english);
    expect(find.byType(SignInScreen), findsNothing);
    expect(find.byType(ProfileScreen), findsOneWidget);
    await typeIn(tester, 'Nimal');
    await tapText(tester, english.profile_next);
    await typeIn(tester, '1980');
    await tapText(tester, english.profile_next);
    await tapText(tester, english.profile_male);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(profiles.profile?.name, 'Nimal');
  });

  testWidgets('the redirect runs at launch only: a signed-out patient on the '
      'emergency card stays there (E2)', (tester) async {
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: FakeUrlOpener(),
        child: SuwaMagaApp(
          initialLocation: Routes.emergency,
          onboarding: fakeOnboarding(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EmergencyScreen), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget);
  });

  group('the app\'s own onboarding', () {
    test('uses Firebase sign-in and the profile kept on this phone', () {
      final onboarding = Onboarding.onPhone();

      expect(onboarding.auth, isA<FirebaseAuthService>());
      expect(onboarding.profiles, isA<OnDeviceProfileStore>());
      expect(onboarding.google, googleSignInEnabled);
    });

    test('asks for sign-in once T03\'s bootstrap has started Firebase, and '
        'not before', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      setupFirebaseCoreMocks();

      expect(Onboarding.onPhone().requireSignIn, isFalse);

      // As bootstrap.dart does. On a phone the config comes from the native
      // file a machine supplies for that platform (google-services.json or
      // GoogleService-Info.plist); here it is the mock's.
      await Firebase.initializeApp();

      expect(Onboarding.onPhone().requireSignIn, isTrue);
    });
  });
}
