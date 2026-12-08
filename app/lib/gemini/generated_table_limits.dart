/// How big a Gemini-written table may be. `parseGeneratedTable` rejects a
/// table outside any of these, and `tablePrompt` states the same numbers, so
/// the two can't drift apart. Since #174 the prompt also asks for more causes
/// and questions than the least allowed here (`tableWantedCauses`,
/// `tableWantedQuestions`); that changed no limit, so a smaller table than
/// was asked for still passes.
///
/// None of them is a clinical number. They keep a table small enough to ask
/// in one sitting, to fit a phone screen, and for the engine to walk at once.
/// For scale, the two recorded replies (`test/gemini/fixtures/`) have 6
/// causes, 6 questions of 2 answers, 6 evidence rows and 3 or 4 warning signs
/// a cause. Their longest strings, in code points: cause label 44, warning
/// sign 59, question 68, answer label 23.
abstract final class GeneratedTableLimits {
  /// One cause is not a differential: no answer could tell anything apart.
  static const minCauses = 2;

  /// Above the recorded 6, below the 12 and 13 of the reviewed tables: a
  /// first, unreviewed table should be short.
  static const maxCauses = 8;

  static const minQuestions = 1;

  /// The generated questions come after the reviewed screening questions:
  /// 9 in the fever table and 7 in the cough table, 10 different ones between
  /// them. The reviewed tables cap an interview at 18 and 17 questions (C11).
  /// With 8 more, an interview is 17 after the fever table's nine and 18
  /// after all ten, one over the cough table's cap. Which screening questions
  /// are passed in is #161's to decide.
  static const maxQuestions = 8;

  /// One answer tells nothing.
  static const minAnswers = 2;

  /// The most any reviewed question has; each is a button on one screen (C2).
  static const maxAnswers = 4;

  /// The card's warning signs are never empty (D6).
  static const minWarningSigns = 1;

  /// The card lists every remaining cause's signs, so up to
  /// [maxCauses] × this.
  static const maxWarningSigns = 4;

  /// A table with no row gives the engine nothing to ask.
  static const minEvidenceRows = 1;

  /// One row for each answer of each question.
  static const maxEvidenceRows = maxQuestions * maxAnswers;

  /// The longest recorded id has 25 characters.
  static const maxIdLength = 40;

  // Text lengths, in code points, each well above the longest string of its
  // kind in the recorded replies: 80 against 44, 120 against 59, 200 against
  // 68, 50 against 23. Against the two reviewed tables, where Tamil runs
  // longest: every cause label (longest 72), warning sign (90) and answer
  // label (43) fits. Of their 35 questions, 1 in English, 1 in Sinhala and 3
  // in Tamil are over 200 (longest 386), and of the 35 short labels, 1 in
  // English and 2 in Tamil are over 50 (longest 61): a generated question is
  // to ask one thing, and its short label is two to four words. Tamil has no
  // recorded reply, so it is where these are least certain.
  static const maxCauseLabel = 80;
  static const maxWarningSign = 120;
  static const maxQuestionText = 200;
  static const maxQuestionLabel = 50;
  static const maxAnswerLabel = 50;

  /// The only Latin letters a Sinhala or Tamil string may hold are an
  /// abbreviation: this many capital letters or digits standing as a word of
  /// its own, such as "DVT", "ECG" or "NS1", which are written that way in
  /// Sri Lanka (the reviewed Sinhala and Tamil text has TB, FBC, UFR, MOH and
  /// PHI). The orchestrator's rule, recorded on #160 after the review of
  /// #166. It rejects every lower-case Latin word, so "X-ray" too.
  static const minAbbreviation = 2;
  static const maxAbbreviation = 5;

  /// The most digits a text may hold in a row, a single space, hyphen or en
  /// dash between two digits counted in the row. One more rejects the table:
  /// it is a phone number, which no directory row gave (D5), or a number no
  /// table needs. "1990", "38°C" and "100-120" are within it.
  static const maxDigitsInARow = 6;
}
