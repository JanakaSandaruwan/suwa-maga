// The acceptance tests on a phone or emulator (T18; T19 runs them):
//
//   cd tools/bundle && dart run bin/bundle.dart     # the real content, once complete
//   cd app && flutter test integration_test/app_test.dart -d <device>
//
// Without app/assets/content.json in the build they run on the fixture
// bundle; --dart-define=ACCEPTANCE_CONTENT=fixture forces it. The tests are
// in acceptance.dart; test/scenarios/acceptance_widget_test.dart runs the
// same ones on the host with `flutter test`.
import 'package:integration_test/integration_test.dart';

import 'acceptance.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  acceptanceTests(content: appContentOrFixture);
}
