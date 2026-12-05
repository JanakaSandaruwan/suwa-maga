/// Sign-in (A1): the app's [AuthService] and the switch for Google.
library;

import '../core/contracts/auth_service.dart';
import 'firebase_auth_service.dart';

export 'auth_exception.dart';
export 'firebase_auth_service.dart'
    show
        FirebaseAuthService,
        GoogleAuthenticate,
        GoogleSignOut,
        firebaseStarted;
export 'phone_number.dart';

/// Whether the sign-in screen offers a Google account as well as a mobile
/// number. The one switch for it: A1/A2 decided 5 Dec 2026, phone and
/// Google, so it is on. Turned off, the screen shows the number alone.
const googleSignInEnabled = true;

/// The app's sign-in: Firebase Auth, once T03's `bootstrap.dart` has
/// started Firebase.
AuthService createAuthService() =>
    FirebaseAuthService(googleEnabled: googleSignInEnabled);
