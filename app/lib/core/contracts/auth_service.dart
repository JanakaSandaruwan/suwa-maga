/// Sign-in (A1). Firebase Auth in M1; swappable for SLUDI in M2 (A7).
abstract interface class AuthService {
  AuthUser? get currentUser;

  /// Emits the signed-in user, or null after sign-out.
  Stream<AuthUser?> get userChanges;

  /// Sends a one-time code to [phoneNumber] (E.164, e.g. `+94771234567`).
  Future<PhoneVerification> startPhoneSignIn(String phoneNumber);

  Future<AuthUser> confirmPhoneCode(
    PhoneVerification verification,
    String code,
  );

  /// Signs in with a Google account (A1). The app never reads, stores, shows
  /// or sends the account's email (A2).
  Future<AuthUser> signInWithGoogle();

  Future<void> signOut();
}

/// The signed-in account. [uid] never reaches the model (X1).
class AuthUser {
  const AuthUser({required this.uid});

  final String uid;
}

class PhoneVerification {
  const PhoneVerification({required this.verificationId});

  final String verificationId;
}
