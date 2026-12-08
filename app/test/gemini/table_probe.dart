/// A probe for the table request (#160), run by hand. It shows what a table
/// request sends, and it checks recorded replies with the app's own parser.
/// It makes no call to Gemini or anything else: it reads the files it is
/// given and prints.
///
/// From `app/`:
///
///     dart run test/gemini/table_probe.dart prompt
///     dart run test/gemini/table_probe.dart schema
///     dart run test/gemini/table_probe.dart request si mage kakula ridenawa
///     dart run test/gemini/table_probe.dart check si reply.json more.json
///
/// `prompt` prints the system instruction and `schema` the response schema,
/// both taken from the request `RequestBuilder.buildTable` builds, so they
/// are what a table request sends and not a copy. They are the same for
/// every table request: only the context and the patient's words differ.
/// Standard output holds nothing else, so it can be sent to a file and
/// measured; a line with the sizes goes to standard error.
///
/// `request` (#174) prints the whole request the app would send for one
/// patient: the body of the call, as `GeminiRequest.toJson` gives it, on one
/// line and nothing else, so it can be sent to a file and posted as it is.
/// It takes the language the app is in (`en`, `si` or `ta`), then the
/// patient's words for the problem, every argument that follows joined with
/// one space. Two options may stand before the words, each with a value of
/// the contract's enum: `--age-band=` (`under_5`, `5_to_17`, `18_to_64` or
/// `65_plus`; `18_to_64`, an adult, when not given) and `--sex=` (`female`
/// or `male`; `female`, the first value, when not given):
///
///     dart run test/gemini/table_probe.dart request en \
///         --age-band=65_plus --sex=male I have leg pain
///
/// The model is not in the body: it is part of the address the body is
/// posted to. So one line on standard error names the model and the thinking
/// level the request carries. This script does not post it.
///
/// `check` takes the language the replies are written in (`en`, `si` or
/// `ta`), then the files. Each file holds one reply as Gemini returned it:
/// the JSON text of the table. For each it prints one line, the file, then
/// `accepted` with the table's size, or `rejected` with the fault and where
/// it is. Only the first fault is found, as in the app. The line never
/// quotes the reply.
///
/// `check` scans with no banned list (D3) unless one is named, because which
/// lists the app passes is still to decide (#161). `--banned=` takes lists
/// of `content/banned-terms.yaml` to scan every text with, and
/// `--banned-on-card=` lists to scan the warning signs with:
///
///     dart run test/gemini/table_probe.dart check en \
///         --banned=medicines,doses --banned-on-card=conditions reply.json
///
/// It ends with 0 when every reply is accepted, 1 when one is rejected or
/// cannot be read, and 64 when the arguments are wrong.
///
/// Two more commands are for the report request (#164), the one that reads
/// test results from the framed part of a report photo:
///
///     dart run test/gemini/table_probe.dart check-report reply.json more.json
///     flutter test test/gemini/report_probe.dart \
///         --dart-define=image=/path/to/made-up-report.jpg \
///         --dart-define=out=/path/to/request.json
///
/// `check-report` takes files that each hold one reply to a report request,
/// as Gemini returned it. For each it prints one line: the file, then
/// `accepted` or `rejected`, then what the app's own parser and conversion
/// make of it. For every test in the reply that is the number and unit as
/// Gemini read them and the standard number and unit the app would use, or
/// `refused` and why; a rejected reply has the fault first. It ends like
/// `check`: 0, 1 or 64. `accepted` means what it means in the app: the
/// reader would return these values.
///
/// `report` cannot run here. A report request is built from the app's crop
/// type and nothing else, the crop function is the only thing that makes
/// one, and it draws with the Flutter engine, which `dart run` does not
/// have. So the command is the second line above: `report_probe.dart`, run
/// by `flutter test`, which has the engine. Given an image, `report` here
/// prints that line for it and ends with 69.
library;

import 'dart:convert';
import 'dart:io';

import 'package:suwa_maga/core/contracts/common.dart';
import 'package:suwa_maga/core/contracts/content_bundle.dart';
import 'package:suwa_maga/gemini/generated_table.dart';
import 'package:suwa_maga/gemini/generated_table_exception.dart';
import 'package:suwa_maga/gemini/report_reading.dart';
import 'package:suwa_maga/gemini/report_values.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/gemini/table_banned_terms.dart';
import 'package:suwa_maga/gemini/table_request.dart';
import 'package:yaml/yaml.dart';

