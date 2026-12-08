/// A differential table written by Gemini for one problem, and the checks
/// that decide whether it may be used at all.
///
/// Nothing here is wired in: no screen, flow or provider uses it (#160). The
/// wiring, and the requirement changes it needs, are #161.
library;

import 'dart:convert';

import '../core/contracts/common.dart';
import '../engine/redflags/normalize.dart';
import 'generated_table_exception.dart';
import 'generated_table_limits.dart';
import 'table_banned_terms.dart';
import 'table_script.dart';

/// A table that passed every check in [parseGeneratedTable], which is the
/// only thing that makes one: there is no public constructor, so an unchecked
/// table cannot be handed to `generatedPresentation`.
///
/// It is in one language, [language], and holds what Gemini wrote, word for
/// word, but for the spaces at the ends of a text. Nobody has reviewed it: no
/// clinician and no translator.
final class GeneratedTable {
  GeneratedTable._({
    required this.language,
    required List<GeneratedCause> causes,
    required List<GeneratedQuestion> questions,
    required List<GeneratedEvidence> evidence,
  }) : causes = List.unmodifiable(causes),
       questions = List.unmodifiable(questions),
       evidence = List.unmodifiable(evidence);

  /// The language every text in the table is written in.
  final AppLanguage language;
  final List<GeneratedCause> causes;
  final List<GeneratedQuestion> questions;
  final List<GeneratedEvidence> evidence;
}

final class GeneratedCause {
  GeneratedCause._({
    required this.id,
    required this.label,
    required this.band,
    required this.mustNotMiss,
    required List<String> warningSigns,
  }) : warningSigns = List.unmodifiable(warningSigns);

  /// As Gemini wrote it; `generatedPresentation` adds the prefix.
  final String id;
  final String label;

  /// The band Gemini gave. `generatedPresentation` never uses one less urgent
  /// than its floor, whatever this says.
  final UrgencyBand band;
  final bool mustNotMiss;
  final List<String> warningSigns;
}

final class GeneratedQuestion {
  GeneratedQuestion._({
    required this.id,
    required this.text,
    required this.label,
    required List<GeneratedAnswer> answers,
  }) : answers = List.unmodifiable(answers);

  final String id;

  /// The question as asked.
  final String text;

  /// The short form for the check screen. [text] itself when the reply gave
  /// none: then it may run to [GeneratedTableLimits.maxQuestionText] code
  /// points, four times [GeneratedTableLimits.maxQuestionLabel], so the
  /// check screen has to wrap it (#161).
  final String label;
  final List<GeneratedAnswer> answers;
}

final class GeneratedAnswer {
  GeneratedAnswer._({required this.id, required this.label});

  /// Unique within its question only.
  final String id;
  final String label;
}

/// When [answerId] is given to [questionId], the [supports] causes gain a
/// point and the [rulesOut] causes are dropped.
final class GeneratedEvidence {
  GeneratedEvidence._({
    required this.questionId,
    required this.answerId,
    required List<String> supports,
    required List<String> rulesOut,
  }) : supports = List.unmodifiable(supports),
       rulesOut = List.unmodifiable(rulesOut);

  final String questionId;
  final String answerId;
  final List<String> supports;
  final List<String> rulesOut;
}

