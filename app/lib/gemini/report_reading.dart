/// What Gemini read from the framed part of a report photo, and the checks
/// that decide whether any of it may be used (#164).
///
/// Nothing here is wired in: no screen, flow or provider uses it. #163 does
/// that.
library;

import 'dart:convert';

import 'report_values.dart';

/// What stopped a report from being read. One value for each way the call
/// can fail and for each way the reply can be of no use.
enum ReportReadingFault {
  /// The call failed: network, App Check, quota, a blocked or empty response.
  callFailed,

  /// No reply within the time limit.
  timedOut,

  /// The reply holds no text.
  emptyReply,

  /// The reply was rejected: not JSON, or not the shape the schema asks for.
  /// A missing or unknown key, a value of the wrong type, a unit that is not
  /// one of the test's, or an NS1 result that is not one of the three.
  malformed,

  /// Gemini answered `readable: false`: not a report, or too blurred, dark
  /// or cut off to read.
  unreadable,

  /// The image was readable and the reply well formed, but it gave nothing
  /// to use: none of the tests the app knows, or every result refused.
  nothingUsable,
}

/// Why no report values were returned. The caller treats every fault alike:
/// it asks the patient to type the results, or goes on without them.
///
/// [message] says where the fault is by key, such as `platelet_count.unit`,
/// and never quotes the reply, so it is safe to log.
class ReportReadingException implements Exception {
  const ReportReadingException(this.fault, this.message);

  final ReportReadingFault fault;
  final String message;

  @override
  String toString() => 'ReportReadingException(${fault.name}): $message';
}

/// One result as Gemini read it: the number as printed and the unit printed
/// beside it. Not converted and not checked against any bound.
final class ReportMeasurement {
  ReportMeasurement._(this.value, this.unit);

  final num value;
  final ReportUnit unit;
}

/// A reply that passed [parseReportReading], which is the only thing that
/// makes one. It holds what Gemini said it read and no more: numbers, units
/// from the fixed list, and a yes or no.
final class ReportReading {
  ReportReading._(Map<ReportTest, ReportMeasurement> measurements, this.ns1)
    : measurements = Map.unmodifiable(measurements);

  /// The tests Gemini found on the report, each as it read it.
  final Map<ReportTest, ReportMeasurement> measurements;

  /// The dengue NS1 result, or null when the report does not have the test.
  final DengueNs1? ns1;

  /// Each result in its test's standard unit ([standardValue]), with the
  /// number and unit as Gemini read them kept on it
  /// ([ReportValue.numberAsRead], [ReportValue.unitAsRead]) for the confirm
  /// screen. A result that is refused is left out and listed in `refused`,
  /// never corrected.
  ReportValues standard() {
    final values = <ReportValue>[];
    final refused = <ReportTest, ReportRefusal>{};
    for (final MapEntry(key: test, value: read) in measurements.entries) {
      try {
        values.add(standardValue(test, read.value, read.unit));
      } on ReportValueRefused catch (refusal) {
        refused[test] = refusal.reason;
      }
    }
    return ReportValues(values: values, ns1: ns1, refused: refused);
  }
}

/// Reads Gemini's reply to a report request into a [ReportReading], or
/// throws a [ReportReadingException] naming the first thing wrong. Plain
/// Dart: the same reply always gives the same result.
///
/// A reply that fails any check is rejected whole. Nothing is repaired or
/// dropped to make it pass.
///
/// The checks:
///
/// 1. The reply is a JSON object with the schema's keys and no others
///    (`reportResponseSchema`): `readable` and `dengue_ns1`, which must be
///    there, and the four tests, each of which may be left out.
/// 2. `readable` is true or false. `dengue_ns1` is `positive`, `negative`
///    or `absent`.
/// 3. A test that is there is an object with `value` and `unit` and no other
///    key. `value` is a JSON number: text that looks like a number is not
///    one. `unit` is one of that test's units or `other`.
/// 4. `readable: false` is [ReportReadingFault.unreadable], whatever else the
///    reply holds. The shape is checked first, so beside a key the schema
///    does not have it is [ReportReadingFault.malformed].
///
/// What the checks do not do: they cannot tell whether a number is the one
/// on the paper, whether it belongs to that test, or whether the unit is the
/// one printed. [ReportReading.standard] refuses a number no body can have,
/// and no more: the comment on [ReportTest] lists the wrong readings that
/// pass. The patient has to see what was read before it is used (C7).
ReportReading parseReportReading(String raw) {
  if (raw.trim().isEmpty) {
    throw const ReportReadingException(
      ReportReadingFault.emptyReply,
      'The reply holds no text',
    );
  }
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    // Never the raw text in the error: Gemini wrote it, from a photo.
    throw _malformed('The reply is not JSON');
  }
  if (json is! Map<String, Object?>) {
    throw _malformed('The reply is not an object');
  }

  final tests = {for (final test in ReportTest.values) test.json: test};
  for (final key in json.keys) {
    if (key != _readable && key != DengueNs1.test && !tests.containsKey(key)) {
      // The key is never named: Gemini wrote it.
      throw _malformed('The reply has a key the schema does not have');
    }
  }

  final readable = switch (json[_readable]) {
    final bool value => value,
    _ => throw _malformed('"$_readable" is not true or false'),
  };
  final ns1 = _ns1(json[DengueNs1.test]);

  final measurements = <ReportTest, ReportMeasurement>{};
  for (final test in ReportTest.values) {
    if (!json.containsKey(test.json)) continue;
    measurements[test] = _measurement(json[test.json], test);
  }

  if (!readable) {
    throw const ReportReadingException(
      ReportReadingFault.unreadable,
      'Gemini answered that it cannot read the image as a report',
    );
  }
  return ReportReading._(measurements, ns1);
}

/// The values a reader returns for the reply [raw]: [parseReportReading],
/// then [ReportReading.standard].
///
/// Throws [ReportReadingException]: every fault of the parser, and
/// [ReportReadingFault.nothingUsable] when the reply gave no result that can
/// be used and no NS1 result. So what this returns always holds something.
ReportValues reportValuesOf(String raw) {
  final values = parseReportReading(raw).standard();
  if (values.isEmpty) {
    throw ReportReadingException(
      ReportReadingFault.nothingUsable,
      values.refused.isEmpty
          ? 'The reply holds none of the tests the app reads'
          : 'Every result in the reply was refused: '
                '${[for (final MapEntry(:key, :value) in values.refused.entries) '${key.json} ${value.name}'].join(', ')}',
    );
  }
  return values;
}

const _readable = 'readable';

/// Null for `absent`. A reply without the key is rejected, like any other
/// value that is not one of the three.
DengueNs1? _ns1(Object? json) {
  if (json == DengueNs1.absent) return null;
  for (final result in DengueNs1.values) {
    if (result.json == json) return result;
  }
  throw _malformed('"${DengueNs1.test}" is not one of its three values');
}

ReportMeasurement _measurement(Object? json, ReportTest test) {
  final where = test.json;
  if (json is! Map<String, Object?>) {
    throw _malformed('$where is not an object');
  }
  for (final key in json.keys) {
    if (key != 'value' && key != 'unit') {
      throw _malformed('$where has a key the schema does not have');
    }
  }
  final value = switch (json['value']) {
    final num number => number,
    _ => throw _malformed('$where.value is not a number'),
  };
  final unit = json['unit'];
  for (final known in [...test.units, ReportUnit.other]) {
    if (known.json == unit) return ReportMeasurement._(value, known);
  }
  throw _malformed('$where.unit is not one of its units');
}

ReportReadingException _malformed(String message) =>
    ReportReadingException(ReportReadingFault.malformed, message);
