import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/contracts/auth_service.dart';
import 'auth_exception.dart';

/// Whether T03's `bootstrap.dart` has started Firebase, so sign-in can work.
bool firebaseStarted() =>
    Firebase.apps.any((app) => app.name == defaultFirebaseAppName);

/// Shows Google's account picker and returns the account chosen.
typedef GoogleAuthenticate = Future<GoogleSignInAccount> Function();

/// Signs out of Google Sign-In itself, which keeps its own session apart from
/// Firebase's (on an iPhone, in the keychain).
typedef GoogleSignOut = Future<void> Function();

/// The app's [AuthService]: Firebase Auth, by mobile number and a one-time
/// code, or by Google account (A1/A2 decided 5 Dec 2026: phone and Google).
/// Everything else codes against [AuthService], so this can be swapped (A7).
///
/// Only the uid leaves this class (X1). It never reads a Google account's
/// email, name or photo, nor anything but the uid from the Firebase user
/// (A2): from Google it takes the ID token alone and hands it to Firebase.
///
/// Until Firebase is started, nobody is signed in, [userChanges] is silent
/// and every sign-in fails with [AuthFailure.unavailable]; the app keeps
/// running.
class FirebaseAuthService implements AuthService {
  /// [googleEnabled] is the Google switch (`googleSignInEnabled`): off, Google
  /// Sign-In is never touched, not even to sign out. Tests pass fakes for
  /// [firebase] (null while Firebase is not started), [google] and
  /// [googleSignOut].
  FirebaseAuthService({
    FirebaseAuth? Function()? firebase,
    GoogleAuthenticate? google,
    GoogleSignOut? googleSignOut,
    this._googleEnabled = true,
  }) : _firebase = firebase ?? _firebaseIfStarted,
       _google = google ?? _googleAccount,
       _googleSignOut = googleSignOut ?? _googleAccountSignOut;

  /// How long to wait for Firebase to send the SMS, or say it cannot.
  static const codeTimeout = Duration(minutes: 2);

  final FirebaseAuth? Function() _firebase;
  final GoogleAuthenticate _google;
  final GoogleSignOut _googleSignOut;
  final bool _googleEnabled;

  static FirebaseAuth? _firebaseIfStarted() =>
      firebaseStarted() ? FirebaseAuth.instance : null;

  FirebaseAuth _started() =>
      _firebase() ?? (throw const AuthException(AuthFailure.unavailable));

  static AuthUser? _account(User? user) =>
      user == null ? null : AuthUser(uid: user.uid);

  @override
  AuthUser? get currentUser => _account(_firebase()?.currentUser);

  @override
  Stream<AuthUser?> get userChanges =>
      _firebase()?.authStateChanges().map(_account) ?? const Stream.empty();

  @override
  Future<PhoneVerification> startPhoneSignIn(String phoneNumber) async {
    final auth = _started();
    // Settled with null on failure, never with an error: Firebase may call
    // back before anything listens.
    final sent = Completer<PhoneVerification?>();
    AuthFailure? failure;
    void settle(PhoneVerification? verification) {
      if (!sent.isCompleted) sent.complete(verification);
    }

    try {
      await auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        codeSent: (verificationId, _) =>
            settle(PhoneVerification(verificationId: verificationId)),
        // Android read the SMS itself, or checked the number with no SMS at
        // all: sign in with it now. userChanges then reports the account and
        // the sign-in screen moves on.
        verificationCompleted: (credential) async {
          settle(
            PhoneVerification(verificationId: credential.verificationId ?? ''),
          );
          try {
            await auth.signInWithCredential(credential);
          } catch (_) {
            // The patient can still type the code, or ask for a new one.
          }
        },
        verificationFailed: (error) {
          failure ??= failureOf(error);
          settle(null);
        },
        codeAutoRetrievalTimeout: (_) {},
      );
    } on FirebaseAuthException catch (error) {
      throw AuthException(failureOf(error));
    }
    final verification = await sent.future.timeout(
      codeTimeout,
      onTimeout: () => null,
    );
    return verification ??
        (throw AuthException(failure ?? AuthFailure.unavailable));
  }

  @override
  Future<AuthUser> confirmPhoneCode(
    PhoneVerification verification,
    String code,
  ) => _signIn(
    PhoneAuthProvider.credential(
      verificationId: verification.verificationId,
      smsCode: code,
    ),
  );

  @override
  Future<AuthUser> signInWithGoogle() async {
    _started();
    final GoogleSignInAccount account;
    try {
      account = await _google();
    } on GoogleSignInException catch (error) {
      throw AuthException(
        error.code == GoogleSignInExceptionCode.canceled
            ? AuthFailure.cancelled
            : AuthFailure.unavailable,
      );
    } catch (_) {
      throw const AuthException(AuthFailure.unavailable);
    }
    // The ID token alone: never the account's email, name or photo (A2).
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthException(AuthFailure.unavailable);
    return _signIn(GoogleAuthProvider.credential(idToken: idToken));
  }

  /// Signs out of Firebase and, with the Google switch on, of Google Sign-In
  /// too, so its remembered account does not outlive the app's sign-out.
  /// Before Firebase starts nobody can be signed in by either, so neither is
  /// touched. Google's sign-out runs even if Firebase's fails, whose error
  /// still reaches the caller. Google's own failure is swallowed: the app's
  /// account is Firebase's, so only the account picker's memory is left.
  @override
  Future<void> signOut() async {
    final auth = _firebase();
    if (auth == null) return;
    try {
      await auth.signOut();
    } finally {
      if (_googleEnabled) {
        try {
          await _googleSignOut();
        } catch (_) {
          // Not the patient's problem: see above.
        }
      }
    }
  }

  Future<AuthUser> _signIn(AuthCredential credential) async {
    final auth = _started();
    final User? user;
    try {
      user = (await auth.signInWithCredential(credential)).user;
    } on FirebaseAuthException catch (error) {
      throw AuthException(failureOf(error));
    }
    if (user == null) throw const AuthException(AuthFailure.unavailable);
    return AuthUser(uid: user.uid);
  }
}

/// The [AuthFailure] for a Firebase Auth error code.
@visibleForTesting
AuthFailure failureOf(FirebaseAuthException error) => switch (error.code) {
  'invalid-phone-number' || 'missing-phone-number' => AuthFailure.invalidNumber,
  'invalid-verification-code' ||
  'missing-verification-code' => AuthFailure.wrongCode,
  'session-expired' ||
  'code-expired' ||
  'invalid-verification-id' => AuthFailure.codeExpired,
  'too-many-requests' || 'quota-exceeded' => AuthFailure.tooManyAttempts,
  'network-request-failed' => AuthFailure.network,
  _ => AuthFailure.unavailable,
};

/// Set once Google sign-in is initialised; the plugin wants that only once.
Future<void>? _googleReady;

/// Google Sign-In, initialised once before its first use.
Future<GoogleSignIn> _googleSignIn() async {
  final google = GoogleSignIn.instance;
  try {
    await (_googleReady ??= google.initialize());
  } catch (_) {
    _googleReady = null;
    rethrow;
  }
  return google;
}

Future<GoogleSignInAccount> _googleAccount() async =>
    (await _googleSignIn()).authenticate();

Future<void> _googleAccountSignOut() async => (await _googleSignIn()).signOut();
