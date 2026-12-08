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

/// The bundled font whose digits, punctuation and space stand in for the
/// phone's own font in a test: see [loadBundledFonts].
const phoneFontStandIn = 'NotoSansTamil';

/// Loads the bundled Sinhala and Tamil fonts into the test's text engine, so
/// a test file that calls this draws and measures text with the glyphs a
/// phone draws. Without it a test draws every character, of any script, as a
/// square one em wide (Flutter's test font). The fonts stay loaded for the
/// rest of the test file.
///
/// The app asks for the phone's own font first and falls back to the bundled
/// ones for Sinhala and Tamil (`scriptFonts` in the theme). On Android that
/// first font is Roboto, which a test does not have, so digits, punctuation
/// and spaces would stay one-em squares, and a label with two spaces in it
/// would measure about 20dp wider than a phone draws it. So the files of
/// [phoneFontStandIn] are loaded again under the first font's name.
///
/// What then draws the characters that are not Sinhala or Tamil:
///
/// - Digits, punctuation and the space come from the Noto Sans Tamil files.
///   Their space is 0.26em, close to Roboto's.
/// - Latin letters come from Noto Sans Sinhala. The Tamil files have none (A
///   to Z and a to z are missing from all three), so a letter falls through
///   to the theme's first fallback, which has them. Noto Sans Sinhala is not
///   the stand-in itself because its space is 0.39em, half as wide again.
///
/// Measured widths are therefore the phone's Sinhala and Tamil glyphs
/// exactly, and a close upper bound on the rest: on the app's titles and
/// button labels, 0 to 5dp wider than with the Flutter SDK's own Roboto and
/// never narrower (compared by hand for #130, and again in the review of
/// #149; neither comparison is a test).
Future<void> loadBundledFonts() async {
  for (final family in scriptFonts) {
    await _load(family, bundledFiles(family));
  }
  await _load(
    buildTheme().textTheme.bodyMedium!.fontFamily!,
    bundledFiles(phoneFontStandIn),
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
