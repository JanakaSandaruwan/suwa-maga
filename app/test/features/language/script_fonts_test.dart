import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:yaml/yaml.dart';

import 'translations.dart' as translations;

/// The characters a TrueType or OpenType font has a glyph for, read from its
/// `cmap` table (a Unicode subtable in format 4 or 12).
class FontCoverage {
  FontCoverage(Uint8List bytes) : _data = ByteData.sublistView(bytes) {
    int? cmap;
    for (var i = 0; i < _data.getUint16(4); i++) {
      final record = 12 + 16 * i;
      if (String.fromCharCodes(bytes, record, record + 4) == 'cmap') {
        cmap = _data.getUint32(record + 8);
      }
    }
    if (cmap == null) throw const FormatException('No cmap table');
    for (var i = 0; i < _data.getUint16(cmap + 2); i++) {
      final record = cmap + 4 + 8 * i;
      final platform = _data.getUint16(record);
      final encoding = _data.getUint16(record + 2);
      if (platform != 0 &&
          !(platform == 3 && (encoding == 1 || encoding == 10))) {
        continue;
      }
      final table = cmap + _data.getUint32(record + 4);
      switch (_data.getUint16(table)) {
        case 12:
          _format12 = table;
        case 4:
          _format4 ??= table;
      }
    }
    if (_format4 == null && _format12 == null) {
      throw const FormatException('No Unicode cmap subtable');
    }
  }

  final ByteData _data;
  int? _format4;
  int? _format12;

  bool has(int codePoint) => _glyph(codePoint) != 0;

  int _glyph(int c) {
    if (_format12 case final table?) {
      for (var i = 0; i < _data.getUint32(table + 12); i++) {
        final group = table + 16 + 12 * i;
        final start = _data.getUint32(group);
        if (c >= start && c <= _data.getUint32(group + 4)) {
          return _data.getUint32(group + 8) + c - start;
        }
      }
      return 0;
    }
    final table = _format4!;
    if (c > 0xFFFF) return 0;
    final segments2 = _data.getUint16(table + 6);
    final ends = table + 14;
    final starts = ends + segments2 + 2;
    final deltas = starts + segments2;
    final ranges = deltas + segments2;
    for (var i = 0; i < segments2; i += 2) {
      if (c > _data.getUint16(ends + i)) continue;
      final start = _data.getUint16(starts + i);
      if (c < start) return 0;
      final delta = _data.getUint16(deltas + i);
      final range = _data.getUint16(ranges + i);
      if (range == 0) return (c + delta) & 0xFFFF;
      final glyph = _data.getUint16(ranges + i + range + 2 * (c - start));
      return glyph == 0 ? 0 : (glyph + delta) & 0xFFFF;
    }
    return 0;
  }
}

/// The font files `pubspec.yaml` bundles for [family].
List<String> bundledFiles(String family) {
  final pubspec = loadYaml(File('pubspec.yaml').readAsStringSync()) as Map;
  final fonts = (pubspec['flutter'] as Map)['fonts'] as List;
  final entry = fonts.cast<Map>().singleWhere((f) => f['family'] == family);
  return [
    for (final f in entry['fonts'] as List) (f as Map)['asset'] as String,
  ];
}

void main() {
  // Unicode blocks, plus the zero-width joiners Sinhala uses in conjuncts.
  const sinhala = (from: 0x0D80, to: 0x0DFF);
  const tamil = (from: 0x0B80, to: 0x0BFF);
  const joiners = {0x200C, 0x200D};

  // Every app string, in all three languages.
  final strings = [
    for (final locale in ['en', ...translations.translatedLocales])
      for (final MapEntry(:key, :value) in translations.readArb(locale).entries)
        if (!key.startsWith('@') && value is String) value,
  ];

  for (final (language, block) in [
    (AppLanguage.si, sinhala),
    (AppLanguage.ta, tamil),
  ]) {
    final family = scriptFont(language)!;

    group(family, () {
      test('is bundled, and is the theme\'s fallback for its script', () {
        expect(scriptFonts, contains(family));
        final files = bundledFiles(family);
        expect(files, isNotEmpty);
        for (final file in files) {
          expect(File(file).existsSync(), isTrue, reason: file);
        }
      });

      // Every character of the script used in an app string, so none
      // renders as an empty box (L1).
      final needed = <int>{
        for (final text in strings)
          if (text.runes.any((r) => r >= block.from && r <= block.to))
            for (final r in text.runes)
              if ((r >= block.from && r <= block.to) || joiners.contains(r)) r,
      };

      test('has a glyph for every ${language.name} character the app uses', () {
        expect(needed, isNotEmpty, reason: 'at least the language name');
        for (final file in bundledFiles(family)) {
          final font = FontCoverage(File(file).readAsBytesSync());
          final missing = [
            for (final r in needed)
              if (!font.has(r)) 'U+${r.toRadixString(16).toUpperCase()}',
          ];
          expect(missing, isEmpty, reason: file);
          // The check can fail: this font has its own script's KA but not
          // the other script's (U+0D9A Sinhala KA, U+0B95 Tamil KA).
          final (own, other) = language == AppLanguage.si
              ? (0x0D9A, 0x0B95)
              : (0x0B95, 0x0D9A);
          expect(font.has(own), isTrue, reason: file);
          expect(font.has(other), isFalse, reason: file);
        }
      });
    });
  }
}
