import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// The `--dart-define` names of the App Check debug tokens, one for each
/// platform, as the Firebase console registers one for each app.
const androidDebugTokenDefine = 'APP_CHECK_DEBUG_TOKEN_ANDROID';
const iosDebugTokenDefine = 'APP_CHECK_DEBUG_TOKEN_IOS';

/// Starts Firebase from the config file the build was given, or throws.
typedef FirebaseStarter = Future<void> Function();

/// Turns App Check on with the debug provider. With no token for the
/// platform the Firebase SDK makes its own, which the project does not know.
typedef AppCheckStarter = Future<void> Function({
  String? androidDebugToken,
  String? iosDebugToken,
});

/// Start-up work before the first frame: Firebase, then App Check.
///
/// Firebase starts from a config file that holds an API key, so the file is
/// git-ignored and every machine supplies its own copy:
/// `android/app/google-services.json` and
/// `ios/Runner/GoogleService-Info.plist` (docs/architecture.md, One-time
/// setup). A build without it still runs. This reports the error, the way
/// `main.dart` does for a missing content bundle, and returns:
/// `firebaseStarted()` stays false, so nobody is asked to sign in and a typed
/// answer falls back to tapping, while the 1990 button and the emergency card
/// work as ever (E1, E2).
///
/// Neither step goes to the network, and [limit] bounds the wait whatever a
/// plugin does, so the first frame never hangs on Firebase.
///
/// App Check uses the debug provider on both platforms for now (#4). Its
/// tokens come in when the app is built or run, as
/// `--dart-define=APP_CHECK_DEBUG_TOKEN_ANDROID=…` and
/// `--dart-define=APP_CHECK_DEBUG_TOKEN_IOS=…`, or from a git-ignored file
/// named with `--dart-define-from-file`. They are never written in the repo
/// and this never logs them. A build made with a token must stay inside the
/// team: whoever has the app can read the token out of it.
///
/// Tests pass their own [startFirebase] and [startAppCheck].
Future<void> bootstrap({
  FirebaseStarter startFirebase = _startFirebase,
  AppCheckStarter startAppCheck = _startAppCheck,
  String androidDebugToken = const String.fromEnvironment(
    androidDebugTokenDefine,
  ),
  String iosDebugToken = const String.fromEnvironment(iosDebugTokenDefine),
  Duration limit = const Duration(seconds: 5),
}) async {
  var firebaseUp = false;
  try {
    await Future.sync(() async {
      await startFirebase();
      firebaseUp = true;
      await startAppCheck(
        androidDebugToken: _given(androidDebugToken),
        iosDebugToken: _given(iosDebugToken),
      );
    }).timeout(limit);
  } catch (error, stack) {
    // Read once, here: after a timeout the start may still finish, and the
    // hint below is only built when the report is printed.
    final started = firebaseUp;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'suwa_maga',
        context: ErrorDescription(
          started ? 'starting App Check' : 'starting Firebase',
        ),
        informationCollector: () => [
          ErrorHint(
            started
                ? 'Firebase is started, without App Check. Once App Check is '
                      'enforced, Firebase refuses what this app sends.'
                : 'The app runs without Firebase: no sign-in, and typed or '
                      'spoken answers fall back to tapping. If this build '
                      'should have Firebase, check that its config file is '
                      'there: android/app/google-services.json or '
                      'ios/Runner/GoogleService-Info.plist '
                      '(docs/architecture.md, One-time setup).',
          ),
        ],
      ),
    );
  }
}

/// [token], or null when the build was given none.
String? _given(String token) => token.isEmpty ? null : token;

/// The default app, from the config file the build was given.
Future<void> _startFirebase() => Firebase.initializeApp();

Future<void> _startAppCheck({
  String? androidDebugToken,
  String? iosDebugToken,
}) => FirebaseAppCheck.instance.activate(
  providerAndroid: AndroidDebugProvider(debugToken: androidDebugToken),
  providerApple: AppleDebugProvider(debugToken: iosDebugToken),
);
