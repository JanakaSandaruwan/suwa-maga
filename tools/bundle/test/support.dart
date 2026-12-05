import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga_bundle/bundle.dart';

/// A complete, valid content tree of sample (not clinical) text.
const fixtureDir = 'test/fixtures/content';

const fixturePresentations = {'sample_fever', 'sample_cough'};

/// The fixture, freshly parsed, so a test can change it freely.
Map<String, Object?> fixture() {
  final report = Report();
  final docs = readContent(Directory(fixtureDir), report);
  expect(report.all, isEmpty, reason: 'the fixture parses cleanly');
  return docs;
}

typedef Run = ({Map<String, Object?>? bundle, bool complete, Report report});

Run run(Map<String, Object?> docs, {bool allowIncomplete = false}) {
  final report = Report();
  final result = buildBundle(
    docs,
    report,
    allowIncomplete: allowIncomplete,
    expectedPresentations: fixturePresentations,
  );
  return (bundle: result.bundle, complete: result.complete, report: report);
}

List<String> errorsOf(Run r) => [for (final d in r.report.errors) '$d'];

List<String> warningsOf(Run r) => [for (final d in r.report.warnings) '$d'];

List<String> noticesOf(Run r) => [
  for (final d in r.report.all)
    if (d.severity == Severity.notice) '$d',
];

/// The run failed, with an error containing every one of [fragments].
void expectError(Run r, List<String> fragments) {
  expect(r.bundle, isNull, reason: 'no bundle when there is an error');
  expect(
    errorsOf(r),
    contains(allOf([for (final f in fragments) contains(f)])),
  );
}

/// The run passed and wrote a bundle the app accepts.
ContentBundle expectBundle(Run r) {
  expect(errorsOf(r), isEmpty);
  expect(r.bundle, isNotNull);
  return ContentBundle.fromJson(
    jsonDecode(jsonEncode(r.bundle)) as Map<String, Object?>,
  );
}

Map<String, Object?> doc(Map<String, Object?> docs, String path) =>
    docs[path] as Map<String, Object?>;

List<Object?> listIn(Map<String, Object?> map, String key) =>
    map[key] as List<Object?>;

/// The item with [id] in the list [key] of [map].
Map<String, Object?> byId(Map<String, Object?> map, String key, String id) =>
    listIn(
      map,
      key,
    ).cast<Map<String, Object?>>().firstWhere((item) => item['id'] == id);

Map<String, Object?> fever(Map<String, Object?> docs) =>
    doc(docs, 'pathways/sample_fever.yaml');

Map<String, Object?> cough(Map<String, Object?> docs) =>
    doc(docs, 'pathways/sample_cough.yaml');

Map<String, Object?> cause(Map<String, Object?> docs, String id) =>
    byId(fever(docs), 'differentials', id);

Map<String, Object?> question(Map<String, Object?> docs, String id) =>
    byId(fever(docs), 'questions', id);

/// Text in all three languages from an English sample.
Map<String, Object?> text(String en) => {
  'en': en,
  'si': '[si] $en',
  'ta': '[ta] $en',
};

List<Map<String, String>> directoryRows(Map<String, Object?> docs) =>
    (doc(docs, 'directory/sample_district.csv')['rows'] as List)
        .cast<Map<String, String>>();
