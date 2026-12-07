import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The Android and iOS settings the Dart code relies on (T52, #112). Nothing in
// Dart reads these files, so an edit to a platform project could drop one
// unseen: iOS ends an app that asks for the microphone without its usage
// description, and Android copies shared_prefs, where the profile is, to
// Google Drive unless backup is off (P4, X3).
//
// Each check returns what is wrong, as a list, so the last group can take one
// setting out of the real file and show that the check catches it.

const _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const _extractionRules = 'data_extraction_rules';
const _extractionRulesPath =
    'android/app/src/main/res/xml/$_extractionRules.xml';
const _infoPlistPath = 'ios/Runner/Info.plist';
const _projectPath = 'ios/Runner.xcodeproj/project.pbxproj';
const _microphoneKey = 'NSMicrophoneUsageDescription';
const _languages = ['en', 'si', 'ta'];

String _stringsPath(String language) =>
    'ios/Runner/$language.lproj/InfoPlist.strings';

/// The file's text, or nothing if it is gone: then every setting in it is
/// missing, and the checks say so.
String _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : '';
}

Map<String, String> _allStrings() => {
  for (final language in _languages) language: _read(_stringsPath(language)),
};

/// [xml] without its comments, so a setting inside a comment doesn't count.
String _withoutComments(String xml) =>
    xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

/// The attributes of each `<tag ...>` in [xml].
List<Map<String, String>> _tags(String xml, String tag) => [
  for (final element in RegExp('<$tag(?=[\\s/>])([^>]*)>').allMatches(xml))
    {
      for (final attribute in RegExp(
        r'''([\w:.-]+)\s*=\s*["']([^"']*)["']''',
      ).allMatches(element[1]!))
        attribute[1]!: attribute[2]!,
    },
];

/// What is between each `<tag ...>` and its `</tag>` in [xml].
List<String> _inside(String xml, String tag) => [
  for (final element in RegExp(
    '<$tag(?=[\\s>])[^>]*>(.*?)</$tag>',
    dotAll: true,
  ).allMatches(xml))
    element[1]!,
];

/// What `AndroidManifest.xml` lacks: the microphone permission, the query
/// that lets the app see the dialler for `tel:1990` (E1), or backup off.
List<String> manifestProblems(String manifest) {
  final xml = _withoutComments(manifest);
  final application = _tags(xml, 'application').firstOrNull ?? const {};
  // url_launcher sends a tel: URL as a VIEW intent, so that is the intent
  // the query has to name.
  final seesDialler = _inside(xml, 'queries')
      .expand((queries) => _inside(queries, 'intent'))
      .any(
        (intent) =>
            _tags(intent, 'action').any(
              (action) =>
                  action['android:name'] == 'android.intent.action.VIEW',
            ) &&
            _tags(intent, 'data').any((d) => d['android:scheme'] == 'tel'),
      );
  return [
    if (!_tags(
      xml,
      'uses-permission',
    ).any((p) => p['android:name'] == 'android.permission.RECORD_AUDIO'))
      'no RECORD_AUDIO permission',
    if (!seesDialler) 'no <queries> intent for VIEW with the tel scheme',
    if (application['android:allowBackup'] != 'false')
      'allowBackup is not false',
    if (application['android:fullBackupContent'] != 'false')
      'fullBackupContent is not false',
    if (application['android:dataExtractionRules'] != '@xml/$_extractionRules')
      'dataExtractionRules is not @xml/$_extractionRules',
  ];
}

/// Every storage area Android backs up or copies to a new phone.
const _backupDomains = [
  'root',
  'file',
  'database',
  'sharedpref',
  'external',
  'device_root',
  'device_file',
  'device_database',
  'device_sharedpref',
];

