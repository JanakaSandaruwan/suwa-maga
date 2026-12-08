import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/gemini/generated_table.dart';
import 'package:suwa_maga/gemini/generated_table_exception.dart';
import 'package:suwa_maga/gemini/table_banned_terms.dart';

/// Two replies Gemini gave for "leg pain", in English and in Sinhala,
/// recorded before this code was written and kept as they came. Paths are
/// relative to `app/`, where `flutter test` runs.
///
/// Neither has the question's short `label`, which the schema now asks for.
///
/// The Sinhala one is corrupt in 6 of its 48 strings, in three ways, and the
/// parser rejects it for each of them:
///
/// - a Hangul syllable (U+B807) inside a Sinhala word, in three answer labels:
///   `questions[1]`, `[3]` and `[5]`, `answers[0].label`;
/// - a stray Latin "an" where Sinhala letters were lost, in
///   `causes[2].warning_signs[0]` and `questions[3].text`;
/// - two vowel signs on one letter (U+0DD6 then U+0DD3), at the end of
///   `questions[4].text`.
String englishReply() =>
    File('test/gemini/fixtures/probe_leg_pain_english.json').readAsStringSync();

String sinhalaReply() =>
    File('test/gemini/fixtures/probe_leg_pain_sinhala.json').readAsStringSync();

/// The three faults of the recorded Sinhala reply, each as it stands in the
/// file. The copies below put them right one at a time, in the order the
/// parser meets them: repairs the tests make, to show what each check
/// catches and that the rest of the reply passes. The parser never makes
/// one, and the fixture is kept as recorded.
const latinInSinhalaReply = ' an ';
const hangulInSinhalaReply = '\u{B807}';
const twoVowelSignsInSinhalaReply = '\u{0DD6}\u{0DD3}';

/// The stray Latin word taken out. What Sinhala it stood for is not known,
/// so the two sentences it was in are still not good Sinhala.
String sinhalaReplyWithoutLatin() =>
    sinhalaReply().replaceAll(latinInSinhalaReply, ' ');

/// That, and the Hangul syllable replaced by the Sinhala letters the word
/// needs.
String sinhalaReplyWithoutLatinOrHangul() =>
    sinhalaReplyWithoutLatin().replaceAll(hangulInSinhalaReply, 'හෙ');

/// All three put right: the second of the two vowel signs dropped too. The
/// only copy of the Sinhala reply that passes the checks.
String sinhalaReplyRepaired() => sinhalaReplyWithoutLatinOrHangul().replaceAll(
  twoVowelSignsInSinhalaReply,
  '\u{0DD6}',
);

/// Every text of [reply] a patient could read, with where the parser says it
/// is.
Map<String, String> textsOf(Map<String, Object?> reply) => {
  for (final (c, cause) in listOf(reply, 'causes').indexed) ...{
    'causes[$c].label': (cause! as Map<String, Object?>)['label']! as String,
    for (final (s, sign) in listOf(
      cause as Map<String, Object?>,
      'warning_signs',
    ).indexed)
      'causes[$c].warning_signs[$s]': sign! as String,
  },
  for (final (q, question) in listOf(reply, 'questions').indexed) ...{
    'questions[$q].text':
        (question! as Map<String, Object?>)['text']! as String,
    if ((question as Map<String, Object?>)['label'] case final String label)
      'questions[$q].label': label,
    for (final (a, answer) in listOf(question, 'answers').indexed)
      'questions[$q].answers[$a].label':
          (answer! as Map<String, Object?>)['label']! as String,
  },
};

/// Sample words for [validTable]. Test text only, not clinical content: the
/// Sinhala and Tamil are here for the script check, taken from the recorded
/// reply and `content/not-covered.yaml` where they could be.
const _words = {
  AppLanguage.en: (
    causes: ['A pulled muscle', 'A blocked blood vessel'],
    signs: ['the pain gets much worse', 'the leg turns cold or blue'],
    questions: ['Did the pain start after a fall?', 'Does the leg feel cold?'],
    labels: ['After a fall', 'Cold leg'],
    yes: 'Yes',
    no: 'No',
  ),
  AppLanguage.si: (
    causes: ['මාංශ පේශි තැලීමක්', 'පාදවල රුධිර නාල අවහිර වීමක්'],
    signs: [
      'හුස්ම ගන්න ගොඩක් අමාරු වෙනවා',
      'පපුවේ වේදනාවක් හෝ තද ගතියක් තියෙනවා',
    ],
    questions: [
      'ඔබට උණ සහ සීතල ගතියක් දැනෙනවාද?',
      'ඔබට හදිසියේ හුස්ම ගැනීමේ අපහසුතාවයක් තිබේද?',
    ],
    labels: ['උණ', 'හුස්ම'],
    yes: 'ඔව්',
    no: 'නැත',
  ),
  AppLanguage.ta: (
    causes: ['தசைப்பிடிப்பு', 'இரத்தக் குழாய் அடைப்பு'],
    signs: [
      'மூச்சு விட மிகவும் சிரமமாக இருக்கிறது',
      'நெஞ்சில் வலி அல்லது இறுக்கம் இருக்கிறது',
    ],
    questions: ['உங்களுக்கு காய்ச்சல் இருக்கிறதா?', 'கால் வீங்கி இருக்கிறதா?'],
    labels: ['காய்ச்சல்', 'வீக்கம்'],
    yes: 'ஆம்',
    no: 'இல்லை',
  ),
};

