import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import 'onboarding_test_support.dart';

void main() {
  Future<ScriptedAuthService> openSignIn(
    WidgetTester tester, {
    ScriptedAuthService? auth,
    Profile? profile,
    bool google = true,
    FakeUrlOpener? opener,
  }) async {
    final service = auth ?? ScriptedAuthService();
    await launch(
      tester,
      onboarding: fakeOnboarding(
        auth: service,
        profile: profile,
        google: google,
      ),
      opener: opener,
    );
    expect(find.byType(SignInScreen), findsOneWidget);
    return service;
  }

  Future<void> sendCode(WidgetTester tester, String number) async {
    await typeIn(tester, number);
    await tapText(tester, english.auth_send_code);
  }

  testWidgets('asks for a number or a Google account, with one line on what '
      'the account is for, and nothing else (A1, A2, UX 7)', (tester) async {
    await openSignIn(tester);

    expect(find.text(english.auth_title), findsOneWidget);
    expect(find.text(english.auth_purpose), findsOneWidget);
    // One field: the mobile number. No NIC, address or email (A2).
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(english.auth_number_label), findsOneWidget);
    // Two ways in: the code by SMS, and Google behind its switch.
    expect(buttonLabelled(english.auth_send_code), findsOneWidget);
    expect(buttonLabelled(english.auth_google), findsOneWidget);
    expect(googleSignInEnabled, isTrue, reason: 'A1/A2 decided 5 Dec 2026');
    for (final label in [english.auth_send_code, english.auth_google]) {
      expect(
        tester.getSize(buttonLabelled(label)).height,
        greaterThanOrEqualTo(minTapTarget),
        reason: 'Q7',
      );
    }
    // E1: the full-width 1990 button, before any sign-in.
    expect(find.text(english.common_call_1990_now), findsOneWidget);
  });

  testWidgets('with the Google switch off, the number alone', (tester) async {
    await openSignIn(tester, google: false);

    expect(find.text(english.auth_google), findsNothing);
    expect(find.text(english.auth_or), findsNothing);
    expect(buttonLabelled(english.auth_send_code), findsOneWidget);
  });

  testWidgets('the 1990 button dials with no account (E1)', (tester) async {
    final opener = FakeUrlOpener();
    await openSignIn(tester, opener: opener);

    await tester.tap(find.byType(Call1990Button));
    await tester.pumpAndSettle();

    expect(opener.opened, [Call1990Button.number]);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('a number and the code from the SMS sign in, and a first '
      'sign-in goes on to the profile (A1, A3)', (tester) async {
    final auth = await openSignIn(tester);

    await sendCode(tester, '077 123 4567');

    expect(auth.numbers, ['+94771234567']);
    expect(find.text(english.auth_code_title), findsOneWidget);
    expect(
      find.text(english.auth_code_sent('+94 77 123 4567')),
      findsOneWidget,
    );

    await typeIn(tester, '123456');
    await tapText(tester, english.auth_confirm);

    expect(auth.codes, ['123456']);
    expect(auth.currentUser, isNotNull);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('with a profile already on the phone, signing in goes home', (
    tester,
  ) async {
    await openSignIn(tester, profile: manOf40());

    await tapText(tester, english.auth_google);

    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a Google account signs in and goes on to the profile', (
    tester,
  ) async {
    final auth = await openSignIn(tester);

    await tapText(tester, english.auth_google);

    expect(auth.googleTries, 1);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('what is not a mobile number is not sent', (tester) async {
    final auth = await openSignIn(tester);

    await sendCode(tester, '011 234 5678');

    expect(auth.numbers, isEmpty);
    expect(find.text(english.auth_error_number), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget, reason: 'Q8');
  });

  for (final (failure, message) in [
    (AuthFailure.invalidNumber, english.auth_error_number),
    (AuthFailure.tooManyAttempts, english.auth_error_too_many),
    (AuthFailure.network, english.auth_error_network),
    (AuthFailure.unavailable, english.auth_error_unavailable),
  ]) {
    testWidgets('if the code cannot be sent (${failure.name}), says so and '
        'stays on the number', (tester) async {
      await openSignIn(
        tester,
        auth: ScriptedAuthService(
          failure: AuthException(failure),
          failOn: 'number',
        ),
      );

      await sendCode(tester, '0771234567');

      expect(find.text(message), findsOneWidget);
      expect(find.text(english.auth_send_code), findsOneWidget);
      expect(find.byType(Call1990Button), findsOneWidget);
    });
  }

  for (final (name, failure, message) in [
    (
      'a wrong code',
      const AuthException(AuthFailure.wrongCode),
      english.auth_error_wrong_code,
    ),
    (
      'an old code',
      const AuthException(AuthFailure.codeExpired),
      english.auth_error_code_expired,
    ),
    ('any other error', StateError('boom'), english.auth_error_unavailable),
  ]) {
    testWidgets('$name: says so, and the patient can try again', (
      tester,
    ) async {
      final auth = await openSignIn(
        tester,
        auth: ScriptedAuthService(failure: failure, failOn: 'code'),
      );
      await sendCode(tester, '0771234567');

      await typeIn(tester, '111111');
      await tapText(tester, english.auth_confirm);

      expect(find.text(message), findsOneWidget);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(auth.currentUser, isNull);

      auth.failure = null;
      await typeIn(tester, '123456');
      await tapText(tester, english.auth_confirm);
      expect(find.byType(ProfileScreen), findsOneWidget);
    });
  }

  testWidgets('a code that is not six digits is not sent', (tester) async {
    final auth = await openSignIn(tester);
    await sendCode(tester, '0771234567');

    await typeIn(tester, '1234');
    await tapText(tester, english.auth_confirm);

    expect(auth.codes, isEmpty);
    expect(find.text(english.auth_error_wrong_code), findsOneWidget);
  });

  testWidgets('closing the Google picker shows no error', (tester) async {
    await openSignIn(
      tester,
      auth: ScriptedAuthService(
        failure: const AuthException(AuthFailure.cancelled),
        failOn: 'google',
      ),
    );

    await tapText(tester, english.auth_google);

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('a new code goes to the same number; a different number goes '
      'back with the number kept', (tester) async {
    final auth = await openSignIn(tester);
    await sendCode(tester, '0771234567');

    await tapText(tester, english.auth_resend);
    expect(auth.numbers, ['+94771234567', '+94771234567']);
    expect(find.text(english.auth_code_title), findsOneWidget);

    await tapText(tester, english.auth_change_number);
    expect(find.text(english.auth_send_code), findsOneWidget);
    expect(find.text('0771234567'), findsOneWidget);
  });

  testWidgets('Android back on the code goes back to the number, not out', (
    tester,
  ) async {
    await openSignIn(tester);
    await sendCode(tester, '0771234567');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text(english.auth_send_code), findsOneWidget);
  });

  testWidgets('while a code is on its way, it waits, and nothing can be '
      'tapped twice; the 1990 button still works', (tester) async {
    final opener = FakeUrlOpener();
    final auth = ScriptedAuthService()..gate = Completer<void>();
    await openSignIn(tester, auth: auth, opener: opener);

    await typeIn(tester, '0771234567');
    await tester.tap(find.text(english.auth_send_code));
    await tester.pump();

    expect(find.text(english.onboarding_wait), findsOneWidget);
    final send = tester.widget<ButtonStyleButton>(
      buttonLabelled(english.auth_send_code),
    );
    expect(send.onPressed, isNull);
    await tester.tap(find.byType(Call1990Button));
    await tester.pump();
    expect(opener.opened, [Call1990Button.number]);

    auth.gate!.complete();
    await tester.pumpAndSettle();
    expect(auth.numbers, hasLength(1));
    expect(find.text(english.auth_code_title), findsOneWidget);
  });

  testWidgets('signed in from outside the screen, as when Android reads the '
      'SMS itself, it goes on', (tester) async {
    final auth = await openSignIn(tester);
    await sendCode(tester, '0771234567');

    await auth.signInFromOutside();
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('already signed in when it opens, it goes on', (tester) async {
    final auth = ScriptedAuthService(signedIn: signedIn);
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: FakeUrlOpener(),
        child: SuwaMagaApp(
          initialLocation: Routes.signIn,
          onboarding: fakeOnboarding(auth: auth, profile: manOf40()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('with no sign-in wired in, it shows and fails gracefully', (
    tester,
  ) async {
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: FakeUrlOpener(),
        child: const SuwaMagaApp(initialLocation: Routes.signIn),
      ),
    );
    await tester.pumpAndSettle();

    await sendCode(tester, '0771234567');

    expect(find.text(english.auth_error_unavailable), findsOneWidget);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget);
  });

  testWidgets('in Sinhala and Tamil too (L1)', (tester) async {
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      await launch(
        tester,
        onboarding: fakeOnboarding(),
        languages: InMemoryLanguageStore(language),
      );

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(
        Localizations.localeOf(tester.element(find.byType(SignInScreen))),
        Locale(language.code),
      );
      expect(tester.takeException(), isNull);
    }
  });

  // The Sinhala and Tamil strings run longer than the English (L1). Both
  // steps of sign-in and every message they can show, on a small phone (Q5),
  // at normal and at double text size. The text is drawn in the test font,
  // one square an em wide per character, so the lines here are longer than a
  // phone's; language/real_font_fit_test.dart measures the button labels in
  // the bundled fonts.
  group('layout in Sinhala and Tamil (L1, Q5)', () {
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      final strings = lookupAppLocalizations(Locale(language.code));
      for (final textScale in [1.0, 2.0]) {
        final setting = '${language.name} at 360x640, text at ${textScale}x';

        Future<ScriptedAuthService> openSignInOnPhone(
          WidgetTester tester,
        ) async {
          usePhone(tester, textScale: textScale);
          final auth = ScriptedAuthService();
          await launch(
            tester,
            onboarding: fakeOnboarding(auth: auth),
            languages: InMemoryLanguageStore(language),
          );
          expect(find.byType(SignInScreen), findsOneWidget);
          // E1: the full-width 1990 button, above both steps.
          expect(find.text(strings.common_call_1990_now), findsOneWidget);
          return auth;
        }

        testWidgets('the number step, each message it can show and the wait '
            'fit ($setting)', (tester) async {
          final auth = await openSignInOnPhone(tester);

          // The number, the SMS button, "or", and the Google button.
          for (final text in [
            strings.auth_title,
            strings.auth_purpose,
            strings.auth_number_label,
            strings.auth_send_code,
            strings.auth_or,
            strings.auth_google,
          ]) {
            await scrollTo(tester, find.text(text));
          }
          await expectFitsPhone(tester, reason: 'number');

          // What is not a mobile number is never sent.
          await scrollToAndType(tester, '011 234 5678');
          await scrollToAndTap(tester, strings.auth_send_code);
          await scrollTo(tester, find.text(strings.auth_error_number));
          await expectFitsPhone(tester, reason: 'not a mobile number');
          expect(auth.numbers, isEmpty);

          // What the screen says when the code cannot be sent.
          await scrollToAndType(tester, '0771234567');
          auth.failOn = 'number';
          for (final (failure, message) in [
            (AuthFailure.tooManyAttempts, strings.auth_error_too_many),
            (AuthFailure.network, strings.auth_error_network),
            (AuthFailure.unavailable, strings.auth_error_unavailable),
          ]) {
            auth.failure = AuthException(failure);
            await scrollToAndTap(tester, strings.auth_send_code);
            await scrollTo(tester, find.text(message));
            await expectFitsPhone(tester, reason: failure.name);
          }

          // While the code is on its way.
          auth
            ..failure = null
            ..gate = Completer<void>();
          await scrollTo(tester, find.text(strings.auth_send_code));
          await tester.tap(find.text(strings.auth_send_code));
          await tester.pump();
          await scrollTo(
            tester,
            find.text(strings.onboarding_wait),
            settle: false,
          );
          await expectFitsPhone(tester, reason: 'waiting');
          auth.gate!.complete();
          await tester.pumpAndSettle();
          await scrollTo(tester, find.text(strings.auth_code_title));
        });

        testWidgets('the code step and each message it can show fit '
            '($setting)', (tester) async {
          final auth = await openSignInOnPhone(tester);
          await scrollToAndType(tester, '077 123 4567');
          await scrollToAndTap(tester, strings.auth_send_code);

          // The number the code went to, the code, Sign in, and the two
          // ways back.
          for (final text in [
            strings.auth_code_title,
            strings.auth_code_sent('+94 77 123 4567'),
            strings.auth_code_label,
            strings.auth_confirm,
            strings.auth_resend,
            strings.auth_change_number,
          ]) {
            await scrollTo(tester, find.text(text));
          }
          await expectFitsPhone(tester, reason: 'code');

          // What the screen says when the code is wrong or too old.
          await scrollToAndType(tester, '111111');
          auth.failOn = 'code';
          for (final (failure, message) in [
            (AuthFailure.wrongCode, strings.auth_error_wrong_code),
            (AuthFailure.codeExpired, strings.auth_error_code_expired),
          ]) {
            auth.failure = AuthException(failure);
            await scrollToAndTap(tester, strings.auth_confirm);
            await scrollTo(tester, find.text(message));
            await expectFitsPhone(tester, reason: failure.name);
          }
          expect(find.byType(SignInScreen), findsOneWidget);

          // The buttons still work at this size: the right code signs in.
          auth.failure = null;
          await scrollToAndType(tester, '123456');
          await scrollToAndTap(tester, strings.auth_confirm);
          expect(find.byType(ProfileScreen), findsOneWidget);
        });
      }
    }
  });
}
