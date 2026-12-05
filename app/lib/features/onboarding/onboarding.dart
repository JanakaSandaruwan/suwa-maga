import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../auth/auth.dart';
import '../../core/contracts/contracts.dart';
import '../../storage/stores.dart';

/// Sign-in and the profile: what the onboarding screens use, and where a
/// launch opens (A1, A3).
class Onboarding {
  const Onboarding({
    required this.auth,
    required this.profiles,
    this.google = googleSignInEnabled,
    this.requireSignIn = true,
  });

  /// Firebase Auth and the profile kept on this phone.
  ///
  /// Sign-in is asked for once T03's `bootstrap.dart` has started Firebase.
  /// Before that it cannot succeed, so a launch opens home as it did before
  /// sign-in existed, rather than stopping at a screen that can only fail.
  factory Onboarding.onPhone() => Onboarding(
    auth: createAuthService(),
    profiles: createProfileStore(),
    requireSignIn: firebaseStarted(),
  );

  final AuthService auth;
  final ProfileStore profiles;

  /// Whether the sign-in screen offers a Google account as well as a mobile
  /// number ([googleSignInEnabled]).
  final bool google;

  /// Whether a launch sends a patient without an account to sign in. False
  /// only while Firebase is not started ([Onboarding.onPhone]).
  final bool requireSignIn;

  /// Where a launch opens once a language is saved (the language comes
  /// first, L2): sign-in while signed out (A1), then the profile until it is
  /// complete (A3), then home.
  ///
  /// This runs once, at launch. Nothing redirects after that, so no screen,
  /// the emergency card included, ever waits on the account.
  Future<String> startRoute() async {
    if (!requireSignIn) return Routes.home;
    if (auth.currentUser == null) return Routes.signIn;
    return afterSignIn();
  }

  /// Where a signed-in patient goes: the profile, created right after the
  /// first sign-in (A3), or home once there is one.
  Future<String> afterSignIn() async {
    try {
      return await profiles.load() == null ? Routes.profile : Routes.home;
    } catch (_) {
      return Routes.profile;
    }
  }
}

/// Puts the [Onboarding] above the screens. `SuwaMagaApp.load` gives it one;
/// widget tests that build the app without one get null, and the sign-in and
/// profile screens then show, but cannot sign in or save.
class OnboardingScope extends InheritedWidget {
  const OnboardingScope({
    super.key,
    required this.onboarding,
    required super.child,
  });

  final Onboarding? onboarding;

  static Onboarding? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OnboardingScope>()?.onboarding;

  @override
  bool updateShouldNotify(OnboardingScope oldWidget) =>
      onboarding != oldWidget.onboarding;
}
