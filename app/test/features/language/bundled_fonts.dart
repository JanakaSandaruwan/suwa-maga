import 'dart:io';

import 'package:flutter/services.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:yaml/yaml.dart';

/// The font files `pubspec.yaml` bundles for [family].
List<String> bundledFiles(String family) {
  final pubspec = loadYaml(File('pubspec.yaml').readAsStringSync()) as Map;
  final fonts = (pubspec['flutter'] as Map)['fonts'] as List;
  final entry = fonts.cast<Map>().singleWhere((f) => f['family'] == family);
  return [
    for (final f in entry['fonts'] as List) (f as Map)['asset'] as String,
  ];
}

/// The bundled font whose Latin letters, digits and space stand in for the
/// phone's own font in a test: see [loadBundledFonts].
const latinStandIn = 'NotoSansTamil';

/// Loads the bundled Sinhala and Tamil fonts into the test's text engine, so
/// a test file that calls this draws and measures text with the glyphs a
/// phone draws. Without it a test draws every character, of any script, as a
/// square one em wide (Flutter's test font). The fonts stay loaded for the
/// rest of the test file.
///
/// The app asks for the phone's own font first and falls back to the bundled
/// ones for Sinhala and Tamil (`scriptFonts` in the theme). On Android that
/// first font is Roboto, which a test does not have, so Latin letters, digits
/// and spaces would stay one-em squares, and a label with two spaces in it
/// would measure about 20dp wider than a phone draws it. So the files of
/// [latinStandIn] are loaded again under the first font's name: Noto Sans
/// Tamil carries Noto Sans' Latin letters, digits and space, a little wider
/// than Roboto's. Measured widths are therefore the phone's Sinhala and Tamil
/// glyphs exactly, and a close upper bound on the rest.
Future<void> loadBundledFonts() async {
  for (final family in scriptFonts) {
    await _load(family, bundledFiles(family));
  }
  await _load(
    buildTheme().textTheme.bodyMedium!.fontFamily!,
    bundledFiles(latinStandIn),
  );
}

Future<void> _load(String family, List<String> files) {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
    );
  }
  return loader.load();
}
