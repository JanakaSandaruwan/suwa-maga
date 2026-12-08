import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:suwa_maga/auth/auth.dart' show GoogleAuthenticate;

/// Every read of a personal field on a fake Firebase user or Google account,
/// as `Type.field`. A2 and X1 say the app reads none of them.
final personalReads = <String>[];

/// A Firebase user. Reading anything but [uid] is recorded in
/// [personalReads].
class FakeUser implements User {
  /// Callers pass the email as `email:` (a private named parameter).
  FakeUser(this.uid, {this._email = 'patient.a2@example.com'});

  @override
  final String uid;

  final String _email;

  @override
  String? get email => _read('email', _email);

  @override
  String? get phoneNumber => _read('phoneNumber', '+94771234567');

  @override
  String? get displayName => _read('displayName', 'Kamala Wijesinghe');

  @override
  String? get photoURL => _read('photoURL', 'https://example.com/me.png');

  @override
  List<UserInfo> get providerData => _read('providerData', const []);

  T _read<T>(String field, T value) {
    personalReads.add('User.$field');
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeUserCredential implements UserCredential {
  FakeUserCredential(this.user);

  @override
  final User? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Firebase Auth as far as the app uses it: phone verification, sign-in
/// with a credential, the signed-in user and sign-out.
class FakeFirebaseAuth implements FirebaseAuth {
  FakeFirebaseAuth({this.signedIn, this.email = 'patient.a2@example.com'});

  /// The email every user this signs in carries, never to be read (A2).
  final String email;

  /// The signed-in user, or null.
  User? signedIn;
  final _changes = StreamController<User?>.broadcast();

  /// What [verifyPhoneNumber] does once called; sends a code by default.
  void Function(
    String phoneNumber,
    PhoneVerificationCompleted completed,
    PhoneVerificationFailed failed,
    PhoneCodeSent codeSent,
  )?
  onVerify;

  /// Thrown by [signInWithCredential] instead of signing in, if set.
  FirebaseAuthException? signInError;

  /// Thrown by [signOut], after counting it, if set.
  FirebaseAuthException? signOutError;

  final verifiedNumbers = <String>[];
  final credentials = <AuthCredential>[];
  int signOuts = 0;

  @override
  User? get currentUser => signedIn;

  @override
  Stream<User?> authStateChanges() => _changes.stream;

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    PhoneMultiFactorInfo? multiFactorInfo,
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) async {
    verifiedNumbers.add(phoneNumber!);
    final verify = onVerify;
    if (verify == null) {
      codeSent('verification-1', null);
    } else {
      verify(phoneNumber, verificationCompleted, verificationFailed, codeSent);
    }
  }

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    credentials.add(credential);
    if (signInError case final error?) throw error;
    final user = FakeUser('uid-${credentials.length}', email: email);
    signedIn = user;
    _changes.add(user);
    return FakeUserCredential(user);
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    if (signOutError case final error?) throw error;
    signedIn = null;
    _changes.add(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A Google account. Reading anything but its ID token is recorded in
/// [personalReads].
class FakeGoogleAccount implements GoogleSignInAccount {
  /// Callers pass the email as `email:` (a private named parameter).
  FakeGoogleAccount({
    this.idToken = 'google-id-token',
    this._email = 'patient.a2@example.com',
  });

  final String? idToken;
  final String _email;

  @override
  GoogleSignInAuthentication get authentication =>
      GoogleSignInAuthentication(idToken: idToken);

  @override
  String get email => _read('email', _email);

  @override
  String? get displayName => _read('displayName', 'Kamala Wijesinghe');

  @override
  String get id => _read('id', '1234567890');

  @override
  String? get photoUrl => _read('photoUrl', 'https://example.com/me.png');

  T _read<T>(String field, T value) {
    personalReads.add('GoogleSignInAccount.$field');
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The Google Sign-In plugin where the app must not call it: the test that
/// asks for this, from inside its body, fails if it is called (#142).
///
/// The failure comes when the test ends, not from the call. The service
/// turns whatever its Google call throws into `AuthFailure.unavailable`, so
/// a call that threw would look exactly like the refusal being tested. Called,
/// this hands back an account instead, as a working plugin would.
GoogleAuthenticate googleThatMustNotBeCalled() {
  var calls = 0;
  addTearDown(
    () => expect(calls, 0, reason: 'the Google Sign-In plugin was called'),
  );
  return () async {
    calls++;
    return FakeGoogleAccount();
  };
}

/// The native side of firebase_core in a build that was given its config
/// file, so the default app is already there when Dart asks. [iosClientId] is
/// that file's `CLIENT_ID` on an iPhone: null when the file has none, as on a
/// machine whose copy was made before Google sign-in was turned on (#142).
class FakeNativeFirebase implements TestFirebaseCoreHostApi {
  FakeNativeFirebase({this.iosClientId});

  final String? iosClientId;

  CoreInitializeResponse _app(String name) => CoreInitializeResponse(
    name: name,
    options: CoreFirebaseOptions(
      apiKey: 'test-api-key',
      appId: 'test-app-id',
      messagingSenderId: 'test-sender',
      projectId: 'test-project',
      iosClientId: iosClientId,
    ),
    pluginConstants: {},
  );

  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [
    _app(defaultFirebaseAppName),
  ];

  @override
  Future<CoreFirebaseOptions> optionsFromResource() async =>
      _app(defaultFirebaseAppName).options;

  @override
  Future<CoreInitializeResponse> initializeApp(
    String appName,
    CoreFirebaseOptions initializeAppRequest,
  ) async => _app(appName);
}
