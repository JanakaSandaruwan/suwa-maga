// The acceptance tests from integration_test/acceptance.dart, run on the
// host by `flutter test` over the fixture bundle, on two phone screens: a
// common 6-inch one, and a 5-inch one (Q5).
// integration_test/app_test.dart runs the same tests on a device.
//
// The test font draws every letter as a square, wider than the app's fonts,
// so text wraps sooner here than on a phone. That is how the 5-inch run found
// #59; on a phone it needs a hint that wraps (large text, or a long
// translation).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/content/content_loader.dart';

import '../../integration_test/acceptance.dart';

/// An app build with no `assets/content.json`, or one that doesn't read.
class _Assets extends CachingAssetBundle {
  _Assets([this.content]);

  final String? content;

  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('Unable to load asset: $key');

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      content ?? (throw FlutterError('Unable to load asset: $key'));
}

void main() {
  group('412x915', () {
    acceptanceTests(content: fixtureOnly, surface: const Size(412, 915));
  });

  group('360x640 (Q5)', () {
    acceptanceTests(
      content: fixtureOnly,
      surface: const Size(360, 640),
      knownBugs: {
        // The answer box is clipped once typed in when its hint wraps.
        typedAnswerOffline:
            'https://github.com/JanakaSandaruwan/suwa-maga/issues/59',
      },
    );
  });

  test('on a device, a build with no content bundle, or one that does not '
      'read, fails the run rather than passing on the fixture', () async {
    for (final assets in [_Assets(), _Assets('[]')]) {
      await expectLater(
        appContentOrFixture(loader: ContentLoader(assets: assets)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('tools/bundle'),
              contains('--dart-define=ACCEPTANCE_CONTENT=fixture'),
            ),
          ),
        ),
      );
    }
  });
}