/// Reads Gemini's reply into a [GeneratedTable], or throws a
/// [GeneratedTableException] naming the first thing wrong. Plain Dart: no
/// model, network, clock or randomness, so the same reply always gives the
/// same result.
///
/// A table that fails any check is rejected whole. Nothing is repaired or
/// dropped to make it pass: a table wrong in one place is not trusted in the
/// others. The parser makes one change to a reply and no other: the spaces
/// at the start and end of a text are taken off, so a button does not show
/// them.
///
/// The checks:
///
/// 1. **Shape.** The reply is a JSON object with the schema's keys and no
///    others, each value of the right type, each band one of the four. One
///    key may be absent: a question's short `label`, for which the question's
///    own text then stands in (the two recorded replies predate it, and the
///    text is words the patient has already read). `covered: false` is
///    [GeneratedTableFault.notCovered], whatever its three lists hold. The
///    reply's own keys are checked before `covered` is read, so beside a key
///    the schema does not have it is [GeneratedTableFault.malformed].
/// 2. **Limits** on causes, questions, answers, warning signs and evidence
///    rows: [GeneratedTableLimits].
/// 3. **Ids.** Lower-case letters, digits and underscores, starting with a
///    letter, at most [GeneratedTableLimits.maxIdLength]. No two causes share
///    one, nor two questions, nor two answers of one question. Every evidence
///    row names a question in the table, one of that question's answers, and
///    causes in the table, each cause once in a list. There is at most one
///    row for a question and answer, and it does not both support and rule
///    out one cause.
/// 4. **Every text** (cause label, warning sign, question, short label, answer
///    label), in this order:
///    - not empty; one line, with no control character; within its length
///      limit, counted without the spaces at its ends;
///    - no markup: no angle bracket, asterisk, backtick, hash, square or
///      curly bracket, vertical bar, backslash, tilde, caret, underscore or
///      equals sign, and no HTML entity;
///    - no link: no `http://`, `https://`, `ftp://`, `www.` or `mailto:`, and
///      nothing shaped like a web address (letters or digits, a dot, two or
///      more letters). This also rejects a sentence with no space after its
///      full stop, which is the safe side;
///    - no more than [GeneratedTableLimits.maxDigitsInARow] digits in a row,
///      a space or hyphen between two digits counted in the row, so no phone
///      number;
///    - no number with a dose unit, abbreviated or written out, such as
///      "500mg", "2 tablets", "5 millilitres" or "3 cups";
///    - only characters of [language]'s script, digits, spaces and common
///      punctuation, and in Sinhala and Tamil only well-formed letters and
///      signs: [scriptFault] has the rule. A letter of any other script, an
///      emoji or an invisible character rejects the table, and so does a
///      Latin letter in Sinhala or Tamil text unless it is part of an
///      abbreviation of [GeneratedTableLimits.minAbbreviation] to
///      [GeneratedTableLimits.maxAbbreviation] capital letters or digits;
///    - something to read: a letter of the language or a digit, so not
///      punctuation alone or invisible characters alone
///      ([GeneratedTableFault.emptyText]);
///    - no term or pattern of [banned] (D3).
///    A warning sign is card text, so it is also scanned with
///    [bannedOnCard].
/// 5. **Nothing twice.** No two causes with one label, no two questions with
///    one text, no two answers of a question with one label and no warning
///    sign twice in a cause, each compared as [normalizeForMatching] folds
///    it. Two buttons a patient cannot tell apart may differ in what they
///    rule out, and the possible-causes line needs different names (D9).
///
/// What the checks do not do: they cannot tell whether the words are true,
/// well chosen or well translated, whether a band is right, or whether an
/// evidence row is sound. `generatedPresentation` bounds what a wrong row can
/// do with its floor; nothing here bounds wrong words.
GeneratedTable parseGeneratedTable(
  String raw, {
  required AppLanguage language,
  required TableBannedTerms banned,
  TableBannedTerms? bannedOnCard,
}) {
  if (raw.trim().isEmpty) {
    throw const GeneratedTableException(
      GeneratedTableFault.emptyReply,
      'The reply holds no text',
    );
  }
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    // The raw text may echo the patient's words: never put it in the error.
    throw const GeneratedTableException(
      GeneratedTableFault.malformed,
      'The reply is not JSON',
    );
  }
  return _Parser(language, banned, bannedOnCard).table(json);
}

typedef _Limits = GeneratedTableLimits;

class _Parser {
  _Parser(this.language, this.banned, this.bannedOnCard);

  final AppLanguage language;
  final TableBannedTerms banned;
  final TableBannedTerms? bannedOnCard;

  GeneratedTable table(Object? json) {
    final root = _object(
      json,
      'the reply',
      required: const {'covered'},
      optional: const {'causes', 'questions', 'evidence'},
    );
    final covered = switch (root['covered']) {
      final bool value => value,
      _ => throw _fail(
        GeneratedTableFault.malformed,
        '"covered" is not true or false',
      ),
    };
    if (!covered) {
      throw const GeneratedTableException(
        GeneratedTableFault.notCovered,
        'Gemini answered that it cannot write a table for this',
      );
    }

    final causes = [
      for (final (i, item) in _list(
        root,
        'causes',
        'causes',
        min: _Limits.minCauses,
        max: _Limits.maxCauses,
      ).indexed)
        _cause(item, 'causes[$i]'),
    ];
    _unique([for (final c in causes) c.id], 'causes');
    _distinct([for (final c in causes) c.label], (i) => 'causes[$i].label');

    final questions = [
      for (final (i, item) in _list(
        root,
        'questions',
        'questions',
        min: _Limits.minQuestions,
        max: _Limits.maxQuestions,
      ).indexed)
        _question(item, 'questions[$i]'),
    ];
    _unique([for (final q in questions) q.id], 'questions');
    _distinct([for (final q in questions) q.text], (i) => 'questions[$i].text');

    final causeIds = {for (final c in causes) c.id};
    final answerIds = {
      for (final q in questions) q.id: {for (final a in q.answers) a.id},
    };
    final answered = <(String, String)>{};
    final evidence = [
      for (final (i, item) in _list(
        root,
        'evidence',
        'evidence',
        min: _Limits.minEvidenceRows,
        max: _Limits.maxEvidenceRows,
      ).indexed)
        _evidence(item, 'evidence[$i]', causeIds, answerIds, answered),
    ];

    return GeneratedTable._(
      language: language,
      causes: causes,
      questions: questions,
      evidence: evidence,
    );
  }

