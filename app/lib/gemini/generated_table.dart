/// A differential table written by Gemini for one problem, and the checks
/// that decide whether it may be used at all.
///
/// Nothing here is wired in: no screen, flow or provider uses it (#160). The
/// wiring, and the requirement changes it needs, are #161.
library;

import 'dart:convert';

import '../core/contracts/common.dart';
import 'generated_table_exception.dart';
import 'generated_table_limits.dart';
import 'table_banned_terms.dart';

/// A table that passed every check in [parseGeneratedTable], which is the
/// only thing that makes one: there is no public constructor, so an unchecked
/// table cannot be handed to `generatedPresentation`.
///
/// It is in one language, [language], and holds what Gemini wrote, word for
/// word. Nobody has reviewed it: no clinician and no translator.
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
  /// none.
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
/// A table that fails any check is rejected whole. Nothing is repaired,
/// trimmed or dropped to make it pass: a table wrong in one place is not
/// trusted in the others.
///
/// The checks, in order:
///
/// 1. **Shape.** The reply is a JSON object with the schema's keys and no
///    others, each value of the right type, each band one of the four. One
///    key may be absent: a question's short `label`, for which the question's
///    own text then stands in (the two recorded replies predate it, and the
///    text is words the patient has already read). `covered: false` is
///    [GeneratedTableFault.notCovered], whatever else the reply holds.
/// 2. **Limits** on causes, questions, answers, warning signs and evidence
///    rows: [GeneratedTableLimits].
/// 3. **Ids.** Lower-case letters, digits and underscores, starting with a
///    letter, at most [GeneratedTableLimits.maxIdLength]. No two causes share
///    one, nor two questions, nor two answers of one question. Every evidence
///    row names a question in the table, one of that question's answers, and
///    causes in the table, and no row both supports and rules out one cause.
/// 4. **Every text** (cause label, warning sign, question, short label, answer
///    label), in this order:
///    - not empty; one line, with no control character; within its length
///      limit;
///    - no markup: no angle bracket, asterisk, backtick, hash, square or
///      curly bracket, vertical bar, backslash, tilde, caret, underscore or
///      equals sign, and no HTML entity;
///    - no link: no `http://`, `https://`, `ftp://`, `www.` or `mailto:`, and
///      nothing shaped like a web address (letters or digits, a dot, two or
///      more letters). This also rejects a sentence with no space after its
///      full stop, which is the safe side;
///    - no number with a dose unit, such as "500mg", "2 tablets", "5 ml";
///    - only characters of [language]'s script, digits, spaces and common
///      punctuation. English: Latin letters. Sinhala and Tamil: the letters
///      and signs of that script (with the zero-width joiners it needs), and
///      up to [GeneratedTableLimits.maxLatinLetters] Latin letters, fewer
///      than the string's own-script letters, because abbreviations such as
///      "ECG" are written in Latin letters here. A letter of any other
///      script, an emoji or an invisible character rejects the table;
///    - no term or pattern of [banned] (D3).
///    A warning sign is card text, so it is also scanned with
///    [bannedOnCard].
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

    final causeIds = {for (final c in causes) c.id};
    final answerIds = {
      for (final q in questions) q.id: {for (final a in q.answers) a.id},
    };
    final evidence = [
      for (final (i, item) in _list(
        root,
        'evidence',
        'evidence',
        min: _Limits.minEvidenceRows,
        max: _Limits.maxEvidenceRows,
      ).indexed)
        _evidence(item, 'evidence[$i]', causeIds, answerIds),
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
    return GeneratedCause._(
      id: _id(cause['id'], '$where.id'),
      label: _text(cause['label'], '$where.label', max: _Limits.maxCauseLabel),
      band: _band(cause['band'], '$where.band'),
      mustNotMiss: switch (cause['must_not_miss']) {
        final bool value => value,
        _ => throw _fail(
          GeneratedTableFault.malformed,
          '$where.must_not_miss is not true or false',
        ),
      },
      warningSigns: [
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
      ],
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
      for (final (i, id) in ids.indexed) {
        if (!causeIds.contains(id)) {
          throw _fail(
            GeneratedTableFault.unknownReference,
            '$where.$key[$i] is not a cause in the table',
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

  UrgencyBand _band(Object? json, String where) {
    for (final band in UrgencyBand.values) {
      if (band.json == json) return band;
    }
    throw _fail(
      GeneratedTableFault.malformed,
      '$where is not one of the four bands',
    );
  }

  /// One text a patient could read. [card] for a warning sign, which is card
  /// text (D3).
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
    final length = json.runes.length;
    if (length > max) {
      throw _fail(
        GeneratedTableFault.textTooLong,
        '$where has $length characters; the limit is $max',
      );
    }
    if (_markup.hasMatch(json)) {
      throw _fail(GeneratedTableFault.markup, '$where holds markup');
    }
    if (_link.hasMatch(json)) {
      throw _fail(
        GeneratedTableFault.link,
        '$where holds something shaped like a web address',
      );
    }
    if (_dose.hasMatch(json)) {
      throw _fail(
        GeneratedTableFault.dose,
        '$where holds a number with a dose unit',
      );
    }
    _checkScript(json, where);
    final term = banned.find(json) ?? (card ? bannedOnCard?.find(json) : null);
    if (term != null) {
      throw _fail(
        GeneratedTableFault.bannedTerm,
        '$where holds the banned term or pattern "$term"',
      );
    }
    return json;
  }

  /// Every character of [text] is one [language] may use: an allowlist, so
  /// anything not named here rejects the table.
  void _checkScript(String text, String where) {
    final script = _scripts[language]!;
    var own = 0;
    var latin = 0;
    for (final rune in text.runes) {
      if (script.holds(rune)) {
        own++;
      } else if (_isAsciiLetter(rune)) {
        // English's own letters are counted above; here it is a Latin letter
        // in Sinhala or Tamil text.
        latin++;
      } else if (!_isNeutral(rune) && !script.joiners.contains(rune)) {
        throw _fail(
          GeneratedTableFault.wrongScript,
          '$where holds a character that is not ${script.name} text: '
          '${_codePoint(rune)}',
        );
      }
    }
    if (latin > _Limits.maxLatinLetters) {
      throw _fail(
        GeneratedTableFault.wrongScript,
        '$where holds $latin Latin letters; ${script.name} text may hold '
        '${_Limits.maxLatinLetters}',
      );
    }
    if (latin > 0 && latin >= own) {
      throw _fail(
        GeneratedTableFault.wrongScript,
        '$where holds as many Latin letters as ${script.name} ones, or more',
      );
    }
  }

  GeneratedTableException _fail(GeneratedTableFault fault, String message) =>
      GeneratedTableException(fault, message);
}

final _idPattern = RegExp(r'^[a-z][a-z0-9_]*$');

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

/// A digit, then a unit a dose is counted in, as a whole word.
final _dose = RegExp(
  r'\d\s*(?:mg|mcg|µg|g|ml|l|litres?|liters?|cc|iu|units?|tablets?|tabs?|'
  r'capsules?|caps?|pills?|drops?|puffs?|sachets?|teaspoons?|tsp|'
  r'tablespoons?|tbsp|spoons?|doses?)\b',
  caseSensitive: false,
);

/// The code points that are a language's own, by Unicode block.
class _Script {
  const _Script(this.name, this.holds, {this.joiners = const {}});

  final String name;
  final bool Function(int rune) holds;

  /// The zero-width non-joiner and joiner: Sinhala writes its conjuncts with
  /// the joiner, and Tamil text may hold either.
  final Set<int> joiners;
}

const _scripts = {
  AppLanguage.en: _Script('English', _isLatinLetter),
  AppLanguage.si: _Script('Sinhala', _isSinhala, joiners: {0x200C, 0x200D}),
  AppLanguage.ta: _Script('Tamil', _isTamil, joiners: {0x200C, 0x200D}),
};

bool _isAsciiLetter(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

/// A to Z, and the accented Latin letters of Latin-1 and Latin Extended-A
/// and B, without the two signs (× and ÷) that sit among them.
bool _isLatinLetter(int rune) =>
    _isAsciiLetter(rune) ||
    (rune >= 0xC0 && rune <= 0x24F && rune != 0xD7 && rune != 0xF7);

bool _isSinhala(int rune) => rune >= 0x0D80 && rune <= 0x0DFF;

bool _isTamil(int rune) => rune >= 0x0B80 && rune <= 0x0BFF;

/// A space, an ASCII digit, or one of the punctuation marks plain text uses.
bool _isNeutral(int rune) =>
    rune == 0x20 ||
    (rune >= 0x30 && rune <= 0x39) ||
    _punctuation.contains(rune);

/// ASCII punctuation, and the marks a model writes in their place.
final _punctuation = {
  ...'.,?!\'"()-/:;%+&'.runes,
  0x00B0, // degree sign
  0x2018, 0x2019, 0x201C, 0x201D, // curly quotes
  0x2013, 0x2014, // en and em dash
  0x2026, // ellipsis
};

String _codePoint(int rune) =>
    'U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')}';
