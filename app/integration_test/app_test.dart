// The acceptance tests on a phone or emulator (T18; T19 runs them):
//
//   cd tools/bundle && dart run bin/bundle.dart     # the real content, once complete
//   cd app && flutter test integration_test/app_test.dart -d <device>
//
// A build without a readable app/assets/content.json fails the run. To run
// on the fixture bundle instead (before content/ is complete), add
// --dart-define=ACCEPTANCE_CONTENT=fixture:
//
//   cd app && flutter test integration_test/app_test.dart -d <device> \
//     --dart-define=ACCEPTANCE_CONTENT=fixture
//
// The tests are in acceptance.dart; test/scenarios/acceptance_widget_test.dart
// runs the same ones on the host with `flutter test`.
import 'package:integration_test/integration_test.dart';

import 'acceptance.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  acceptanceTests(content: appContentOrFixture);
}