/// A small reply that passes every check: two causes, two yes-or-no
/// questions, two evidence rows. Each test changes one thing in it and
/// expects one fault.
Map<String, Object?> validTable({AppLanguage language = AppLanguage.en}) {
  final words = _words[language]!;
  Map<String, Object?> question(int i, String id) => {
    'id': id,
    'text': words.questions[i],
    'label': words.labels[i],
    'answers': [
      {'id': 'yes', 'label': words.yes},
      {'id': 'no', 'label': words.no},
    ],
  };
  // Through JSON, so every list and map in it takes any value a test sets.
  return jsonDecode(
    jsonEncode({
      'covered': true,
      'causes': [
        {
          'id': 'cause_mild',
          'label': words.causes[0],
          'band': 'self_care',
          'must_not_miss': false,
          'warning_signs': [words.signs[0]],
        },
        {
          'id': 'cause_grave',
          'label': words.causes[1],
          'band': 'emergency',
          'must_not_miss': true,
          'warning_signs': [words.signs[1]],
        },
      ],
      'questions': [question(0, 'q_first'), question(1, 'q_second')],
      'evidence': [
        {
          'question': 'q_first',
          'answer': 'yes',
          'supports': ['cause_mild'],
          'rules_out': ['cause_grave'],
        },
        {
          'question': 'q_second',
          'answer': 'yes',
          'supports': ['cause_grave'],
          'rules_out': ['cause_mild'],
        },
      ],
    }),
  ) as Map<String, Object?>;
}

/// Parts of a reply built by [validTable], for a test to change.
List<Object?> listOf(Map<String, Object?> object, String key) =>
    object[key]! as List<Object?>;

Map<String, Object?> causeOf(Map<String, Object?> table, int i) =>
    listOf(table, 'causes')[i]! as Map<String, Object?>;

Map<String, Object?> questionOf(Map<String, Object?> table, int i) =>
    listOf(table, 'questions')[i]! as Map<String, Object?>;

Map<String, Object?> answerOf(Map<String, Object?> table, int q, int a) =>
    listOf(questionOf(table, q), 'answers')[a]! as Map<String, Object?>;

Map<String, Object?> rowOf(Map<String, Object?> table, int i) =>
    listOf(table, 'evidence')[i]! as Map<String, Object?>;

/// The five kinds of text a table holds, each with where the parser says it
/// is and a way to set it in a [validTable].
final textFields =
    <String, void Function(Map<String, Object?> table, Object? text)>{
      'causes[0].label': (table, text) => causeOf(table, 0)['label'] = text,
      'causes[1].warning_signs[0]': (table, text) =>
          listOf(causeOf(table, 1), 'warning_signs')[0] = text,
      'questions[0].text': (table, text) => questionOf(table, 0)['text'] = text,
      'questions[1].label': (table, text) =>
          questionOf(table, 1)['label'] = text,
      'questions[1].answers[0].label': (table, text) =>
          answerOf(table, 1, 0)['label'] = text,
    };

/// A banned list with nothing in it, for tests of the other checks.
TableBannedTerms noBannedTerms() => TableBannedTerms();

/// Parses [reply], a JSON-ready object or the raw text of one.
GeneratedTable parseTable(
  Object? reply, {
  AppLanguage language = AppLanguage.en,
  TableBannedTerms? banned,
  TableBannedTerms? bannedOnCard,
}) => parseGeneratedTable(
  reply is String ? reply : jsonEncode(reply),
  language: language,
  banned: banned ?? noBannedTerms(),
  bannedOnCard: bannedOnCard,
);

/// Throws a [GeneratedTableException] with [fault], whose message names
/// [at], the place in the reply.
Matcher throwsFault(GeneratedTableFault fault, {String at = ''}) => throwsA(
  isA<GeneratedTableException>()
      .having((e) => e.fault, 'fault', fault)
      .having((e) => e.message, 'message', contains(at)),
);
