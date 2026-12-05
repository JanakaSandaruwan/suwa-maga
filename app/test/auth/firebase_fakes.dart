import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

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
