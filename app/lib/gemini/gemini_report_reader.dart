import 'dart:async';

import '../core/contracts/content_bundle.dart';
import '../report/report_crop.dart';
import 'gemini_answer_extractor.dart';
import 'report_reading.dart';
import 'report_values.dart';
import 'request_builder.dart';

/// Reads the test results from the framed part of a report photo.
/// Implemented only in `lib/gemini/`; nothing in the app uses it yet (#164).
/// #163 wires it in.
///
/// [read] completes with [ReportValues] that hold at least one usable result
/// or an NS1 result, or with a [ReportReadingException], never with anything
/// else. On the exception the caller asks the patient to type the results,
/// or goes on without them; it shows no dead end (E2).
///
/// The crop is the one the report photo screen handed back: the frame the
/// patient set and then saw the result of. The reader keeps no copy of it
/// and writes it nowhere; the caller drops it when [read] completes.
///
/// The values are what Gemini read, converted and bounded, and nobody has
/// checked them against the paper. The caller shows them to the patient, who
/// can correct them, before anything uses them (C7). The 1990 button never
/// waits on [read] (E1, E3).
abstract interface class ReportReader {
  Future<ReportValues> read(ReportCrop crop);
}

/// The Gemini [ReportReader]: [RequestBuilder.buildReport], one call through
/// the transport, then [reportValuesOf]. One call and never a second: a
/// failed, late, unreadable or rejected reply ends as the typed exception,
/// and the patient types the results instead.
///
/// Why no second try, where a table request has one: a rejected table is
/// most often a few corrupt letters in a long text, which the next reply
/// may not have. A report reply has no text to corrupt, so a rejected one
/// says the image or the schema is the trouble, and the same image would be
/// sent again. No reply has been measured with this prompt and schema, so
/// this is a guess to look at again once one has.
class GeminiReportReader implements ReportReader {
  /// [content] is only what [RequestBuilder] is made with: a report request
  /// reads nothing from it.
  GeminiReportReader({
    required ContentBundle content,
    required this._transport,
    this.timeLimit = defaultTimeLimit,
  }) : _builder = RequestBuilder(content);

  /// How long a reading may take. A guess from two calls: in the first
  /// measurement (8 Dec 2026, #164; the coordinating session's calls) two
  /// made-up reports of about 50 KB took 2.8 and 6.2 seconds from a desk. A
  /// crop from a phone is up to 1600 pixels a side and several times that
  /// size, sent over a mobile connection, so the limit is well above both.
  /// Measure before changing it.
  static const defaultTimeLimit = Duration(seconds: 30);

  final RequestBuilder _builder;
  final GeminiTransport _transport;

  /// After this no reply is waited for. The call is not cancelled when the
  /// limit passes: its reply, if one comes, is dropped unread.
  final Duration timeLimit;

  @override
  Future<ReportValues> read(ReportCrop crop) async {
    final String raw;
    try {
      raw = await _transport
          .send(_builder.buildReport(crop))
          .timeout(timeLimit);
    } on TimeoutException {
      throw ReportReadingException(
        ReportReadingFault.timedOut,
        'No reply within ${timeLimit.inSeconds} seconds',
      );
    } catch (error) {
      // Only the error's type: its message could quote the request.
      throw ReportReadingException(
        ReportReadingFault.callFailed,
        'The call failed: ${error.runtimeType}',
      );
    }
    return reportValuesOf(raw);
  }
}
