import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/auth/firebase_auth_service.dart' show failureOf;
import 'package:suwa_maga/core/contracts/contracts.dart';

import 'firebase_fakes.dart';

Matcher failsWith(AuthFailure failure) =>
    throwsA(isA<AuthException>().having((e) => e.failure, 'failure', failure));

void main() {
  setUp(personalReads.clear);
  // A1/A2, X1: nothing but the uid is read from a Firebase user or a Google
  // account, whichever way the patient signs in.
  tearDown(() => expect(personalReads, isEmpty));

  group('before T03 starts Firebase', () {
    Future<void> expectSignedOutAndUnavailable(AuthService auth) async {
      expect(auth.currentUser, isNull);
      expect(await auth.userChanges.isEmpty, isTrue);
      await expectLater(
        auth.startPhoneSignIn('+94771234567'),
        failsWith(AuthFailure.unavailable),
      );
      await expectLater(
        auth.confirmPhoneCode(
          const PhoneVerification(verificationId: 'v'),
          '123456',
        ),
        failsWith(AuthFailure.unavailable),
      );
      await expectLater(
        auth.signInWithGoogle(),
        failsWith(AuthFailure.unavailable),
      );
      await auth.signOut();
    }

    test('the app\'s own service: nobody is signed in, and every sign-in '
        'fails gracefully', () async {
      expect(firebaseStarted(), isFalse);
      expect(createAuthService(), isA<FirebaseAuthService>());

      await expectSignedOutAndUnavailable(createAuthService());
    });

    test('no account picker opens without Firebase, and sign-out touches '
        'neither Firebase nor Google', () async {
      var pickerShown = false;
      var googleSignOuts = 0;
      final auth = FirebaseAuthService(
        firebase: () => null,
        google: () async {
          pickerShown = true;
          return FakeGoogleAccount();
        },
        googleSignOut: () async => googleSignOuts++,
      );

      await expectSignedOutAndUnavailable(auth);
      expect(pickerShown, isFalse);
      expect(googleSignOuts, 0);
    });
  });

  group('by mobile number (A1)', () {
    late FakeFirebaseAuth firebase;
    late FirebaseAuthService auth;

    setUp(() {
      firebase = FakeFirebaseAuth();
      auth = FirebaseAuthService(firebase: () => firebase);
    });

    test('sends the code to the number, then signs in with the code', () async {
      final verification = await auth.startPhoneSignIn('+94771234567');

      expect(firebase.verifiedNumbers, ['+94771234567']);
      expect(verification.verificationId, 'verification-1');

      final user = await auth.confirmPhoneCode(verification, '123456');

      final credential = firebase.credentials.single as PhoneAuthCredential;
      expect(credential.verificationId, 'verification-1');
      expect(credential.smsCode, '123456');
      expect(user.uid, 'uid-1');
      expect(auth.currentUser?.uid, 'uid-1');
    });

    test('a number Firebase refuses fails as invalidNumber', () async {
      firebase.onVerify = (_, _, failed, _) =>
          failed(FirebaseAuthException(code: 'invalid-phone-number'));

      await expectLater(
        auth.startPhoneSignIn('+94771234567'),
        failsWith(AuthFailure.invalidNumber),
      );
    });

    test('a wrong code fails as wrongCode, and nobody is signed in', () async {
      final verification = await auth.startPhoneSignIn('+94771234567');
      firebase.signInError = FirebaseAuthException(
        code: 'invalid-verification-code',
      );

      await expectLater(
        auth.confirmPhoneCode(verification, '000000'),
        failsWith(AuthFailure.wrongCode),
      );
      expect(auth.currentUser, isNull);
    });

    test('when Android verifies the number itself, it signs in at once and '
        'reports the account', () async {
      firebase.onVerify = (_, completed, _, _) => completed(
        PhoneAuthProvider.credential(
          verificationId: 'auto-1',
          smsCode: '654321',
        ),
      );
      final reported = <AuthUser?>[];
      final listening = auth.userChanges.listen(reported.add);

      final verification = await auth.startPhoneSignIn('+94771234567');
      await pumpEventQueue();

      expect(verification.verificationId, 'auto-1');
      expect(firebase.credentials, hasLength(1));
      expect(reported.single?.uid, 'uid-1');
      await listening.cancel();
    });

    testWidgets('a code that never comes fails after a while, not never', (
      tester,
    ) async {
      firebase.onVerify = (_, _, _, _) {};
      Object? error;
      unawaited(
        auth
            .startPhoneSignIn('+94771234567')
            .then<void>((_) {}, onError: (Object e) => error = e),
      );

      await tester.pump(
        FirebaseAuthService.codeTimeout - const Duration(seconds: 1),
      );
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(
        error,
        isA<AuthException>().having(
          (e) => e.failure,
          'failure',
          AuthFailure.unavailable,
        ),
      );
    });
  });

  group('by Google account (A1/A2 decided 5 Dec 2026: phone and Google)', () {
    late FakeFirebaseAuth firebase;

    setUp(() => firebase = FakeFirebaseAuth());

    test('hands the ID token alone to Firebase and returns the uid', () async {
      final auth = FirebaseAuthService(
        firebase: () => firebase,
        google: () async => FakeGoogleAccount(idToken: 'id-token-7'),
      );

      final user = await auth.signInWithGoogle();

      final credential = firebase.credentials.single as OAuthCredential;
      expect(credential.providerId, 'google.com');
      expect(credential.idToken, 'id-token-7');
      expect(credential.accessToken, isNull);
      expect(user.uid, 'uid-1');
      // personalReads is checked in tearDown: the account's email, name,
      // photo and id were never read (A2).
    });

    test('closing the account picker fails as cancelled', () async {
      final auth = FirebaseAuthService(
        firebase: () => firebase,
        google: () async => throw const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        ),
      );

      await expectLater(
        auth.signInWithGoogle(),
        failsWith(AuthFailure.cancelled),
      );
      expect(firebase.credentials, isEmpty);
    });

    for (final (name, google) in <(String, GoogleAuthenticate)>[
      (
        'a Google error',
        () async => throw const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError,
        ),
      ),
      ('any other error', () async => throw StateError('no plugin')),
      (
        'an account with no ID token',
        () async => FakeGoogleAccount(idToken: null),
      ),
    ]) {
      test('$name fails as unavailable', () async {
        final auth = FirebaseAuthService(
          firebase: () => firebase,
          google: google,
        );

        await expectLater(
          auth.signInWithGoogle(),
          failsWith(AuthFailure.unavailable),
        );
        expect(firebase.credentials, isEmpty);
      });
    }
  });

  test('the account is the uid alone, now and as it changes', () async {
    final firebase = FakeFirebaseAuth(signedIn: FakeUser('uid-9'));
    final auth = FirebaseAuthService(
      firebase: () => firebase,
      googleSignOut: () async {},
    );
    final reported = <AuthUser?>[];
    final listening = auth.userChanges.listen(reported.add);

    expect(auth.currentUser?.uid, 'uid-9');
    await auth.signOut();
    await pumpEventQueue();

    expect(firebase.signOuts, 1);
    expect(auth.currentUser, isNull);
    expect(reported, [null]);
    await listening.cancel();
  });

  group('signing out', () {
    late FakeFirebaseAuth firebase;
    late List<String> signedOutOf;

    setUp(() {
      firebase = FakeFirebaseAuth(signedIn: FakeUser('uid-9'));
      signedOutOf = [];
    });

    FirebaseAuthService service({
      bool googleEnabled = true,
      Object? googleError,
    }) => FirebaseAuthService(
      firebase: () => firebase,
      google: () async => FakeGoogleAccount(),
      googleSignOut: () async {
        signedOutOf.add('google');
        if (googleError != null) throw googleError;
      },
      googleEnabled: googleEnabled,
    );

    test('leaves both Firebase and Google Sign-In, so the account Google '
        'remembers (on an iPhone, in the keychain) goes too', () async {
      await service().signOut();

      expect(firebase.signOuts, 1);
      expect(firebase.signedIn, isNull);
      expect(signedOutOf, ['google']);
    });

    test(
      'with the Google switch off, Google Sign-In is never touched',
      () async {
        await service(googleEnabled: false).signOut();

        expect(firebase.signOuts, 1);
        expect(signedOutOf, isEmpty);
      },
    );

    test('a Google sign-out that fails does not fail the sign-out', () async {
      await service(
        googleError: GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      ).signOut();
      await service(googleError: StateError('plugin missing')).signOut();

      expect(firebase.signOuts, 2);
      expect(firebase.signedIn, isNull);
      expect(signedOutOf, ['google', 'google']);
    });

    test('Google still signs out when Firebase\'s sign-out fails, and the '
        'failure reaches the caller', () async {
      firebase.signOutError = FirebaseAuthException(
        code: 'network-request-failed',
      );

      await expectLater(
        service().signOut(),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(signedOutOf, ['google']);
    });
  });

  test('Firebase error codes map to what the screen can say', () {
    const expected = {
      'invalid-phone-number': AuthFailure.invalidNumber,
      'missing-phone-number': AuthFailure.invalidNumber,
      'invalid-verification-code': AuthFailure.wrongCode,
      'missing-verification-code': AuthFailure.wrongCode,
      'session-expired': AuthFailure.codeExpired,
      'code-expired': AuthFailure.codeExpired,
      'invalid-verification-id': AuthFailure.codeExpired,
      'too-many-requests': AuthFailure.tooManyAttempts,
      'quota-exceeded': AuthFailure.tooManyAttempts,
      'network-request-failed': AuthFailure.network,
      'operation-not-allowed': AuthFailure.unavailable,
      'something-new': AuthFailure.unavailable,
    };
    for (final MapEntry(key: code, value: failure) in expected.entries) {
      expect(
        failureOf(FirebaseAuthException(code: code)),
        failure,
        reason: code,
      );
    }
  });

  test('the exception names the reason only', () {
    expect(
      const AuthException(AuthFailure.wrongCode).toString(),
      'AuthException(wrongCode)',
    );
  });
}
