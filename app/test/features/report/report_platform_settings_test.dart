import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The iOS and Android settings the report photo relies on (T75, #165).
// Nothing in Dart reads these files, so an edit to a platform project could
// drop one unseen: iOS ends an app that opens the camera without its usage
// description. test/platform/platform_settings_test.dart does the same for
// the microphone, and checks that Xcode copies the three InfoPlist.strings
// files into the app.
//
// The check returns what is wrong, as a list, so the last group can take one
// setting out of the real file and show that the check catches it.

const _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const _infoPlistPath = 'ios/Runner/Info.plist';
const _cameraKey = 'NSCameraUsageDescription';
const _languages = ['en', 'si', 'ta'];

String _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : '';
}

Map<String, String> _allStrings() => {
  for (final language in _languages)
    language: _read('ios/Runner/$language.lproj/InfoPlist.strings'),
};

/// [xml] without its comments, so a setting inside a comment doesn't count.
String _withoutComments(String xml) =>
    xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

/// The string [plist], an XML property list, gives for [key].
String? _plistString(String plist, String key) =>
    RegExp('<key>${RegExp.escape(key)}</key>\\s*<string>([^<]*)</string>')
        .firstMatch(_withoutComments(plist))?[1]
        ?.trim();

/// The value [strings], a `.strings` file, gives for [key].
String? _stringsValue(String strings, String key) => RegExp(
  '^\\s*"${RegExp.escape(key)}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)"\\s*;',
  multiLine: true,
).firstMatch(strings.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), ''))?[1];

final _sinhala = RegExp('[඀-෿]');
final _tamil = RegExp('[஀-௿]');

/// What is wrong with the sentence iOS shows when the app asks for the
/// camera: missing from `Info.plist`, not there in English, Sinhala and
/// Tamil (L1), or silent about where the framed part goes. [strings] is each
/// language's `InfoPlist.strings`.
List<String> cameraTextProblems({
  required String infoPlist,
  required Map<String, String> strings,
}) {
  final fallback = _plistString(infoPlist, _cameraKey) ?? '';
  String text(String language) =>
      _stringsValue(strings[language] ?? '', _cameraKey) ?? '';
  final en = text('en'), si = text('si'), ta = text('ta');
  return [
    if (fallback.isEmpty) 'Info.plist has no $_cameraKey',
    if (en.isEmpty || en != fallback)
      'en.lproj: missing, or not the sentence in Info.plist',
    if (!_sinhala.hasMatch(si) || _tamil.hasMatch(si))
      'si.lproj: missing, or not in Sinhala',
    if (!_tamil.hasMatch(ta) || _sinhala.hasMatch(ta))
      'ta.lproj: missing, or not in Tamil',
    for (final (language, sentence) in [('en', en), ('si', si), ('ta', ta)])
      if (sentence.isNotEmpty && !sentence.contains('Gemini'))
        '$language.lproj: does not say the framed part goes to Gemini',
  ];
}

/// Whether [manifest] asks for Android's camera permission.
///
/// It must not. The plugin opens the phone's own camera app, which needs no
/// permission in this app. With the permission declared, the plugin asks the
/// patient for it first, and Android refuses to open the camera app for an
/// app that declares it and has not been given it.
bool declaresCameraPermission(String manifest) =>
    RegExp('<uses-permission[^>]*android\\.permission\\.CAMERA["\']')
        .hasMatch(_withoutComments(manifest));

void main() {
  test('iOS: the camera sentence is there in English, Sinhala and Tamil', () {
    expect(
      cameraTextProblems(
        infoPlist: _read(_infoPlistPath),
        strings: _allStrings(),
      ),
      isEmpty,
    );
  });

  test('Android: the manifest asks for no camera permission', () {
    final manifest = _read(_manifestPath);
    expect(manifest, isNotEmpty);
    expect(declaresCameraPermission(manifest), isFalse);
  });

  // Each test takes one setting out of the real file, or puts one in, and
  // expects the check to name it.
  group('a setting taken out is caught:', () {
    test('Info.plist, no camera sentence', () {
      final real = _read(_infoPlistPath);
      final infoPlist = real.replaceFirst(
        RegExp('<key>$_cameraKey</key>\\s*<string>[^<]*</string>'),
        '',
      );
      expect(infoPlist, isNot(real));
      expect(
        cameraTextProblems(infoPlist: infoPlist, strings: _allStrings()),
        contains('Info.plist has no $_cameraKey'),
      );
    });

    test('Info.plist, a camera sentence that is only in a comment', () {
      final infoPlist = _read(_infoPlistPath).replaceFirstMapped(
        RegExp('<key>$_cameraKey</key>\\s*<string>[^<]*</string>'),
        (setting) => '<!-- ${setting[0]} -->',
      );
      expect(
        cameraTextProblems(infoPlist: infoPlist, strings: _allStrings()),
        contains('Info.plist has no $_cameraKey'),
      );
    });

    for (final language in _languages) {
      test('$language.lproj, no camera sentence', () {
        final strings = _allStrings();
        final without = strings[language]!.replaceFirst(
          RegExp('^"$_cameraKey".*\$', multiLine: true),
          '',
        );
        expect(without, isNot(strings[language]));
        expect(
          cameraTextProblems(
            infoPlist: _read(_infoPlistPath),
            strings: {...strings, language: without},
          ),
          contains(startsWith('$language.lproj: missing')),
        );
      });
    }

    test('si.lproj and ta.lproj, an English copy', () {
      final strings = _allStrings();
      expect(
        cameraTextProblems(
          infoPlist: _read(_infoPlistPath),
          strings: {...strings, 'si': strings['en']!, 'ta': strings['en']!},
        ),
        containsAll([
          startsWith('si.lproj: missing'),
          startsWith('ta.lproj: missing'),
        ]),
      );
    });

    test('en.lproj, a sentence that differs from Info.plist', () {
      final strings = _allStrings();
      expect(
        cameraTextProblems(
          infoPlist: _read(_infoPlistPath),
          strings: {
            ...strings,
            'en': strings['en']!.replaceFirstMapped(
              RegExp('^"$_cameraKey".*\$', multiLine: true),
              (line) => line[0]!.replaceAll('test report', 'report'),
            ),
          },
        ),
        contains(startsWith('en.lproj: missing')),
      );
    });

    test('a sentence that does not say where the framed part goes', () {
      final strings = _allStrings();
      expect(
        cameraTextProblems(
          infoPlist: _read(_infoPlistPath),
          strings: {
            ...strings,
            // Only the camera's line: the microphone's names Gemini too.
            'ta': strings['ta']!.replaceFirstMapped(
              RegExp('^"$_cameraKey".*\$', multiLine: true),
              (line) => line[0]!.replaceAll('Gemini', ''),
            ),
          },
        ),
        contains(startsWith('ta.lproj: does not say')),
      );
    });

    test('AndroidManifest.xml, a camera permission put in', () {
      final manifest = _read(_manifestPath).replaceFirst(
        '<application',
        '<uses-permission android:name="android.permission.CAMERA"/>\n'
            '    <application',
      );
      expect(declaresCameraPermission(manifest), isTrue);
    });

    test('AndroidManifest.xml, a camera permission that is only in a '
        'comment', () {
      final manifest = _read(_manifestPath).replaceFirst(
        '<application',
        '<!-- <uses-permission android:name="android.permission.CAMERA"/> '
            '-->\n    <application',
      );
      expect(declaresCameraPermission(manifest), isFalse);
    });
  });
}
