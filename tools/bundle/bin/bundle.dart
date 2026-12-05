import 'dart:io';

import 'package:suwa_maga_bundle/bundle.dart';

/// `dart run bin/bundle.dart` from `tools/bundle`, after `flutter pub get`.
void main(List<String> args) {
  exitCode = runBundle(args, out: stdout);
}