  GeneratedCause _cause(Object? json, String where) {
    final cause = _object(
      json,
      where,
      required: const {'id', 'label', 'band', 'must_not_miss', 'warning_signs'},
    );
    final id = _id(cause['id'], '$where.id');
    final label = _text(
      cause['label'],
      '$where.label',
      max: _Limits.maxCauseLabel,
    );
    final band = _band(cause['band'], '$where.band');
    final mustNotMiss = switch (cause['must_not_miss']) {
      final bool value => value,
      _ => throw _fail(
        GeneratedTableFault.malformed,
        '$where.must_not_miss is not true or false',
      ),
    };
    final warningSigns = [
      for (final (i, sign) in _list(
        cause,
        'warning_signs',
        '$where.warning_signs',
        min: _Limits.minWarningSigns,
        max: _Limits.maxWarningSigns,
      ).indexed)
        _text(
          sign,
          '$where.warning_signs[$i]',
          max: _Limits.maxWarningSign,
          card: true,
        ),
    ];
    _distinct(warningSigns, (i) => '$where.warning_signs[$i]');
    return GeneratedCause._(
      id: id,
      label: label,
      band: band,
      mustNotMiss: mustNotMiss,
      warningSigns: warningSigns,
    );
  }

  GeneratedQuestion _question(Object? json, String where) {
    final question = _object(
      json,
      where,
      required: const {'id', 'text', 'answers'},
      optional: const {'label'},
    );
    final id = _id(question['id'], '$where.id');
    final text = _text(
      question['text'],
      '$where.text',
      max: _Limits.maxQuestionText,
    );
    final answers = [
      for (final (i, item) in _list(
        question,
        'answers',
        '$where.answers',
        min: _Limits.minAnswers,
        max: _Limits.maxAnswers,
      ).indexed)
        _answer(item, '$where.answers[$i]'),
    ];
    _unique([for (final a in answers) a.id], '$where.answers');
    _distinct([
      for (final a in answers) a.label,
    ], (i) => '$where.answers[$i].label');
    return GeneratedQuestion._(
      id: id,
      text: text,
      // A reply without the short label: the question itself stands in.
      label: question.containsKey('label')
          ? _text(
              question['label'],
              '$where.label',
              max: _Limits.maxQuestionLabel,
            )
          : text,
      answers: answers,
    );
  }

  GeneratedAnswer _answer(Object? json, String where) {
    final answer = _object(json, where, required: const {'id', 'label'});
    return GeneratedAnswer._(
      id: _id(answer['id'], '$where.id'),
      label: _text(
        answer['label'],
        '$where.label',
        max: _Limits.maxAnswerLabel,
      ),
    );
  }