/// What the data extraction rules still let out of the phone. With no rule
/// Android takes everything, so both the cloud backup and the transfer to a
/// new phone must exclude every area and include nothing.
List<String> extractionRulesProblems(String rules) {
  final xml = _withoutComments(rules);
  return [
    for (final section in ['cloud-backup', 'device-transfer'])
      ...switch (_inside(xml, section)) {
        [final body] => [
          if (_tags(body, 'include').isNotEmpty) '<$section> has an <include>',
          for (final domain in _backupDomains)
            if (!_tags(
              body,
              'exclude',
            ).any((e) => e['domain'] == domain && e['path'] == '.'))
              '<$section> does not exclude $domain',
        ],
        final found => ['${found.length} <$section> sections, not one'],
      },
  ];
}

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

final _sinhala = RegExp('[\u0D80-\u0DFF]');
final _tamil = RegExp('[\u0B80-\u0BFF]');

/// What is wrong with the sentence iOS shows when the app asks for the
/// microphone: missing from `Info.plist`, or not there in English, Sinhala
/// and Tamil (L1). [strings] is each language's `InfoPlist.strings`.
List<String> microphoneTextProblems({
  required String infoPlist,
  required Map<String, String> strings,
}) {
  final fallback = _plistString(infoPlist, _microphoneKey) ?? '';
  String text(String language) =>
      _stringsValue(strings[language] ?? '', _microphoneKey) ?? '';
  final en = text('en'), si = text('si'), ta = text('ta');
  return [
    if (fallback.isEmpty) 'Info.plist has no $_microphoneKey',
    if (en.isEmpty || en != fallback)
      'en.lproj: missing, or not the sentence in Info.plist',
    if (!_sinhala.hasMatch(si) || _tamil.hasMatch(si))
      'si.lproj: missing, or not in Sinhala',
    if (!_tamil.hasMatch(ta) || _sinhala.hasMatch(ta))
      'ta.lproj: missing, or not in Tamil',
  ];
}

/// What stops Xcode from putting the three `InfoPlist.strings` files in the
/// app: a language that is not a known region, a file the project does not
/// list, or a group of them that is not in the Runner group or not among the
/// resources the app target copies.
List<String> xcodeProjectProblems(String project) {
  final regions =
      (RegExp(r'knownRegions = \(([^)]*)\)').firstMatch(project)?[1] ?? '')
          .split(',')
          .map((region) => region.trim())
          .toSet();
  String? fileId(String language) => RegExp(
    '(\\w{24}) /\\* [^*]* \\*/ = \\{isa = PBXFileReference;[^}]*'
    'path = "?$language\\.lproj/InfoPlist\\.strings"?;',
  ).firstMatch(project)?[1];
  final files = [for (final language in _languages) fileId(language)];

  // The variant group that holds all three.
  final groupId =
      RegExp(
            r'(\w{24}) /\* [^*]* \*/ = \{\s*isa = PBXVariantGroup;\s*'
            r'children = \(([^)]*)\)',
          )
          .allMatches(project)
          .where((group) => files.every((id) => group[2]!.contains(id ?? '?')))
          .firstOrNull?[1];

  // The files' paths start at the Runner folder, so Xcode finds them only
  // if the variant group is in the group for that folder.
  final inRunnerGroup =
      groupId != null &&
      RegExp(r'isa = PBXGroup;\s*children = \(([^)]*)\);([^}]*)\}')
          .allMatches(project)
          .any(
            (group) =>
                group[2]!.contains('path = Runner;') &&
                group[1]!.contains(groupId),
          );

  // The build file for the group has to be in the resources phase of the
  // application target. RunnerTests has a resources phase too, and what is
  // listed there never reaches the app.
  final buildFileId = groupId == null
      ? null
      : RegExp(
          '(\\w{24}) /\\* [^*]* \\*/ = '
          '\\{isa = PBXBuildFile; fileRef = $groupId ',
        ).firstMatch(project)?[1];
  final appPhases =
      RegExp(
            r'isa = PBXNativeTarget;(.*?)productType = "([^"]*)";',
            dotAll: true,
          )
          .allMatches(project)
          .where((t) => t[2] == 'com.apple.product-type.application')
          .map(
            (target) =>
                RegExp(r'buildPhases = \(([^)]*)\)')
                    .firstMatch(target[1]!)?[1] ??
                '',
          )
          .join();
  final copied =
      buildFileId != null &&
      RegExp(
            r'(\w{24}) /\* [^*]* \*/ = \{\s*isa = PBXResourcesBuildPhase;'
            r'[^}]*?files = \(([^)]*)\)',
          )
          .allMatches(project)
          .any(
            (phase) =>
                appPhases.contains(phase[1]!) &&
                phase[2]!.contains(buildFileId),
          );
  return [
    for (final language in _languages)
      if (!regions.contains(language)) '$language is not a known region',
    for (final (index, language) in _languages.indexed)
      if (files[index] == null)
        '$language.lproj/InfoPlist.strings is not in the project',
    if (!inRunnerGroup) 'InfoPlist.strings is not in the Runner group',
    if (!copied) 'InfoPlist.strings is not copied into the app',
  ];
}

