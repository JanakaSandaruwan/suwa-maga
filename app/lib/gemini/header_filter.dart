import 'package:http/http.dart' as http;

/// Headers a Gemini call may carry (X1, X2). None names the patient, their
/// account or their phone: each is the same for every install of the app.
///
/// - `content-type`: the body is JSON.
/// - `x-goog-api-key`: the Firebase project's API key from the app config.
/// - `x-goog-api-client`: the SDK name and version.
/// - `x-firebase-appcheck`: the App Check token that keeps the route usable
///   only from the app (architecture: App Check). It attests the app, not
///   the user.
/// - `x-firebase-appid`: the Firebase app id from the app config, sent by the
///   SDK only when automatic data collection is on.
/// - `x-android-package`, `x-android-cert`, `x-ios-bundle-identifier`: the
///   app's package name, signing certificate fingerprint and bundle id, for
///   API key restrictions.
///
/// Everything else is dropped. Above all, firebase_ai adds
/// `Authorization: Firebase <ID token>` whenever a user is signed in, and that
/// token holds the uid and the phone number or email. Dropping by allowlist
/// also drops any identifying header a later SDK version adds.
const allowedGeminiHeaders = {
  'content-type',
  'x-goog-api-key',
  'x-goog-api-client',
  'x-firebase-appcheck',
  'x-firebase-appid',
  'x-android-package',
  'x-android-cert',
  'x-ios-bundle-identifier',
};

/// Passes each request on with only [allowedGeminiHeaders]. The HTTP layer
/// below still adds `host`, `content-length`, `accept-encoding` and
/// `user-agent` (the Dart version), none of which identifies anyone.
class GeminiHeaderFilter extends http.BaseClient {
  GeminiHeaderFilter(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.removeWhere(
      (name, _) => !allowedGeminiHeaders.contains(name.toLowerCase()),
    );
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