  GeneratedEvidence _evidence(
    Object? json,
    String where,
    Set<String> causeIds,
    Map<String, Set<String>> answerIds,
    Set<(String, String)> answered,
  ) {
    final row = _object(
      json,
      where,
      required: const {'question', 'answer', 'supports', 'rules_out'},
    );
    final question = _reference(row['question'], '$where.question');
    final answers = answerIds[question];
    if (answers == null) {
      throw _fail(
        GeneratedTableFault.unknownReference,
        '$where.question is not a question in the table',
      );
    }
    final answer = _reference(row['answer'], '$where.answer');
    if (!answers.contains(answer)) {
      throw _fail(
        GeneratedTableFault.unknownReference,
        '$where.answer is not an answer of its question',
      );
    }
    // The engine reads every row for an answer, so two rows could together
    // support and rule out one cause where no single row may.
    if (!answered.add((question, answer))) {
      throw _fail(
        GeneratedTableFault.duplicateEvidence,
        '$where is a second row for one question and answer',
      );
    }

    List<String> causes(String key) {
      // No lower limit: a row may only support, or only rule out.
      final ids = [
        for (final (i, item) in _list(
          row,
          key,
          '$where.$key',
          min: 0,
          max: causeIds.length,
        ).indexed)
          _reference(item, '$where.$key[$i]'),
      ];
      final seen = <String>{};
      for (final (i, id) in ids.indexed) {
        if (!causeIds.contains(id)) {
          throw _fail(
            GeneratedTableFault.unknownReference,
            '$where.$key[$i] is not a cause in the table',
          );
        }
        if (!seen.add(id)) {
          throw _fail(
            GeneratedTableFault.duplicateEvidence,
            '$where.$key[$i] names a cause the list already has',
          );
        }
      }
      return ids;
    }

    final supports = causes('supports');
    final rulesOut = causes('rules_out');
    if (supports.any(rulesOut.contains)) {
      throw _fail(
        GeneratedTableFault.contradictoryEvidence,
        '$where both supports and rules out one cause',
      );
    }
    return GeneratedEvidence._(
      questionId: question,
      answerId: answer,
      supports: supports,
      rulesOut: rulesOut,
    );
  }

  /// [json] as an object with every [required] key and none outside
  /// [required] and [optional]. An unknown key is never named: Gemini wrote
  /// it.
  Map<String, Object?> _object(
    Object? json,
    String where, {
    required Set<String> required,
    Set<String> optional = const {},
  }) {
    if (json is! Map<String, Object?>) {
      throw _fail(GeneratedTableFault.malformed, '$where is not an object');
    }
    for (final key in json.keys) {
      if (!required.contains(key) && !optional.contains(key)) {
        throw _fail(
          GeneratedTableFault.malformed,
          '$where has a key the schema does not have',
        );
      }
    }
    for (final key in required) {
      if (!json.containsKey(key)) {
        throw _fail(GeneratedTableFault.malformed, '$where has no "$key"');
      }
    }
    return json;
  }

  List<Object?> _list(
    Map<String, Object?> object,
    String key,
    String where, {
    required int min,
    required int max,
  }) {
    final list = object[key];
    if (list is! List<Object?>) {
      throw _fail(GeneratedTableFault.malformed, '$where is not a list');
    }
    if (list.length < min || list.length > max) {
      throw _fail(
        GeneratedTableFault.outOfLimits,
        '$where has ${list.length} items; the limits are $min to $max',
      );
    }
    return list;
  }

  String _id(Object? json, String where) {
    if (json is! String) {
      throw _fail(GeneratedTableFault.malformed, '$where is not text');
    }
    if (json.length > _Limits.maxIdLength || !_idPattern.hasMatch(json)) {
      throw _fail(
        GeneratedTableFault.badId,
        '$where is not lower-case letters, digits and underscores, starting '
        'with a letter, at most ${_Limits.maxIdLength} long',
      );
    }
    return json;
  }

  /// An id an evidence row refers to. It only has to be one the table
  /// defines, which the caller checks.
  String _reference(Object? json, String where) => json is String
      ? json
      : throw _fail(GeneratedTableFault.malformed, '$where is not text');

  void _unique(List<String> ids, String where) {
    final seen = <String>{};
    for (final (i, id) in ids.indexed) {
      if (!seen.add(id)) {
        throw _fail(
          GeneratedTableFault.duplicateId,
          '$where[$i].id repeats an earlier id',
        );
      }
    }
  }

  /// No two of [texts] read the same. They are compared as the red-flag
  /// matcher folds text, so case, accents, punctuation and spacing do not
  /// make two buttons, two questions or two causes different.
  void _distinct(List<String> texts, String Function(int i) where) {
    final seen = <String>{};
    for (final (i, text) in texts.indexed) {
      if (!seen.add(normalizeForMatching(text))) {
        throw _fail(
          GeneratedTableFault.duplicateText,
          '${where(i)} reads the same as an earlier one',
        );
      }
    }
  }

  UrgencyBand _band(Object? json, String where) {
    for (final band in UrgencyBand.values) {
      if (band.json == json) return band;
    }
    throw _fail(
      GeneratedTableFault.malformed,
      '$where is not one of the four bands',
    );
  }

