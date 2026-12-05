import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';

final english = lookupAppLocalizations(const Locale('en'));

/// This year, as the profile screen sees it.
final thisYear = DateTime.now().year;

/// Opens the app as `main.dart` does, after whatever was on screen before,
/// as on a relaunch. [opener] stands in for the dialler.
Future<void> launch(
  WidgetTester tester, {
  required Onboarding onboarding,
  LanguageStore? languages,
  UrlOpener? opener,
}) async {
  final app = await SuwaMagaApp.load(
    languageStore: languages ?? InMemoryLanguageStore(AppLanguage.en),
    onboarding: onboarding,
  );
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    UrlOpenerScope(opener: opener ?? FakeUrlOpener(), child: app),
  );
  await tester.pumpAndSettle();
}

/// Onboarding over fakes: signed in as [signedIn] if given, with [profile]
/// saved if given.
Onboarding fakeOnboarding({
  AuthService? auth,
  AuthUser? signedIn,
  Profile? profile,
  ProfileStore? profiles,
  bool google = true,
}) => Onboarding(
  auth: auth ?? FakeAuthService(signedIn: signedIn),
  profiles: profiles ?? InMemoryProfileStore(profile),
  google: google,
);

const signedIn = AuthUser(uid: 'uid-signed-in');

/// A profile with no pregnancy question: a man of 40.
Profile manOf40() =>
    Profile(name: 'Sunil Perera', birthYear: thisYear - 40, sex: Sex.male);

/// Records what the app asked to open; opens nothing.
class FakeUrlOpener implements UrlOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// [FakeAuthService] that records each step, can hold a step until
/// [gate] completes, and throws [failure] from the step it names.
class ScriptedAuthService extends FakeAuthService {
  ScriptedAuthService({super.signedIn, this.failure, this.failOn});

  /// What to throw: an [AuthException] or anything else.
  Object? failure;

  /// `number`, `code` or `google`.
  String? failOn;

  Completer<void>? gate;
  final numbers = <String>[];
  final codes = <String>[];
  int googleTries = 0;

  Future<void> _step(String name) async {
    await gate?.future;
    if (failOn == name && failure != null) throw failure!;
  }

  @override
  Future<PhoneVerification> startPhoneSignIn(String phoneNumber) async {
    numbers.add(phoneNumber);
    await _step('number');
    return super.startPhoneSignIn(phoneNumber);
  }

  @override
  Future<AuthUser> confirmPhoneCode(
    PhoneVerification verification,
    String code,
  ) async {
    codes.add(code);
    await _step('code');
    return super.confirmPhoneCode(verification, code);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    googleTries++;
    await _step('google');
    return super.signInWithGoogle();
  }

  /// Signs in from outside the screen, as Android does when it reads the
  /// SMS itself.
  Future<AuthUser> signInFromOutside() => super.signInWithGoogle();
}

/// A profile store that fails to save, as a full or broken disk would.
class BrokenProfileStore extends InMemoryProfileStore {
  @override
  Future<void> save(Profile profile) async => throw StateError('disk full');
}

/// A profile store whose load fails.
class UnreadableProfileStore extends InMemoryProfileStore {
  @override
  Future<Profile?> load() async => throw StateError('unreadable');
}

Finder buttonLabelled(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

/// Types [text] into the one field on screen.
Future<void> typeIn(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}
