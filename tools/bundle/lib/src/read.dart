/// Readers for parsed content values. Each reports what is wrong and returns
/// null, so one run lists every problem instead of stopping at the first.
library;

import 'package:suwa_maga/engine/redflags/normalize.dart';

import 'report.dart';

/// The app languages, in the order text is written (L1).
const languages = ['en', 'si', 'ta'];

/// Ids are lower-case letters, digits and underscores, e.g. `fever_days`,
/// `2_to_4_days`.
final _id = RegExp(r'^[a-z0-9][a-z0-9_]*$');

final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Text with no letter or digit: empty, spaces, punctuation, or invisible
/// format characters such as a zero-width space or joiner. A patient sees
/// nothing in it, so it is no text at all.
bool isBlank(Object? value) =>
    value is! String || normalizeForMatching(value).isEmpty;

/// A mapping whose keys are all in [allowed]; anything else is a typo, so it
/// is an error rather than silently ignored.
Map<String, Object?>? readMap(
  Object? value,
  Loc at,
  Report report, {
  required Set<String> allowed,
  Map<String, String> hints = const {},
}) {
  if (value is! Map<String, Object?>) {
    report.error(at, 'expected a mapping of keys to values');
    return null;
  }
  for (final key in value.keys) {
    if (!allowed.contains(key)) {
      report.error(
        at.key(key),
        hints[key] ?? 'unknown key; expected one of ${allowed.join(', ')}',
      );
    }
  }
  return value;
}

/// A list, or an empty list when [value] is absent.
List<Object?>? readList(Object? value, Loc at, Report report) {
  if (value == null) return const [];
  if (value is List<Object?>) return value;
  report.error(at, 'expected a list');
  return null;
}

String? readId(Object? value, Loc at, Report report, {String what = 'id'}) {
  if (value == null) {
    report.error(at, 'missing $what');
    return null;
  }
  if (value is! String) {
    report.error(at, '$what $value must be text: write it in quotes');
    return null;
  }
  if (!_id.hasMatch(value)) {
    report.error(
      at,
      '$what "$value" must be lower-case letters, digits and underscores',
    );
    return null;
  }
  return value;
}

/// A list of ids, each reported where it is wrong.
List<String> readIds(Object? value, Loc at, Report report, {String? what}) => [
  for (final (i, item) in (readList(value, at, report) ?? const []).indexed)
    ?readId(item, at.item(i), report, what: what ?? 'id'),
];

/// Reviewed text in all three languages: `{en: …, si: …, ta: …}` (L1).
Map<String, String>? readText(Object? value, Loc at, Report report) {
  if (value == null) {
    report.error(at, 'missing: needs text in en, si and ta (L1)');
    return null;
  }
  if (value is! Map<String, Object?>) {
    report.error(at, 'expected text as {en: …, si: …, ta: …} (L1)');
    return null;
  }
  var ok = true;
  for (final key in value.keys) {
    if (!languages.contains(key)) {
      report.error(at.key(key), 'unknown language; text has en, si and ta');
      ok = false;
    }
  }
  for (final lang in languages) {
    final text = value[lang];
    if (isBlank(text)) {
      report.error(at, 'no $lang text (L1)');
      ok = false;
    }
  }
  return ok
      ? {for (final lang in languages) lang: value[lang] as String}
      : null;
}

bool readBool(Object? value, Loc at, Report report, {required bool orElse}) {
  if (value == null) return orElse;
  if (value is bool) return value;
  report.error(at, 'expected true or false');
  return orElse;
}

/// Question id to answer id, as in `when` and `ask_if`.
Map<String, String>? readAnswers(Object? value, Loc at, Report report) {
  if (value == null) return const {};
  if (value is! Map<String, Object?>) {
    report.error(at, 'expected question id: answer pairs');
    return null;
  }
  final answers = <String, String>{};
  var ok = true;
  for (final MapEntry(:key, value: answer) in value.entries) {
    final question = readId(key, at, report, what: 'question id');
    final id = readId(answer, at.key(key), report, what: 'answer');
    if (question == null || id == null) {
      ok = false;
    } else {
      answers[question] = id;
    }
  }
  return ok ? answers : null;
}

/// `reviewed_by`: required and never blank, so a file without one is never
/// served (T2). In M1 it reads `Not clinically reviewed: M1 prototype,
/// drafted from <source>`: no clinician has signed the content off, which
/// T7 requires before any real patient use (M2).
String? readReviewer(Object? value, Loc at, Report report) {
  if (value is String && !isBlank(value)) return value;
  report.error(
    at,
    'not reviewed: reviewed_by is required; for M1 it reads '
    '"Not clinically reviewed: M1 prototype, drafted from <source>" (T2)',
  );
  return null;
}

/// A `YYYY-MM-DD` date that exists.
String? readDate(Object? value, Loc at, Report report) {
  if (value is String && _date.hasMatch(value)) {
    final date = DateTime.tryParse(value);
    if (date != null && date.toIso8601String().startsWith(value)) {
      return value;
    }
  }
  report.error(at, 'expected a date written YYYY-MM-DD, got "$value"');
  return null;
}