/// The reviewed lists, relative to `app/`, where this runs.
const bannedTermsPath = '../content/banned-terms.yaml';

/// The patient `request` writes for when no option says otherwise: an adult,
/// and the first value of [Sex].
const defaultAgeBand = AgeBand.age18To64;
final defaultSex = Sex.values.first;

final usage =
    '''
Usage, from app/:
  dart run test/gemini/table_probe.dart prompt
  dart run test/gemini/table_probe.dart schema
  dart run test/gemini/table_probe.dart request <en|si|ta> [--age-band=<band>] [--sex=<sex>] <the patient's words>...
  dart run test/gemini/table_probe.dart check <en|si|ta> [--banned=<lists>] [--banned-on-card=<lists>] <reply.json>...
  dart run test/gemini/table_probe.dart check-report <reply.json>...
  ${reportCommandFor('<image.jpg>')} [--dart-define=out=<request.json>]

request prints the whole request the app would send for that patient, and
sends nothing. Its two options stand before the patient's words.
<band> is one of ${AgeBand.values.map((b) => b.json).join(', ')}; ${defaultAgeBand.json} when not given.
<sex> is one of ${Sex.values.map((s) => s.json).join(', ')}; ${defaultSex.json} when not given.
<lists> names lists of content/banned-terms.yaml, with commas between them.
check-report prints what the app makes of each saved reply to a report
request: the standard values, or the fault.
The last line is the report command: it prints the report request the app
would send for that image, and sends nothing. It is run by flutter test, not
dart run, because the app's crop function needs the Flutter engine. Use a
made-up image only.''';

/// The `report` command for [image], as it has to be typed from `app/`:
/// `report_probe.dart` has it. With [out], the request goes to that file.
String reportCommandFor(String image, {String? out}) =>
    'flutter test test/gemini/report_probe.dart --dart-define=image=$image'
    '${out == null ? '' : ' --dart-define=out=$out'}';

/// The builder the app uses, over a bundle with nothing in it: neither a
/// table request nor a report request reads anything from the bundle.
RequestBuilder requestBuilder() => RequestBuilder(_noContent);

/// A bundle with nothing in it. A table request reads nothing from the
/// bundle; the builder only needs one to exist.
const _noContent = ContentBundle(
  contentVersion: 'none',
  redFlags: RedFlags(reviewedBy: 'none', rules: []),
  presentations: [],
  notCovered: NotCoveredContent(
    reviewedBy: 'none',
    band: UrgencyBand.seeDoctorSoon,
    service: 'none',
    warningSigns: [],
  ),
);

/// A table request, from the builder the app uses. For `prompt` and `schema`
/// [problem] is sample text, which is in neither of the two parts they
/// print; for `request` it is the patient's words.
GeminiRequest tableRequest({
  AppLanguage language = AppLanguage.en,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
  String problem = 'leg pain',
}) => requestBuilder().buildTable(
  TableRequest(
    problem: problem,
    language: language,
    ageBand: ageBand,
    sex: sex,
  ),
);

/// The system instruction of a table request, as it is sent.
String systemInstruction() => tableRequest().systemInstruction;

/// The response schema of a table request: the JSON sent as
/// `responseJsonSchema`, indented so it can be read. The request itself
/// carries it without the line breaks and spaces.
String responseSchema() =>
    const JsonEncoder.withIndent('  ').convert(tableRequest().responseSchema);

/// The lists of the banned-terms file at [path] named in [names], as one
/// list to scan with. Throws [ArgumentError] for a name the file does not
/// have.
TableBannedTerms bannedLists(
  Iterable<String> names, {
  String path = bannedTermsPath,
}) {
  final yaml = jsonDecode(
    jsonEncode(loadYaml(File(path).readAsStringSync())),
  ) as Map<String, Object?>;
  final terms = <String>[];
  final patterns = <String>[];
  for (final name in names) {
    final list = yaml[name];
    if (list is! Map<String, Object?>) {
      throw ArgumentError.value(
        name,
        'names',
        'Not a list of $path, which has ${yaml.keys.join(', ')}',
      );
    }
    terms.addAll([...?(list['terms'] as List<Object?>?)].cast<String>());
    patterns.addAll([...?(list['patterns'] as List<Object?>?)].cast<String>());
  }
  return TableBannedTerms(terms: terms, patterns: patterns);
}

