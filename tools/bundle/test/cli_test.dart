import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga_bundle/bundle.dart';

import 'support.dart';

void main() {
  late Directory temp;
  late String out;

  /// A stand-in repository root, whose tools/bundle/build/ is the scratch
  /// folder the bundle is staged in.
  late Directory repo;
  late Directory scratch;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('t04_bundle_');
    out = '${temp.path}/assets/content.json';
    repo = Directory('${temp.path}/repo');
    for (final pubspec in ['app', 'tools/bundle']) {
      File('${repo.path}/$pubspec/pubspec.yaml')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('name: stand_in\n');
    }
    scratch = Directory('${repo.path}/tools/bundle/build');
  });

  /// What is left in [dir], by name.
  List<String> namesIn(Directory dir) => [
    for (final e in dir.listSync()) e.path.substring(dir.path.length + 1),
  ];

  tearDown(() => temp.deleteSync(recursive: true));

  /// A copy of the fixture to break.
  Directory copyFixture() {
    final copy = Directory('${temp.path}/content');
    for (final entity in Directory(fixtureDir).listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.substring(fixtureDir.length);
      File('${copy.path}$path')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(entity.readAsBytesSync());
    }
    return copy;
  }

  (int, String) bundle(List<String> args) {
    final messages = StringBuffer();
    final status = runBundle(
      [
        '--presentations',
        fixturePresentations.join(','),
        '--out',
        out,
        ...args,
      ],
      out: messages,
      cwd: repo,
    );
    return (status, '$messages');
  }

  test('writes a bundle the app reads', () {
    final (status, messages) = bundle(['--content', fixtureDir]);
    expect(status, 0, reason: messages);
    expect(messages, contains('Wrote $out'));
    final json = jsonDecode(File(out).readAsStringSync());
    final content = ContentBundle.fromJson(json as Map<String, Object?>);
    expect(content.presentations, hasLength(2));
    expect(content.model, isNotNull);
    expect(namesIn(File(out).parent), ['content.json']);
    expect(namesIn(scratch), isEmpty);
  });

  test('exits 1 when it cannot write, and leaves no temporary file', () {
    Directory(out).createSync(recursive: true);
    final (status, messages) = bundle(['--content', fixtureDir]);
    expect(status, 1);
    expect(messages, contains('error: cannot write $out'));
    expect(namesIn(File(out).parent), ['content.json']);
    expect(Directory(out).listSync(), isEmpty);
    expect(namesIn(scratch), isEmpty);
  });

  test('exits 1 and writes nothing on an error, naming the file and place', () {
    final content = copyFixture();
    final fever = File('${content.path}/pathways/sample_fever.yaml');
    fever.writeAsStringSync(
      fever.readAsStringSync().replaceFirst(
        'reviewed_by: Sample reviewer (not clinical content)',
        'reviewed_by: null',
      ),
    );
    final (status, messages) = bundle(['--content', content.path]);
    expect(status, 1);
    expect(
      messages,
      contains(
        'error: content/pathways/sample_fever.yaml: reviewed_by: not reviewed',
      ),
    );
    expect(File(out).existsSync(), isFalse);
  });

  test('reports YAML that does not parse', () {
    final content = copyFixture();
    File('${content.path}/not-covered.yaml').writeAsStringSync('band: [opd\n');
    final (status, messages) = bundle(['--content', content.path]);
    expect(status, 1);
    expect(messages, contains('content/not-covered.yaml: not valid YAML'));
  });

  test('fails on a file in a content folder with the wrong extension', () {
    final content = copyFixture();
    File('${content.path}/pathways/sample_fever.yaml')
        .renameSync('${content.path}/pathways/sample_fever.yml');
    final (status, messages) = bundle(['--content', content.path]);
    expect(status, 1);
    expect(messages, contains('pathways/sample_fever.yml: unexpected file'));
  });

  test('with --allow-incomplete, passes a partial tree and writes nothing', () {
    final content = copyFixture();
    Directory('${content.path}/pathways').deleteSync(recursive: true);
    File('${content.path}/model/model.yaml').deleteSync();

    var (status, messages) = bundle([
      '--content',
      content.path,
      '--allow-incomplete',
    ]);
    expect(status, 0, reason: messages);
    expect(messages, contains('notice: content/model/model.yaml'));
    expect(messages, contains('incomplete'));
    expect(File(out).existsSync(), isFalse);

    (status, messages) = bundle(['--content', content.path]);
    expect(status, 1);
    expect(File(out).existsSync(), isFalse);
  });

  test('exits 64 on bad usage', () {
    expect(bundle(['--frobnicate']).$1, 64);
    expect(bundle(['--content']).$1, 64);
  });

  test('--help prints the options and writes nothing; --allow-incomplete is '
      'for partial content locally, not for CI or an app build', () {
    final (status, messages) = bundle(['--help']);
    expect(status, 0);
    expect(messages, usage);
    expect(File(out).existsSync(), isFalse);

    final lines = usage.split('\n');
    final from = lines.indexWhere((l) => l.contains('--allow-incomplete'));
    final to = lines.indexWhere((l) => l.contains('--help'));
    expect(from, isNonNegative);
    expect(to, greaterThan(from));
    final option = lines.sublist(from, to).map((l) => l.trim()).join(' ');
    expect(option, contains('partial content locally'));
    expect(option, contains('CI and app builds run without it'));
  });

  test('finds the repository root from tools/bundle', () {
    final root = findRepoRoot(Directory.current)!;
    expect(File('${root.path}/app/pubspec.yaml').existsSync(), isTrue);
    expect(Directory.current.absolute.path, startsWith(root.path));
  });
}
