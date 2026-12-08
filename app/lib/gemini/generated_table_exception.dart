/// What stopped a Gemini-written table. One value for each way the call can
/// fail and for each check in `parseGeneratedTable`.
enum GeneratedTableFault {
  /// The problem text is blank: no call is made.
  blankProblem,

  /// The call failed: network, App Check, quota, a blocked response.
  callFailed,

  /// No reply within the time limit.
  timedOut,

  /// The reply holds no text.
  emptyReply,

  /// Gemini answered `covered: false`: the words are not a health problem,
  /// or it could not write an honest table.
  notCovered,

  /// Not JSON, or not the shape the schema asks for: a missing or unknown
  /// key, a value of the wrong type, a band that is not one of the four.
  malformed,

  /// Too few or too many causes, questions, answers, warning signs, evidence
  /// rows, or cause ids in one row.
  outOfLimits,

  /// An id outside the fixed character set or over the length limit.
  badId,

  /// Two causes, two questions, or two answers of one question share an id.
  duplicateId,

  /// An evidence row names a question, an answer of that question, or a cause
  /// the table doesn't have.
  unknownReference,

  /// An evidence row both supports and rules out one cause.
  contradictoryEvidence,

  /// A second evidence row for one question and answer, or one cause twice
  /// in a row's list.
  duplicateEvidence,

  /// Two causes with one label, two questions with one text, two answers of
  /// a question with one label, or one warning sign twice in a cause.
  duplicateText,

  /// A text is empty or only spaces, or holds nothing to read: no letter of
  /// the language and no digit.
  emptyText,

  /// A text holds a line break or another control character.
  multilineText,

  /// A text is over its length limit.
  textTooLong,

  /// A text holds something shaped like a web address.
  link,

  /// A text holds markup: a tag, an entity, or a Markdown character.
  markup,

  /// A text holds a number with a dose unit.
  dose,

  /// A text holds more digits in a row than
  /// `GeneratedTableLimits.maxDigitsInARow`: a phone number, or another
  /// number no table needs.
  longNumber,

  /// A text holds a term or pattern from the banned lists (D3).
  bannedTerm,

  /// A text is not text of the language: a character of another script, a
  /// Latin letter in Sinhala or Tamil that is not part of a short capital
  /// abbreviation, or Sinhala or Tamil letters and signs put together in a
  /// way the script does not allow.
  wrongScript,
}

/// Why no Gemini-written table was returned. The caller treats every fault
/// alike: it shows the not-covered card (C10), as it does today.
///
/// [message] says where the fault is by position, such as
/// `questions[1].answers[0].label`, never by quoting the reply or the
/// patient's words, so it is safe to log. It may name one code point of the
/// reply with its position, as `U+B807`, and never more than one: the
/// character that is out of place, not the words around it. A banned term is
/// named as the list writes it, not as the reply does.
class GeneratedTableException implements Exception {
  const GeneratedTableException(this.fault, this.message);

  final GeneratedTableFault fault;
  final String message;

  @override
  String toString() => 'GeneratedTableException(${fault.name}): $message';
}