/// What the app's parser makes of [raw], one reply: `accepted` and the
/// table's size, or `rejected`, the fault and its place, with tabs between.
/// The second value is whether it was accepted.
(String, bool) verdict(
  String raw, {
  required AppLanguage language,
  TableBannedTerms? banned,
  TableBannedTerms? bannedOnCard,
}) {
  try {
    final table = parseGeneratedTable(
      raw,
      language: language,
      banned: banned ?? TableBannedTerms(),
      bannedOnCard: bannedOnCard,
    );
    final size =
        '${table.causes.length} causes, ${table.questions.length} questions, '
        '${table.evidence.length} evidence rows';
    return ('accepted\t$size', true);
  } on GeneratedTableException catch (e) {
    return ('rejected\t${e.fault.name}\t${e.message}', false);
  }
}

/// Runs the script with [args], writing what it prints to [out] and
/// everything else to [err]. Returns the exit code.
int run(
  List<String> args, {
  required StringSink out,
  required StringSink err,
  String bannedPath = bannedTermsPath,
}) {
  switch (args) {
    case ['prompt']:
      final text = systemInstruction();
      out.write(text);
      err.writeln(
        '${text.endsWith('\n') ? '' : '\n'}'
        'System instruction: ${text.runes.length} code points, '
        '${utf8.encode(text).length} bytes as UTF-8.',
      );
      return 0;
    case ['schema']:
      out.writeln(responseSchema());
      final sent = jsonEncode(tableRequest().responseSchema);
      err.writeln(
        'Response schema: ${utf8.encode(sent).length} bytes as it is sent, '
        'without the line breaks and spaces.',
      );
      return 0;
    case ['request', final code, ...final rest]
        when AppLanguage.values.any((l) => l.code == code):
      return _request(AppLanguage.fromCode(code), rest, out: out, err: err);
    case ['check', final code, ...final rest]
        when AppLanguage.values.any((l) => l.code == code):
      return _check(
        AppLanguage.fromCode(code),
        rest,
        out: out,
        err: err,
        bannedPath: bannedPath,
      );
    case ['check-report', ...final files]
        when files.isNotEmpty && !files.any((file) => file.startsWith('--')):
      return _checkReport(files, out: out);
    case ['report', final image] when !image.startsWith('--'):
      final path = File(image).absolute.path;
      err.writeln(
        'report makes the crop with the app\'s own crop function, which '
        'needs the Flutter engine, and dart run has none. From app/, run:\n'
        '  ${reportCommandFor(path, out: '$path.request.json')}',
      );
      return 69;
    default:
      err.writeln(usage);
      return 64;
  }
}

/// What the app makes of [raw], one reply to a report request: `accepted` or
/// `rejected`, then for a rejected reply the fault, then what was read, with
/// tabs between. The second value is whether it was accepted, which is
/// whether the app's reader would return values for it.
///
/// What was read is one entry for each test in the reply: the number and
/// unit as Gemini gave them, then `=` and the standard number and unit, or
/// `refused` and why; and the NS1 result last. A reply the parser rejects
/// has the parser's message there instead, which never quotes the reply.
(String, bool) reportVerdict(String raw) {
  final ReportReading reading;
  try {
    reading = parseReportReading(raw);
  } on ReportReadingException catch (e) {
    return ('rejected\t${e.fault.name}\t${e.message}', false);
  }
  final values = reading.standard();
  final read = [
    for (final MapEntry(key: test, value: asRead)
        in reading.measurements.entries)
      '${test.json} ${asRead.value} ${asRead.unit.symbol} '
          '${switch (values.of(test)) {
            final value? => '= ${value.written} ${value.unit.symbol}',
            null => 'refused ${values.refused[test]!.name}',
          }}',
    '${DengueNs1.test} ${reading.ns1?.json ?? DengueNs1.absent}',
  ].join('; ');
  try {
    // The app's own verdict, not one worked out again here.
    reportValuesOf(raw);
  } on ReportReadingException catch (e) {
    return ('rejected\t${e.fault.name}\t$read', false);
  }
  return ('accepted\t$read', true);
}

