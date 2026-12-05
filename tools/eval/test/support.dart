import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga_eval/content.dart';

/// The app's sample bundle with the repo's real prompt and schema. Paths are
/// relative to tools/eval/, where `flutter test` runs.
ContentBundle sampleContent() => loadContent(
  bundle: File('../../app/test/fixtures/content_sample.json'),
  modelSpec: File('../../content/model/model.yaml'),
);

final sampleScenarios = Directory('test/fixtures/scenarios');
