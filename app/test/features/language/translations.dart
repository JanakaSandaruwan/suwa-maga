/// Lists the Sinhala and Tamil app strings still waiting for a human
/// translation (L1, L5), for the person who hands them to a translator.
///
/// Until a translator's text replaces it, a value in `app_si.arb` or
/// `app_ta.arb` is an exact copy of the English. From `app/`:
///
///     dart run test/features/language/translations.dart       # si and ta
///     dart run test/features/language/translations.dart ta    # Tamil only
///
/// It prints one tab-separated line per string (locale, key, English, and the
/// English description as context), ready to paste into a spreadsheet.
library;

import 'dart:convert';
import 'dart:io';

/// The languages a person translates into.
const translatedLocales = ['si', 'ta'];

/// Keys meant to read the same in every language: the brand, the number to
/// call, and each language's name in its own script (L2). Equal to the
/// English, they are still not untranslated.
const sameInEveryLanguage = {
  'common_app_name',
  'common_call_1990',
  'language_english',
  'language_sinhala',
  'language_tamil',
};

const _arbDir = 'lib/l10n';

Map<String, Object?> readArb(String locale, {String dir = _arbDir}) =>
    jsonDecode(File('$dir/app_$locale.arb').readAsStringSync())
        as Map<String, Object?>;

/// A string still to translate.
typedef Untranslated = ({
  String locale,
  String key,
  String english,
  String description,
});

/// The strings in [locale] that are still English copies, in file order.
List<Untranslated> untranslated(String locale, {String dir = _arbDir}) {
  final en = readArb('en', dir: dir);
  return [
    for (final MapEntry(:key, :value) in readArb(locale, dir: dir).entries)
      if (!key.startsWith('@') &&
          !sameInEveryLanguage.contains(key) &&
          value is String &&
          value == en[key])
        (
          locale: locale,
          key: key,
          english: value,
          description: (_meta(en, key)?['description'] as String?) ?? '',
        ),
  ];
}

/// Placeholders the English declares, such as the emergency card's
/// `{reason}`, that [locale]'s text has lost, as `key: {name}`. A translation
/// must keep every one.
List<String> missingPlaceholders(String locale, {String dir = _arbDir}) {
  final en = readArb('en', dir: dir);
  final arb = readArb(locale, dir: dir);
  return [
    for (final key in en.keys.where((k) => !k.startsWith('@')))
      if (arb[key] case final String text)
        for (final name
            in (_meta(en, key)?['placeholders'] as Map?)?.keys ??
                const <Object?>[])
          if (!RegExp('\\{\\s*$name\\s*[,}]').hasMatch(text)) '$key: {$name}',
  ];
}

/// The listing [main] prints: a header, then one line per untranslated
/// string in [locales].
String listing(Iterable<String> locales, {String dir = _arbDir}) => [
  'locale\tkey\tenglish\tdescription',
  for (final locale in locales)
    for (final u in untranslated(locale, dir: dir))
      [u.locale, u.key, u.english, u.description].map(_cell).join('\t'),
].join('\n');

Map<String, Object?>? _meta(Map<String, Object?> en, String key) =>
    en['@$key'] as Map<String, Object?>?;

String _cell(String text) => text.replaceAll(RegExp(r'[\t\r\n]+'), ' ');

void main(List<String> args) {
  final locales = args.isEmpty ? translatedLocales : args;
  if (!locales.every(translatedLocales.contains)) {
    stderr.writeln('Usage: translations.dart [si|ta]');
    exitCode = 64;
    return;
  }
  stdout.writeln(listing(locales));
  final count = locales.expand(untranslated).length;
  stderr.writeln('$count strings still need a human translation.');
}
