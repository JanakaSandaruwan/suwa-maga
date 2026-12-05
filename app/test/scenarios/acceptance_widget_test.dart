// The acceptance tests from integration_test/acceptance.dart, run on the
// host by `flutter test` over the fixture bundle, on two phone screens: a
// common 6-inch one, and a 5-inch one (Q5).
// integration_test/app_test.dart runs the same tests on a device.
//
// The test font draws every letter as a square, wider than the app's fonts,
// so text wraps sooner here than on a phone. That is how the 5-inch run found
// #59; on a phone it needs a hint that wraps (large text, or a long
// translation).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../integration_test/acceptance.dart';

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
}
