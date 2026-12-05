import 'dart:convert';
import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';

/// Path of the sample bundle, relative to `app/` (where `flutter test` runs).
/// Sample text only, not clinical content.
const sampleContentPath = 'test/fixtures/content_sample.json';

String sampleContentJson() => File(sampleContentPath).readAsStringSync();

ContentBundle sampleContent() => ContentBundle.fromJson(
  jsonDecode(sampleContentJson()) as Map<String, Object?>,
);
