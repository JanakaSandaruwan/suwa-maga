/// Why a sign-in did not succeed, so the sign-in screen can say what to do
/// next.
enum AuthFailure {
  /// Not a mobile number an SMS can reach.
  invalidNumber,

  /// The code does not match the one sent.
  wrongCode,

  /// The code has run out; a new one is needed.
  codeExpired,

  /// Too many tries from this phone or number for now.
  tooManyAttempts,

  /// No connection.
  network,

  /// The patient closed Google's account picker. Nothing to show.
  cancelled,

  /// Sign-in cannot work right now: Firebase is not started (before T03's
  /// `bootstrap.dart`), this iPhone build's Firebase config has no Google
  /// client id (#142), or the provider failed for another reason.
  unavailable,
}

/// What the app's `AuthService` throws. It carries the reason only, never
/// the number, code or account it was about.
class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException(${failure.name})';
}
