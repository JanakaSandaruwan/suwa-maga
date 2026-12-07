/// The command line: `dart run bin/bundle.dart [options]`.
library;

import 'dart:convert';
import 'dart:io';

import 'builder.dart';
import 'report.dart';
import 'sources.dart';

const usage = '''
Checks content/ and writes app/assets/content.json.

Usage: dart run bin/bundle.dart [options]   (from tools/bundle)

  --content <dir>       the content folder (default: <repo>/content)
  --out <file>          where to write the bundle
                        (default: <repo>/app/assets/content.json)
  --presentations <ids> the pathways a full build needs, comma-separated
                        (default: fever,cough_breathing, the C9 decision)
  --allow-incomplete    content that isn't there yet is a notice, not an
                        error; the bundle is written only once it is complete.
                        For working on partial content locally. CI and app
                        builds run without it, so a missing file fails them.
  -h, --help            show this help

Exit status: 0 when the content passes, 1 on any error, 64 on bad usage.
''';

/// Runs the bundler and returns the exit status. Messages go to [out].
int runBundle(List<String> args, {required StringSink out, Directory? cwd}) {
  String? content;
  String? output;
  var expected = c9Presentations;
  var allowIncomplete = false;
  final words = [
    for (final arg in args)
      if (arg.startsWith('--') && arg.contains('=')) ...[
        arg.substring(0, arg.indexOf('=')),
        arg.substring(arg.indexOf('=') + 1),
      ] else
        arg,
  ];
  for (var i = 0; i < words.length; i++) {
    final arg = words[i];
    String value() {
      if (i + 1 >= words.length) throw FormatException('$arg needs a value');
      return words[++i];
    }

    try {
      switch (arg) {
        case '--content':
          content = value();
        case '--out':
          output = value();
        case '--presentations':
          expected = {
            for (final id in value().split(','))
              if (id.trim().isNotEmpty) id.trim(),
          };
        case '--allow-incomplete':
          allowIncomplete = true;
        case '-h' || '--help':
          out.write(usage);
          return 0;
        default:
          throw FormatException('unknown option $arg');
      }
    } on FormatException catch (e) {
      out
        ..writeln(e.message)
        ..write(usage);
      return 64;
    }
  }

  final root = findRepoRoot(cwd ?? Directory.current);
  if (content == null || output == null) {
    if (root == null) {
      out.writeln(
        'Cannot find the repository root (a folder with app/pubspec.yaml '
        'and tools/bundle/pubspec.yaml); pass --content and --out.',
      );
      return 64;
    }
    content ??= '${root.path}/content';
    output ??= '${root.path}/app/assets/content.json';
  }

  final report = Report();
  final contentDir = Directory(content);
  if (!contentDir.existsSync()) {
    out.writeln('error: $content does not exist');
    return 1;
  }
  final docs = readContent(contentDir, report);
  final result = buildBundle(
    docs,
    report,
    allowIncomplete: allowIncomplete,
    expectedPresentations: expected,
  );

  for (final severity in Severity.values) {
    for (final d in report.all.where((d) => d.severity == severity)) {
      out.writeln(d);
    }
  }
  final counts = [
    for (final severity in Severity.values)
      '${report.all.where((d) => d.severity == severity).length} '
          '${severity.name}s',
  ].join(', ');

  final bundle = result.bundle;
  if (bundle == null) {
    out.writeln(
      report.hasErrors
          ? 'Content check failed ($counts); $output not written.'
          : 'Content passes so far but is incomplete ($counts); '
                '$output not written.',
    );
    return report.hasErrors ? 1 : 0;
  }

  try {
    _writeThrough(
      File(output),
      '${const JsonEncoder.withIndent('  ').convert(bundle)}\n',
      scratch: root == null
          ? Directory.systemTemp
          : Directory('${root.path}/tools/bundle/build'),
    );
  } on FileSystemException catch (e) {
    out.writeln('error: cannot write $output: ${e.message} (${e.osError})');
    return 1;
  }
  final presentations = (bundle['presentations'] as List).length;
  out.writeln(
    'Wrote $output: content version ${bundle['content_version']}, '
    '$presentations presentations ($counts).',
  );
  return 0;
}

/// Writes [text] to [file] by way of a temporary file in [scratch], never in
/// [file]'s own folder: the app ships everything in `app/assets/`, so a
/// temporary file left there would ship too. The temporary folder is
/// removed whatever happens.
void _writeThrough(File file, String text, {required Directory scratch}) {
  scratch.createSync(recursive: true);
  final temp = scratch.createTempSync('content.');
  try {
    final staged = File('${temp.path}/content.json')..writeAsStringSync(text);
    file.parent.createSync(recursive: true);
    try {
      staged.renameSync(file.path);
    } on FileSystemException {
      // On another disk a rename cannot reach: copy instead.
      staged.copySync(file.path);
    }
  } finally {
    temp.deleteSync(recursive: true);
  }
}

/// The nearest folder at or above [from] holding the app and this tool.
Directory? findRepoRoot(Directory from) {
  var dir = from.absolute;
  while (true) {
    if (File('${dir.path}/app/pubspec.yaml').existsSync() &&
        File('${dir.path}/tools/bundle/pubspec.yaml').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) return null;
    dir = parent;
  }
}
