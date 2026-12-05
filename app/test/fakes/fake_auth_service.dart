import 'dart:async';

import 'package:suwa_maga/core/contracts/contracts.dart';

/// In-memory sign-in. Any number gets a code; only [validCode] confirms it.
class FakeAuthService implements AuthService {
  FakeAuthService({this.validCode = '123456', AuthUser? signedIn})
    : _user = signedIn;

  final String validCode;
  final _changes = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges => _changes.stream;

  @override
  Future<PhoneVerification> startPhoneSignIn(String phoneNumber) async =>
      PhoneVerification(verificationId: 'fake-$phoneNumber');

  @override
  Future<AuthUser> confirmPhoneCode(
    PhoneVerification verification,
    String code,
  ) async {
    if (code != validCode) throw StateError('Wrong code');
    return _signIn(AuthUser(uid: 'fake-uid-${verification.verificationId}'));
  }

  @override
  Future<AuthUser> signInWithGoogle() async =>
      _signIn(const AuthUser(uid: 'fake-uid-google'));

  @override
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }

  AuthUser _signIn(AuthUser user) {
    _user = user;
    _changes.add(user);
    return user;
  }

  Future<void> dispose() => _changes.close();
}