  /// One text a patient could read, without the spaces at its ends. [card]
  /// for a warning sign, which is card text (D3).
  String _text(
    Object? json,
    String where, {
    required int max,
    bool card = false,
  }) {
    if (json is! String) {
      throw _fail(GeneratedTableFault.malformed, '$where is not text');
    }
    if (json.trim().isEmpty) {
      throw _fail(GeneratedTableFault.emptyText, '$where is empty');
    }
    if (_control.hasMatch(json)) {
      throw _fail(
        GeneratedTableFault.multilineText,
        '$where holds a line break or another control character',
      );
    }
    // The one change the parser makes to a reply. Only the space character:
    // a line break was rejected above, and any other kind of space fails the
    // script check below.
    final text = _withoutOuterSpaces(json);
    final length = text.runes.length;
    if (length > max) {
      throw _fail(
        GeneratedTableFault.textTooLong,
        '$where has $length characters; the limit is $max',
      );
    }
    if (_markup.hasMatch(text)) {
      throw _fail(GeneratedTableFault.markup, '$where holds markup');
    }
    if (_link.hasMatch(text)) {
      throw _fail(
        GeneratedTableFault.link,
        '$where holds something shaped like a web address',
      );
    }
    if (_longNumber.hasMatch(text)) {
      throw _fail(
        GeneratedTableFault.longNumber,
        '$where holds more than ${_Limits.maxDigitsInARow} digits in a row',
      );
    }
    if (_dose.hasMatch(text)) {
      throw _fail(
        GeneratedTableFault.dose,
        '$where holds a number with a dose unit',
      );
    }
    final script = scriptFault(text, language);
    if (script != null) {
      throw _fail(GeneratedTableFault.wrongScript, '$where $script');
    }
    if (!hasSomethingToRead(text, language)) {
      throw _fail(
        GeneratedTableFault.emptyText,
        '$where holds no letter and no digit',
      );
    }
    final term = banned.find(text) ?? (card ? bannedOnCard?.find(text) : null);
    if (term != null) {
      throw _fail(
        GeneratedTableFault.bannedTerm,
        '$where holds the banned term or pattern "$term"',
      );
    }
    return text;
  }

  GeneratedTableException _fail(GeneratedTableFault fault, String message) =>
      GeneratedTableException(fault, message);
}

final _idPattern = RegExp(r'^[a-z][a-z0-9_]*$');

/// [text] without the space characters (U+0020) at its start and end.
String _withoutOuterSpaces(String text) {
  var start = 0;
  var end = text.length;
  while (start < end && text.codeUnitAt(start) == 0x20) {
    start++;
  }
  while (end > start && text.codeUnitAt(end - 1) == 0x20) {
    end--;
  }
  return text.substring(start, end);
}

/// C0 and C1 control characters, and the Unicode line and paragraph
/// separators.
final _control = RegExp(r'[\x00-\x1F\x7F-\x9F\u{2028}\u{2029}]', unicode: true);

/// HTML and Markdown characters, and HTML entities.
final _markup = RegExp(
  r'[<>*`#\[\]{}|\\~^_=]|&(?:#\d+|#x[0-9a-f]+|[a-z][a-z0-9]*);',
  caseSensitive: false,
);

final _link = RegExp(
  r'(?:https?|ftp)://|www\.|mailto:|[a-z0-9-]+\.[a-z]{2,}',
  caseSensitive: false,
);

/// More digits in a row than [GeneratedTableLimits.maxDigitsInARow], with a
/// single space, hyphen or en dash between two digits counted in the row: a
/// phone number, which no directory row gave (D5), or a number no table
/// needs. "1990", "38°C" and "100-120" are shorter. The count comes from the
/// limit, which the prompt states too.
final _longNumber = RegExp(
  r'\d(?:[ \-\u{2013}]?\d){'
  '${_Limits.maxDigitsInARow}'
  r',}',
  unicode: true,
);

/// A digit, then a unit a dose is counted in, as a whole word: the
/// abbreviations, the units written out, their plurals and both spellings.
final _dose = RegExp(
  r'\d\s*(?:'
  r'mgs?|mcgs?|µg|milligrams?|micrograms?|grams?|gms?|g|'
  r'mls?|millilit(?:re|er)s?|lit(?:re|er)s?|l|cc|iu|units?|'
  r'tablets?|tabs?|capsules?|caps?|pills?|drops?|puffs?|sachets?|'
  r'teaspoons?|teaspoonfuls?|tsps?|tablespoons?|tablespoonfuls?|tbsps?|'
  r'spoons?|spoonfuls?|cups?|glass(?:es)?|doses?'
  r')\b',
  caseSensitive: false,
);