/// `check-report`: one line on [out] for each file, as [reportVerdict] gives
/// it. Returns 0 when every reply is accepted, and 1 otherwise.
int _checkReport(List<String> files, {required StringSink out}) {
  var allAccepted = true;
  for (final file in files) {
    final String raw;
    try {
      raw = File(file).readAsStringSync();
    } on FileSystemException {
      out.writeln('$file\tnot read');
      allAccepted = false;
      continue;
    }
    final (line, accepted) = reportVerdict(raw);
    out.writeln('$file\t$line');
    allAccepted = allAccepted && accepted;
  }
  return allAccepted ? 0 : 1;
}

/// `request`: on [out] the body of the call for one patient, as the builder
/// the app uses makes it, and on [err] one line with the model and the
/// thinking level that request carries. Nothing is sent anywhere.
///
/// [args] is what follows the language: the options, then the patient's
/// words. Everything from the first argument that is not an option is the
/// patient's words, so a word in them may start with two hyphens.
int _request(
  AppLanguage language,
  List<String> args, {
  required StringSink out,
  required StringSink err,
}) {
  const ageBandOption = '--age-band=';
  const sexOption = '--sex=';
  var ageBand = defaultAgeBand;
  var sex = defaultSex;
  var words = 0;
  try {
    for (; words < args.length && args[words].startsWith('--'); words++) {
      final arg = args[words];
      if (arg.startsWith(ageBandOption)) {
        ageBand = AgeBand.fromJson(arg.substring(ageBandOption.length));
      } else if (arg.startsWith(sexOption)) {
        sex = Sex.fromJson(arg.substring(sexOption.length));
      } else {
        err.writeln(usage);
        return 64;
      }
    }
  } on FormatException {
    // Not a value of the contract's enum.
    err.writeln(usage);
    return 64;
  }
  final problem = args.skip(words).join(' ');
  if (problem.trim().isEmpty) {
    err.writeln(usage);
    return 64;
  }

  final request = tableRequest(
    language: language,
    ageBand: ageBand,
    sex: sex,
    problem: problem,
  );
  final body = jsonEncode(request.toJson());
  out.writeln(body);
  err.writeln(
    'Model: ${request.model ?? 'none named'}. '
    'Thinking level: ${request.thinkingLevel}. '
    'The body above is ${utf8.encode(body).length} bytes as UTF-8; the model '
    'goes in the address it is posted to, not in the body.',
  );
  return 0;
}

int _check(
  AppLanguage language,
  List<String> args, {
  required StringSink out,
  required StringSink err,
  required String bannedPath,
}) {
  const everyText = '--banned=';
  const onCard = '--banned-on-card=';
  final lists = {everyText: <String>[], onCard: <String>[]};
  final files = <String>[];
  for (final arg in args) {
    final option = lists.keys.where(arg.startsWith).firstOrNull;
    if (option != null) {
      lists[option]!.addAll(
        arg.substring(option.length).split(',').where((n) => n.isNotEmpty),
      );
    } else if (arg.startsWith('--')) {
      err.writeln(usage);
      return 64;
    } else {
      files.add(arg);
    }
  }
  if (files.isEmpty) {
    err.writeln(usage);
    return 64;
  }

  final TableBannedTerms? banned;
  final TableBannedTerms? bannedOnCard;
  try {
    banned = _lists(lists[everyText]!, bannedPath);
    bannedOnCard = _lists(lists[onCard]!, bannedPath);
  } on ArgumentError catch (e) {
    err.writeln('${e.message}: ${e.invalidValue}');
    return 64;
  } on FileSystemException {
    err.writeln('Cannot read $bannedPath. Run this from app/.');
    return 64;
  }
  err.writeln(
    'Language: ${language.code}. '
    'Banned lists on every text: ${_named(lists[everyText]!)}; '
    'on the warning signs as well: ${_named(lists[onCard]!)}.',
  );

  var allAccepted = true;
  for (final file in files) {
    final String raw;
    try {
      raw = File(file).readAsStringSync();
    } on FileSystemException {
      out.writeln('$file\tnot read');
      allAccepted = false;
      continue;
    }
    final (line, accepted) = verdict(
      raw,
      language: language,
      banned: banned,
      bannedOnCard: bannedOnCard,
    );
    out.writeln('$file\t$line');
    allAccepted = allAccepted && accepted;
  }
  return allAccepted ? 0 : 1;
}

TableBannedTerms? _lists(List<String> names, String path) =>
    names.isEmpty ? null : bannedLists(names, path: path);

String _named(List<String> names) => names.isEmpty ? 'none' : names.join(', ');

void main(List<String> args) {
  exitCode = run(args, out: stdout, err: stderr);
}
