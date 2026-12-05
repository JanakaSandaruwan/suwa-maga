/// Reads `content/` into parsed documents, keyed by path under `content/`.
library;

import 'dart:collection';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'csv.dart';
import 'report.dart';

/// Folders whose every file is content of one kind, with the extension each
/// must have. A `pathways/fever.yml` would otherwise be skipped in silence.
const folders = {
  'vocabulary': '.yaml',
  'pathways': '.yaml',
  'tips': '.yaml',
  'directory': '.csv',
};

/// Single files the bundler reads; anything else in `content/` (such as
/// `scenarios/`) is not part of the bundle.
const files = [
  'banned-terms.yaml',
  'redflags.yaml',
  'not-covered.yaml',
  'model/model.yaml',
];

/// The parsed content tree. YAML parses to plain maps (string keys), lists
/// and scalars; a directory CSV to [csvTable]. A file that fails to parse is
/// reported and left out.
SplayTreeMap<String, Object?> readContent(Directory content, Report report) {
  final docs = SplayTreeMap<String, Object?>();
  for (final path in files) {
    final file = File('${content.path}/$path');
    if (file.existsSync()) _read(file, path, docs, report);
  }
  for (final MapEntry(key: folder, value: extension) in folders.entries) {
    final dir = Directory('${content.path}/$folder');
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.startsWith('.')) continue;
      final path = '$folder/$name';
      if (!name.endsWith(extension)) {
        report.error(
          Loc(path),
          'unexpected file: files in $folder/ end in $extension',
        );
        continue;
      }
      _read(entity, path, docs, report);
    }
  }
  return docs;
}

void _read(File file, String path, Map<String, Object?> docs, Report report) {
  final at = Loc(path);
  final String text;
  try {
    text = file.readAsStringSync();
  } on FileSystemException catch (e) {
    report.error(at, 'cannot read: ${e.message}');
    return;
  }
  try {
    if (path.endsWith('.csv')) {
      docs[path] = csvTable(parseCsv(text), at, report);
    } else {
      docs[path] = plain(loadYaml(text, sourceUrl: file.uri), at, report);
    }
  } on YamlException catch (e) {
    report.error(
      at,
      'not valid YAML: ${e.message} (${e.span?.start.toolString})',
    );
  } on FormatException catch (e) {
    report.error(at, 'not valid CSV: ${e.message}');
  }
}

/// YAML as plain Dart values. Keys must be text, so `true:` or `3:` is an
/// error: quote it.
Object? plain(Object? node, Loc at, Report report) {
  if (node is Map) {
    final map = <String, Object?>{};
    for (final MapEntry(:key, :value) in node.entries) {
      if (key is! String) {
        report.error(at, 'key $key must be text: write it in quotes');
        continue;
      }
      map[key] = plain(value, at.key(key), report);
    }
    return map;
  }
  if (node is List) {
    return [
      for (final (i, item) in node.indexed) plain(item, at.item(i), report),
    ];
  }
  return node;
}

/// A CSV file as `{columns: [name], rows: [{name: field}]}`, names trimmed.
Map<String, Object?> csvTable(
  List<List<String>> records,
  Loc at,
  Report report,
) {
  final columns = records.isEmpty
      ? <String>[]
      : [for (final name in records.first) name.trim()];
  final rows = <Map<String, String>>[];
  if (columns.toSet().length != columns.length) {
    report.error(at, 'the header names a column twice');
    return {'columns': columns, 'rows': rows};
  }
  for (final (i, record) in records.skip(1).indexed) {
    if (record.length != columns.length) {
      report.error(
        at.key('row ${i + 1}'),
        'has ${record.length} fields; the header has ${columns.length}',
      );
      continue;
    }
    rows.add({for (final (j, name) in columns.indexed) name: record[j]});
  }
  return {'columns': columns, 'rows': rows};
}
