/// The `report` command of the probe (`table_probe.dart`, #164), run by
/// hand. It shows what a report request sends for one image. It makes no
/// call to Gemini or anything else: it reads the image it is given, and
/// prints or writes the request.
///
/// From `app/`:
///
///     flutter test test/gemini/report_probe.dart \
///         --dart-define=image=/path/to/made-up-report.jpg \
///         --dart-define=out=/path/to/request.json
///
/// **Why `flutter test` and not `dart run`.** A report request can be built
/// from the app's crop type and nothing else, and the app's crop function is
/// the only thing that makes one. It decodes and draws with `dart:ui`, which
/// the Flutter engine has and `dart run` has not. `flutter test` runs this
/// file in the engine. It is not a test: its name does not end in
/// `_test.dart`, so `flutter test` without a file never runs it, and it
/// checks nothing.
///
/// What it does: reads the image file, makes a crop of the whole image with
/// the app's own crop function, and builds the request with the app's own
/// builder. The body of the call, as `GeminiRequest.toJson` gives it, goes
/// on one line to the file named by `out`, ready to be posted as it is.
/// Without `out` it is printed, between the lines `flutter test` prints
/// itself. One more line names the model and the thinking level the request
/// carries: the model is not in the body, it is part of the address the body
/// is posted to. This script does not post it.
///
/// **A made-up image only.** The frame here is the whole image, because the
/// probe has no patient to set one: everything on the image is in the
/// request, and in the file `out` names. In the app the frame is the
/// patient's, set on the report photo screen, and nothing else makes a crop.
/// Never give this a real person's report.
library;

// The request and the line about it are what this prints.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/gemini/request_builder.dart';
import 'package:suwa_maga/report/report_crop.dart';
import 'package:suwa_maga/report/report_frame.dart';

import 'table_probe.dart' as probe;

/// The image file: a path from `app/`, or a full path.
const image = String.fromEnvironment('image');

/// Where the request goes; printed when not given.
const out = String.fromEnvironment('out');

void main() {
  test('report: the request the app would send for one image', () async {
    if (image.isEmpty) {
      fail(
        'No image given. From app/:\n  ${probe.reportCommandFor('<image.jpg>')} [--dart-define=out=<request.json>]',
      );
    }
    final photo = File(image).readAsBytesSync();
    final crop = await cropReportPhoto(
      photo,
      ReportFrame(left: 0, top: 0, right: 1, bottom: 1),
    );
    final request = probe.requestBuilder().buildReport(crop);
    final body = jsonEncode(request.toJson());

    if (out.isEmpty) {
      print(body);
    } else {
      File(out).writeAsStringSync('$body\n');
    }
    final sent = request.answer as GeminiImage;
    print(
      'Model: ${request.model ?? 'none named'}. '
      'Thinking level: ${request.thinkingLevel}. '
      'The crop is ${crop.width} by ${crop.height} pixels, '
      '${sent.bytes.length} bytes of ${sent.mimeType}. '
      'The body is ${utf8.encode(body).length} bytes as UTF-8'
      '${out.isEmpty ? ', printed above' : ', written to $out'}; the model '
      'goes in the address it is posted to, not in the body.',
    );
  });
}
