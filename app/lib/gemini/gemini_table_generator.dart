import 'dart:async';

import '../core/contracts/common.dart';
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

/// The Gemini [TableGenerator]: [RequestBuilder.buildTable], a call through
/// the transport, then [parseGeneratedTable]; and when that check rejects the
/// reply, the same request once more. At most two calls for a table, inside
/// one [timeLimit].
///
/// **Why a second try.** Until #174 this made one call and never another,
/// because every call is paid and a second table for the same words could
/// differ from the first. The first measurement (8 Dec 2026, #161; the
/// coordinating session's calls) showed what that costs: at the model and
/// level `main` then sent, 11 of 15 Sinhala replies were rejected, each for a
/// few corrupt letters, letters of another script in place of the first
/// letters of a Sinhala word. One such word rejects a table whole, as it
/// must, and the next reply to the same request is other text that may have
/// none. So a rejected reply is asked for once more. Both reasons still
/// bound it: one more call and never a third, and the second table is used
/// only if it passes every check, as the first had to. At the model and
/// level a table request now names (`gemini_model.dart`) 9 of 9 Sinhala
/// replies passed at the first call, so the second should be rare. No second
/// try has been measured.
///
/// **When there is none.** After `covered: false`, which is Gemini's answer
/// and not a fault in its reply: asking again would be asking until it says
/// yes. After a failed call (network, App Check, quota) or a late one. After
/// an empty reply, which the app's transport reports as a failed call. And
/// for a blank problem, where no call is made at all.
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

  /// How long a table may take, the second try included. The flow gives an
  /// extraction 20 seconds; a table is a far longer reply, from a model that
  /// thinks before it writes, so this is longer.
  ///
  /// It is no longer a guess. Measured on 8 Dec 2026 (#161; the coordinating
  /// session's calls, not an agent's): at the model and level a table request
  /// names, nine Sinhala trees took 12.4 seconds at the median and 35.6 at
  /// the most. At the model and level of an extraction, which `main` sent
  /// until #174, 45 replies took 3.6 seconds at the median and 6.2 at the
  /// most. So most trees come well inside this limit, and the slowest one
  /// measured would not have: a tree that slow ends as `timedOut`, and the
  /// caller falls back as it does for any other fault. At about 12 seconds a
  /// tree, a second try has time to answer only when the first reply came
  /// early.
  ///
  /// Nine calls in one language, with the prompt as it was before #174, is a
  /// small sample: measure again before changing this.
  static const defaultTimeLimit = Duration(seconds: 30);

  /// The faults no second try is made for; every other fault is a check of
  /// [parseGeneratedTable] rejecting the reply.
  static const _noSecondTry = {
    GeneratedTableFault.blankProblem,
    GeneratedTableFault.callFailed,
    GeneratedTableFault.timedOut,
    GeneratedTableFault.emptyReply,
    GeneratedTableFault.notCovered,
  };

  final RequestBuilder _builder;
  final GeminiTransport _transport;
  final TableBannedTerms _banned;
  final TableBannedTerms? _bannedOnCard;

  /// After this no table is waited for: the one limit covers both tries, so
  /// the second gets only the time the first left. A call is not cancelled
  /// when the limit passes: its reply, if one comes, is dropped unread.
  final Duration timeLimit;

  @override
  Future<GeneratedTable> generate(TableRequest request) async {
    // Throws before any call when the problem text is blank.
    final built = _builder.buildTable(request);
    final clock = Stopwatch()..start();
    try {
      return _checked(await _reply(built, within: timeLimit), request.language);
    } on GeneratedTableException catch (first) {
      if (_noSecondTry.contains(first.fault)) rethrow;
      final left = timeLimit - clock.elapsed;
      if (left <= Duration.zero) rethrow;
      // The same request, not one built again: the same bytes go out. Its
      // outcome is the outcome, a table or its own fault.
      return _checked(
        await _reply(built, within: left, rejected: first.fault),
        request.language,
      );
    }
  }

  /// One call. [rejected] is the fault of the first reply when this is the
  /// second try, and only words the message.
  Future<String> _reply(
    GeminiRequest built, {
    required Duration within,
    GeneratedTableFault? rejected,
  }) async {
    try {
      return await _transport.send(built).timeout(within);
    } on TimeoutException {
      throw GeneratedTableException(
        GeneratedTableFault.timedOut,
        rejected == null
            ? 'No reply within ${timeLimit.inSeconds} seconds'
            : 'The first reply was rejected (${rejected.name}), and the '
                  'second did not come within what was left of '
                  '${timeLimit.inSeconds} seconds',
      );
    } catch (error) {
      // Only the error's type: its message may hold the patient's words.
      throw GeneratedTableException(
        GeneratedTableFault.callFailed,
        'The call failed: ${error.runtimeType}',
      );
    }
  }

  GeneratedTable _checked(String raw, AppLanguage language) =>
      parseGeneratedTable(
        raw,
        language: language,
        banned: _banned,
        bannedOnCard: _bannedOnCard,
      );
}
