import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/gemini/table_prompt.dart';
import 'package:suwa_maga/gemini/table_request.dart';
import 'package:suwa_maga/gemini/table_schema.dart';

import '../fakes/sample_content.dart';
import 'generated_table_test_support.dart';
import 'table_probe.dart' as probe;

const _english = 'test/gemini/fixtures/probe_leg_pain_english.json';
const _sinhala = 'test/gemini/fixtures/probe_leg_pain_sinhala.json';

/// What one run printed, and how it ended.
typedef _Run = ({int code, String out, String err});

_Run _run(List<String> args, {String? bannedPath}) {
  final out = StringBuffer();
  final err = StringBuffer();
  final code = bannedPath == null
      ? probe.run(args, out: out, err: err)
      : probe.run(args, out: out, err: err, bannedPath: bannedPath);
  return (code: code, out: out.toString(), err: err.toString());
}

void main() {
  group('what a table request sends', () {
    // The body the app's builder makes with the real sample bundle, for
    // every language, age band and sex a request can carry.
    final bodies = [
      for (final language in AppLanguage.values)
        for (final ageBand in AgeBand.values)
          for (final sex in Sex.values)
            RequestBuilder(sampleContent())
                .buildTable(
                  TableRequest(
                    problem: 'my knee hurts',
                    language: language,
                    ageBand: ageBand,
                    sex: sex,
                  ),
                )
                .toJson(),
    ];

    test('prompt prints the system instruction of every table request, and '
        'nothing else', () {
      final run = _run(['prompt']);

      expect(run.code, 0);
      expect(run.out, tablePrompt);
      for (final body in bodies) {
        final instruction = body['systemInstruction']! as Map<String, Object?>;
        final parts = instruction['parts']! as List<Object?>;
        expect((parts.single! as Map<String, Object?>)['text'], run.out);
      }
    });

    test('schema prints the response schema of every table request, and '
        'nothing else', () {
      final run = _run(['schema']);

      expect(run.code, 0);
      final printed = jsonDecode(run.out);
      expect(printed, tableResponseSchema());
      for (final body in bodies) {
        final config = body['generationConfig']! as Map<String, Object?>;
        // Through JSON, as the request is when it is sent.
        expect(printed, jsonDecode(jsonEncode(config['responseJsonSchema'])));
      }
    });

    test('the sizes go to standard error, measured as sent', () {
      expect(
        _run(['prompt']).err,
        'System instruction: ${tablePrompt.runes.length} code points, '
        '${utf8.encode(tablePrompt).length} bytes as UTF-8.\n',
      );
      expect(
        _run(['schema']).err,
        contains('${jsonEncode(tableResponseSchema()).length} bytes'),
      );
    });

    test('neither part holds the sample problem the request is built with', () {
      expect(
        probe.tableRequest(problem: 'zebra').systemInstruction,
        isNot(contains('zebra')),
      );
      expect(_run(['prompt']).out, isNot(contains('leg pain')));
      expect(_run(['schema']).out, isNot(contains('leg pain')));
    });
  });

  group('check', () {
    late Directory dir;

    String write(String name, Object? reply) {
      final file = File('${dir.path}/$name');
      file.writeAsStringSync(reply is String ? reply : jsonEncode(reply));
      return file.path;
    }

    setUp(() => dir = Directory.systemTemp.createTempSync('t70_probe_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('accepts the recorded English reply and says how big it is', () {
      final run = _run(['check', 'en', _english]);

      expect(run.code, 0);
      expect(
        run.out,
        '$_english\taccepted\t6 causes, 6 questions, 6 evidence rows\n',
      );
      expect(
        run.err,
        'Language: en. Banned lists on every text: none; '
        'on the warning signs as well: none.\n',
      );
    });

    test('rejects the recorded Sinhala reply with the fault and its place, '
        'and never a word of the reply', () {
      final run = _run(['check', 'si', _sinhala]);

      expect(run.code, 1);
      expect(
        run.out,
        '$_sinhala\trejected\twrongScript\tcauses[2].warning_signs[0] holds '
        'Latin letters that are not an abbreviation of 2 to 5 capital letters '
        'or digits\n',
      );
    });

    test('one line for each file, in the order given, and 1 when any is '
        'rejected', () {
      final good = write('good.json', validTable(language: AppLanguage.ta));
      final notATable = write('words.json', 'I cannot help with that.');
      final notCovered = write('not_covered.json', {
        'covered': false,
        'causes': <Object?>[],
        'questions': <Object?>[],
        'evidence': <Object?>[],
      });

      final run = _run(['check', 'ta', good, notATable, notCovered]);

      expect(run.code, 1);
      expect(const LineSplitter().convert(run.out), [
        '$good\taccepted\t2 causes, 2 questions, 2 evidence rows',
        '$notATable\trejected\tmalformed\tThe reply is not JSON',
        startsWith('$notCovered\trejected\tnotCovered\t'),
      ]);
    });

    test('the language is the one the replies are checked in', () {
      // The English reply is no Sinhala text.
      final run = _run(['check', 'si', _english]);

      expect(run.code, 1);
      expect(run.out, startsWith('$_english\trejected\twrongScript\t'));
    });

    test('a file that is not there is reported, and the rest are still '
        'checked', () {
      final missing = '${dir.path}/missing.json';

      final run = _run(['check', 'en', missing, _english]);

      expect(run.code, 1);
      expect(const LineSplitter().convert(run.out), [
        '$missing\tnot read',
        startsWith('$_english\taccepted\t'),
      ]);
    });

    group('with banned lists', () {
      late String asked;
      late String onTheCard;

      setUp(() {
        // "influenza" is in the `conditions` list and "paracetamol" in
        // `medicines`, in the real file.
        final question = validTable();
        questionOf(question, 0)['text'] = 'Have you taken paracetamol today?';
        asked = write('asked.json', question);
        final sign = validTable();
        listOf(causeOf(sign, 0), 'warning_signs')[0] = 'it may be influenza';
        onTheCard = write('on_the_card.json', sign);
      });

      test('none is used unless one is named', () {
        final run = _run(['check', 'en', asked, onTheCard]);

        expect(run.code, 0);
        expect(run.err, contains('every text: none'));
      });

      test('--banned scans every text with lists of the real file', () {
        final run = _run(['check', 'en', '--banned=medicines,doses', asked]);

        expect(run.code, 1);
        expect(
          run.out,
          '$asked\trejected\tbannedTerm\tquestions[0].text holds the banned '
          'term or pattern "paracetamol"\n',
        );
        expect(run.err, contains('every text: medicines, doses;'));
      });

      test('--banned-on-card scans the warning signs only', () {
        final run = _run([
          'check',
          'en',
          '--banned-on-card=conditions',
          asked,
          onTheCard,
        ]);

        expect(run.code, 1);
        expect(const LineSplitter().convert(run.out), [
          startsWith('$asked\taccepted\t'),
          '$onTheCard\trejected\tbannedTerm\tcauses[0].warning_signs[0] '
              'holds the banned term or pattern "influenza"',
        ]);
        expect(run.err, contains('warning signs as well: conditions.'));
      });

      test('a list the file does not have is a usage error, before any file '
          'is checked', () {
        final run = _run(['check', 'en', '--banned=medicine', asked]);

        expect(run.code, 64);
        expect(run.out, isEmpty);
        expect(run.err, contains('medicine'));
        expect(run.err, contains('conditions, conclusions, medicines'));
      });

      test('a banned-terms file that is not there is a usage error', () {
        final run = _run([
          'check',
          'en',
          '--banned=medicines',
          asked,
        ], bannedPath: '${dir.path}/none.yaml');

        expect(run.code, 64);
        expect(run.out, isEmpty);
      });
    });
  });

  group('wrong arguments print the usage and end with 64', () {
    for (final args in [
      <String>[],
      ['help'],
      ['prompt', 'extra'],
      ['check'],
      ['check', 'en'],
      ['check', 'fr', _english],
      ['check', _english],
      ['check', 'en', '--unknown', _english],
      ['check', 'en', '--banned=medicines'],
    ]) {
      test('$args', () {
        final run = _run(args);

        expect(run.code, 64);
        expect(run.out, isEmpty);
        expect(run.err, startsWith('Usage, from app/:'));
      });
    }
  });

  test('the script makes no call: it imports nothing that could', () {
    final source = File('test/gemini/table_probe.dart').readAsStringSync();
    final imports = [
      for (final line in const LineSplitter().convert(source))
        if (line.startsWith('import ')) line,
    ];

    expect(imports, [
      "import 'dart:convert';",
      "import 'dart:io';",
      "import 'package:suwa_maga/core/contracts/common.dart';",
      "import 'package:suwa_maga/core/contracts/content_bundle.dart';",
      "import 'package:suwa_maga/gemini/generated_table.dart';",
      "import 'package:suwa_maga/gemini/generated_table_exception.dart';",
      "import 'package:suwa_maga/gemini/report_reading.dart';",
      "import 'package:suwa_maga/gemini/report_values.dart';",
      "import 'package:suwa_maga/gemini/request_builder.dart';",
      "import 'package:suwa_maga/gemini/table_banned_terms.dart';",
      "import 'package:suwa_maga/gemini/table_request.dart';",
      "import 'package:yaml/yaml.dart';",
    ]);
    // `dart:io` is for files and the two output streams only.
    for (final word in ['HttpClient', 'Socket', 'Process', 'Transport']) {
      expect(source, isNot(contains(word)), reason: word);
    }
  });
}