void main() {
  group('Android', () {
    test('the manifest has the microphone, the tel query and backup off', () {
      expect(manifestProblems(_read(_manifestPath)), isEmpty);
    });

    test('the extraction rules keep every storage area on the phone', () {
      expect(extractionRulesProblems(_read(_extractionRulesPath)), isEmpty);
    });
  });

  group('iOS', () {
    test('the microphone sentence is there in English, Sinhala and Tamil', () {
      expect(
        microphoneTextProblems(
          infoPlist: _read(_infoPlistPath),
          strings: _allStrings(),
        ),
        isEmpty,
      );
    });

    test('the Xcode project copies the three InfoPlist.strings files', () {
      expect(xcodeProjectProblems(_read(_projectPath)), isEmpty);
    });

    // Opening tel:1990 with launchUrl asks iOS nothing first, so Info.plist
    // lists no tel scheme. canLaunchUrl is different: on iOS it answers false
    // for a scheme that is not in LSApplicationQueriesSchemes.
    test('tel is a query scheme if the app asks whether it can open a URL', () {
      final asks = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .any((file) => file.readAsStringSync().contains('canLaunch'));
      final schemes =
          RegExp(
            r'<key>LSApplicationQueriesSchemes</key>\s*<array>(.*?)</array>',
            dotAll: true,
          ).firstMatch(_withoutComments(_read(_infoPlistPath)))?[1] ??
          '';
      expect(
        !asks || schemes.contains('<string>tel</string>'),
        isTrue,
        reason:
            'lib/ calls canLaunchUrl, so Info.plist needs '
            'LSApplicationQueriesSchemes with tel',
      );
    });
  });

  // Each test takes one setting out of the real file and expects the check
  // to name it. If the pattern matched nothing, the file would stay whole,
  // the check would find nothing and the test would fail.
  group('a setting taken out is caught:', () {
    for (final (setting, problem) in [
      (
        RegExp('<uses-permission[^>]*RECORD_AUDIO[^>]*>'),
        'no RECORD_AUDIO permission',
      ),
      (
        '<data android:scheme="tel"/>',
        'no <queries> intent for VIEW with the tel scheme',
      ),
      ('android:allowBackup="false"', 'allowBackup is not false'),
      ('android:fullBackupContent="false"', 'fullBackupContent is not false'),
      (
        RegExp('android:dataExtractionRules="[^"]*"'),
        'dataExtractionRules is not @xml/$_extractionRules',
      ),
    ]) {
      test('AndroidManifest.xml, $problem', () {
        final manifest = _read(_manifestPath).replaceFirst(setting, '');
        expect(manifestProblems(manifest), contains(problem));
      });
    }

    test('AndroidManifest.xml, a permission that is only in a comment', () {
      final manifest = _read(_manifestPath).replaceFirstMapped(
        RegExp('<uses-permission[^>]*RECORD_AUDIO[^>]*>'),
        (permission) => '<!-- ${permission[0]} -->',
      );
      expect(
        manifestProblems(manifest),
        contains('no RECORD_AUDIO permission'),
      );
    });

    test('extraction rules, one storage area left in the cloud backup', () {
      final rules = _read(_extractionRulesPath)
          .replaceFirst('<exclude domain="sharedpref" path="."/>', '');
      expect(
        extractionRulesProblems(rules),
        contains('<cloud-backup> does not exclude sharedpref'),
      );
    });

    test('extraction rules, no rules for the transfer to a new phone', () {
      final rules = _read(_extractionRulesPath).replaceFirst(
        RegExp('<device-transfer>.*</device-transfer>', dotAll: true),
        '',
      );
      expect(
        extractionRulesProblems(rules),
        contains('0 <device-transfer> sections, not one'),
      );
    });

    test('extraction rules, something included', () {
      final rules = _read(_extractionRulesPath).replaceFirst(
        '<cloud-backup>',
        '<cloud-backup><include domain="sharedpref" path="."/>',
      );
      expect(
        extractionRulesProblems(rules),
        contains('<cloud-backup> has an <include>'),
      );
    });

    test('Info.plist, no microphone sentence', () {
      final infoPlist = _read(_infoPlistPath).replaceFirst(
        RegExp('<key>$_microphoneKey</key>\\s*<string>[^<]*</string>'),
        '',
      );
      expect(
        microphoneTextProblems(infoPlist: infoPlist, strings: _allStrings()),
        contains('Info.plist has no $_microphoneKey'),
      );
    });

    for (final language in _languages) {
      test('$language.lproj, no microphone sentence', () {
        expect(
          microphoneTextProblems(
            infoPlist: _read(_infoPlistPath),
            strings: {..._allStrings(), language: ''},
          ),
          contains(startsWith('$language.lproj: missing')),
        );
      });
    }

    test('si.lproj and ta.lproj, an English copy', () {
      final strings = _allStrings();
      expect(
        microphoneTextProblems(
          infoPlist: _read(_infoPlistPath),
          strings: {...strings, 'si': strings['en']!, 'ta': strings['en']!},
        ),
        containsAll([
          startsWith('si.lproj: missing'),
          startsWith('ta.lproj: missing'),
        ]),
      );
    });

    test('Xcode project, Sinhala is not a known region', () {
      final project = _read(_projectPath).replaceFirst(RegExp(r'\bsi,\n'), '');
      expect(
        xcodeProjectProblems(project),
        contains('si is not a known region'),
      );
    });

    test('Xcode project, the Tamil file is not listed', () {
      final project = _read(_projectPath).replaceFirst(
        RegExp(r'^.*path = ta\.lproj/InfoPlist\.strings;.*\n', multiLine: true),
        '',
      );
      expect(
        xcodeProjectProblems(project),
        contains('ta.lproj/InfoPlist.strings is not in the project'),
      );
    });

    test('Xcode project, the files are not in the Runner group', () {
      final project = _read(_projectPath).replaceFirst(
        RegExp(r'^\s*\w{24} /\* InfoPlist\.strings \*/,\n', multiLine: true),
        '',
      );
      expect(
        xcodeProjectProblems(project),
        contains('InfoPlist.strings is not in the Runner group'),
      );
    });

    // The line that lists the files in a resources phase.
    final resource = RegExp(
      r'^\s*\w{24} /\* InfoPlist\.strings in Resources \*/,\n',
      multiLine: true,
    );

    test('Xcode project, the files are not among the resources', () {
      final project = _read(_projectPath).replaceFirst(resource, '');
      expect(
        xcodeProjectProblems(project),
        contains('InfoPlist.strings is not copied into the app'),
      );
    });

    // The first resources phase in the file is RunnerTests'. With the files
    // there the app builds, without the Sinhala and Tamil sentences.
    test('Xcode project, the files are among the resources of RunnerTests, '
        'not of the app', () {
      final real = _read(_projectPath);
      final line = resource.firstMatch(real)?[0] ?? '';
      final project = real
          .replaceFirst(resource, '')
          .replaceFirstMapped(
            RegExp(r'isa = PBXResourcesBuildPhase;[^}]*?files = \(\n'),
            (phase) => '${phase[0]}$line',
          );
      expect(
        resource.allMatches(project),
        hasLength(resource.allMatches(real).length),
        reason: 'the line was moved, not dropped',
      );
      expect(
        xcodeProjectProblems(project),
        contains('InfoPlist.strings is not copied into the app'),
      );
    });
  });
}
