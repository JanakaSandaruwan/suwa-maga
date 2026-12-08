import 'dart:async';

import '../core/contracts/content_bundle.dart';
import 'gemini_answer_extractor.dart';
import 'generated_table.dart';
import 'generated_table_exception.dart';
import 'request_builder.dart';
import 'table_banned_terms.dart';
import 'table_request.dart';

/// Writes a differential table for a problem no reviewed table covers.
/// Implemented only in `lib/gemini/`; nothing in the app uses it yet (#160).
///
/// [generate] completes with a checked [GeneratedTable] or with a
/// [GeneratedTableException], never with anything else and never with a
/// partial table. On the exception the caller shows the not-covered card
/// (C10), as it does today.
///
/// The caller runs the red-flag matcher on [TableRequest.problem] before
/// calling this (E3), and the 1990 button never waits on it.
abstract interface class TableGenerator {
  Future<GeneratedTable> generate(TableRequest request);
}

/// The Gemini [TableGenerator]: [RequestBuilder.buildTable], one call through
/// the transport, then [parseGeneratedTable].
///
/// One call for each table, and no retry: every call is paid, and a second
/// table for the same words could differ from the first.
class GeminiTableGenerator implements TableGenerator {
  /// [banned] and [bannedOnCard] are the reviewed lists the reply is scanned
  /// with (D3): see [parseGeneratedTable].
  GeminiTableGenerator({
    required ContentBundle content,
    required this._transport,
    required this._banned,
    this._bannedOnCard,
    this.timeLimit = defaultTimeLimit,
  }) : _builder = RequestBuilder(content);

  /// How long a reply may take. The flow gives an extraction 20 seconds, and
  /// a table is a far longer reply (about 4 kB of JSON in the recorded
  /// English reply, 7 kB in the Sinhala one, against a few ids), so this is
  /// longer. It is a guess: no call had been timed when it was chosen.
  static const defaultTimeLimit = Duration(seconds: 30);

  final RequestBuilder _builder;
  final GeminiTransport _transport;
  final TableBannedTerms _banned;
  final TableBannedTerms? _bannedOnCard;

  /// After this the reply is given up on. The call itself is not cancelled:
  /// its reply, if one comes, is dropped unread.
  final Duration timeLimit;

  @override
  Future<GeneratedTable> generate(TableRequest request) async {
    // Throws before any call when the problem text is blank.
    final built = _builder.buildTable(request);
    final String raw;
    try {
      raw = await _transport.send(built).timeout(timeLimit);
    } on TimeoutException {
      throw GeneratedTableException(
        GeneratedTableFault.timedOut,
        'No reply within ${timeLimit.inSeconds} seconds',
      );
    } catch (error) {
      // Only the error's type: its message may hold the patient's words.
      throw GeneratedTableException(
        GeneratedTableFault.callFailed,
        'The call failed: ${error.runtimeType}',
      );
    }
    return parseGeneratedTable(
      raw,
      language: request.language,
      banned: _banned,
      bannedOnCard: _bannedOnCard,
    );
  }
}
