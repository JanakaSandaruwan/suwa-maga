import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suwa_maga/gemini/header_filter.dart';

void main() {
  test('passes on only the allowed headers, whatever their case', () async {
    final sent = <http.Request>[];
    final client = GeminiHeaderFilter(
      MockClient((request) async {
        sent.add(request);
        return http.Response('{}', 200);
      }),
    );

    await client.post(
      Uri.parse('https://firebasevertexai.googleapis.com/v1beta/x'),
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': 'key',
        'x-goog-api-client': 'gl-dart/5.2.0 fire/5.2.0',
        'X-Firebase-AppCheck': 'app-check',
        'X-Firebase-AppId': '1:123:android:abc',
        'X-Android-Package': 'lk.suwamaga.app',
        'X-Android-Cert': 'AB:CD',
        'x-ios-bundle-identifier': 'lk.suwamaga.app',
        // Identifiers: the ID token, and headers a later SDK could add.
        'Authorization': 'Firebase eyJ.id-token.sig',
        'X-Firebase-Installation-Id': 'fid-123',
        'x-goog-user-project': 'someone',
        'Cookie': 'session=abc',
      },
      body: '{}',
    );

    expect(sent.single.headers.keys.map((k) => k.toLowerCase()).toSet(), {
      'content-type',
      'x-goog-api-key',
      'x-goog-api-client',
      'x-firebase-appcheck',
      'x-firebase-appid',
      'x-android-package',
      'x-android-cert',
      'x-ios-bundle-identifier',
    });
  });

  test('the allowlist holds no header that carries a person', () {
    for (final name in allowedGeminiHeaders) {
      expect(name, isNot(contains('auth')));
      expect(name, isNot(contains('installation')));
      expect(name, isNot(contains('cookie')));
      expect(name, isNot(contains('user')));
    }
  });
}
