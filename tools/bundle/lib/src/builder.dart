/// Checks the parsed content against the build rules and assembles the bundle
/// in the shape of `app/lib/core/contracts/content_bundle.dart`.
library;

import 'dart:convert';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/redflags/normalize.dart';

import 'banned_terms.dart';
import 'read.dart';
import 'report.dart';

/// The M1 presentations decided for C9 on 5 Dec 2026. A full build needs a
/// pathway file for each.
const c9Presentations = {'fever', 'cough_breathing'};

/// The directory service type of an emergency unit. The emergency card lists
/// the rows that offer it (`ContentCardBuilder.emergencyService`).
const emergencyService = 'etu';

/// The service types a card can name. The outcome card shows each through
/// its `outcome_service_<id>` label in `app/lib/l10n/app_{en,si,ta}.arb`
/// (`OutcomeScreen`); a test keeps this set and those labels in step.
const cardServices = {'opd', emergencyService};

const _synonymLanguages = {'en', 'si', 'ta', 'romanised'};

/// The keys that define a question's content, rather than where it sits in
/// a presentation's bank.
const _contentKeys = {'text', 'label', 'answers', 'watch_for'};

const _textColumns = ['name', 'clinic_days', 'hours', 'services', 'bring'];

final _bands = [for (final b in UrgencyBand.values) b.json];
final _ageBands = [for (final b in AgeBand.values) b.json];
final _sexes = [for (final s in Sex.values) s.json];

class BundleResult {
  const BundleResult(this.bundle, {required this.complete});

  /// The bundle as JSON, or null when there are errors or it is incomplete.
  final Map<String, Object?>? bundle;

  /// False when something the bundle needs isn't in `content/` yet.
  final bool complete;
}

/// Checks [docs] (from `readContent`) and assembles the bundle. Problems go
/// to [report]; the bundle is returned only when there is no error.
///
/// With [allowIncomplete], content that is not there yet (a missing file, or
/// an id such a file would define) is a notice rather than an error, and the
/// result is incomplete: nothing to write. Everything that is there is still
/// checked in full. [expectedPresentations] are the pathway files a full
/// build needs.
BundleResult buildBundle(
  Map<String, Object?> docs,
  Report report, {
  bool allowIncomplete = false,
  Set<String> expectedPresentations = c9Presentations,
}) => _Builder(docs, report, allowIncomplete, expectedPresentations).build();

/// FNV-1a (64-bit) of the bundle's JSON, so the same content always gets the
/// same version and any change gets a new one. No clock (T4).
String contentVersion(Map<String, Object?> body) {
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(jsonEncode(body))) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int bits) => bits.toRadixString(16).padLeft(8, '0');
  return half((hash >> 32) & 0xffffffff) + half(hash & 0xffffffff);
}

typedef _Def = ({Map<String, String> text, Loc at});

typedef _ScanItem = ({Loc at, Map<String, String> text, Set<BannedKind> kinds});

/// An evidence row.
typedef _Row = ({
  Map<String, String> when,
  List<String> supports,
  List<String> rulesOut,
});

/// A cause as the possible-causes checks see it (D9): its name, whether its
/// band is the emergency band, where no name is shown, and who it applies
/// to. An empty list is everyone.
typedef _Named = ({
  String id,
  Map<String, String> label,
  bool emergency,
  List<String> ageBands,
  List<String> sexes,
});

/// The most other common causes a presentation lists (D9). The line shows at
/// most three names and one of them is always a cause from the table, so a
/// third could never show.
const _maxOtherCommonCauses = 2;

class _Question {
  _Question({
    required this.id,
    required this.at,
    required this.text,
    required this.label,
    required this.answers,
    required this.watchFor,
    this.askFirst = false,
    this.askIf = const {},
  });

  final String id;
  final Loc at;
  final Map<String, String>? text;
  final Map<String, String>? label;
  final List<String> answers;
  final List<Map<String, String>> watchFor;
  final bool askFirst;
  final Map<String, String> askIf;

  /// This shared question as listed in one presentation's bank.
  _Question placed(
    Loc at, {
    required bool askFirst,
    required Map<String, String> askIf,
  }) => _Question(
    id: id,
    at: at,
    text: text,
    label: label,
    answers: answers,
    watchFor: watchFor,
    askFirst: askFirst,
    askIf: askIf,
  );
}

class _Builder {
  _Builder(
    this.docs,
    this.report,
    this.allowIncomplete,
    this.expectedPresentations,
  );

  final Map<String, Object?> docs;
  final Report report;
  final bool allowIncomplete;
  final Set<String> expectedPresentations;

  var complete = true;
  BannedTerms? banned;
  final scans = <_ScanItem>[];

  /// Answer value to its `{label, synonyms}` from `content/vocabulary/`.
  final vocab = <String, ({Map<String, Object?> json, Loc at})>{};
  final signs = <String, _Def>{};
  final tests = <String, _Def>{};
  final usedVocab = <String>{};
  final usedSigns = <String>{};
  final usedTests = <String>{};

  /// Shared questions from `redflags.yaml`.
  final shared = <String, _Question>{};

  /// Where each question is defined, first definition only. Question ids are
  /// global.
  final definedAt = <String, Loc>{};

  /// Every defined question's answer values, for the red-flag rules.
  final questionAnswers = <String, List<String>>{};

  /// Questions listed in some presentation's bank.
  final inBank = <String>{};

  /// Each service a card can name, and where it is named first.
  final needServices = <String, Loc>{};
  final offeredServices = <String>{};

  Iterable<MapEntry<String, Object?>> docsIn(String folder) =>
      docs.entries.where((e) => e.key.startsWith('$folder/'));

  String stem(String file) =>
      file.substring(file.indexOf('/') + 1, file.lastIndexOf('.'));

  /// Something the bundle needs isn't there: an error, or with
  /// allowIncomplete a notice that stops the bundle being written.
  void missing(Loc at, String message) {
    if (allowIncomplete) {
      report.notice(at, '$message; the bundle is written once it is there');
      complete = false;
    } else {
      report.error(at, message);
    }
  }

  BundleResult build() {
    _readBannedTerms();
    _readVocabulary();
    _readDefinitions();
    _readSharedQuestions();
    _registerQuestionDefinitions();
    final presentations = _readPathways();
    final redFlags = _readRedFlags();
    final notCovered = _readNotCovered();
    final (topics, tips) = _readTips();
    final directory = _readDirectory();
    final model = _readModel();
    _checkServices();
    if (complete) _checkUnused();
    _scan();

    if (report.hasErrors || !complete) {
      return BundleResult(null, complete: complete);
    }
    final body = <String, Object?>{
      'redflags': redFlags,
      'presentations': presentations,
      'not_covered': notCovered,
      'tip_topics': topics,
      'tips': tips,
      'directory': directory,
      'model': model,
      // Never null here: a list that is missing or cannot be read is an
      // error, reported above. The app scans a Gemini-written table with
      // these, the same lists [_scan] has just applied to the content (#161).
      'banned_terms': banned!.toJson(),
    };
    final bundle = {'content_version': contentVersion(body), ...body};
    final ContentBundle read;
    try {
      read = ContentBundle.fromJson(
        jsonDecode(jsonEncode(bundle)) as Map<String, Object?>,
      );
    } on FormatException catch (e) {
      report.error(
        const Loc(''),
        'the app would reject this bundle: ${e.message} '
        '(${e.source}); a check is missing from tools/bundle',
      );
      return const BundleResult(null, complete: true);
    }
    // The app loads a bundle whose banned_terms it cannot read in full, as
    // one with none, and then never asks for a Gemini-written table (#161).
    // Here that is an error: this tool wrote them.
    if (read.bannedTerms == null) {
      report.error(
        const Loc(''),
        'the app could not read the banned_terms of this bundle; '
        'a check is missing from tools/bundle',
      );
      return const BundleResult(null, complete: true);
    }
    return BundleResult(bundle, complete: true);
  }

  // Banned terms, vocabulary and definitions.

  void _readBannedTerms() {
    const file = 'banned-terms.yaml';
    if (!docs.containsKey(file)) {
      // Never optional: without it nothing is scanned.
      report.error(const Loc(file), 'missing: the banned-terms list (D3)');
      return;
    }
    banned = BannedTerms.read(docs[file], const Loc(file), report);
  }

  void _readVocabulary() {
    for (final MapEntry(key: file, value: doc) in docsIn('vocabulary')) {
      final at = Loc(file);
      final m = readMap(doc, at, report, allowed: {'answers'});
      final answersAt = at.key('answers');
      final answers = m?['answers'];
      if (answers is! Map<String, Object?>) {
        if (m != null) {
          report.error(answersAt, 'expected answer value: {label, synonyms}');
        }
        continue;
      }
      for (final MapEntry(key: rawValue, value: entry) in answers.entries) {
        final value = readId(rawValue, answersAt, report, what: 'answer value');
        if (value == null) continue;
        final valueAt = answersAt.key(value);
        final e = readMap(
          entry,
          valueAt,
          report,
          allowed: {'label', 'synonyms'},
        );
        if (e == null) continue;
        final label = readText(e['label'], valueAt.key('label'), report);
        final synonyms = _readSynonyms(e['synonyms'], valueAt.key('synonyms'));
        if (vocab[value] case final prior?) {
          report.error(
            valueAt,
            'answer value "$value" already has a label in '
            'content/${prior.at.file}: define each value once',
          );
          continue;
        }
        vocab[value] = (
          json: {'label': label, if (synonyms.isNotEmpty) 'synonyms': synonyms},
          at: valueAt,
        );
      }
    }
  }

  Map<String, List<String>> _readSynonyms(Object? value, Loc at) {
    if (value == null) return const {};
    final m = readMap(value, at, report, allowed: _synonymLanguages);
    if (m == null) return const {};
    final synonyms = <String, List<String>>{};
    for (final MapEntry(key: lang, value: list) in m.entries) {
      if (!_synonymLanguages.contains(lang)) continue;
      final items = readList(list, at.key(lang), report) ?? const [];
      final words = <String>[];
      for (final (i, word) in items.indexed) {
        if (!isBlank(word)) {
          words.add(word as String);
        } else {
          report.error(at.key(lang).item(i), 'expected a word or phrase');
        }
      }
      if (words.isNotEmpty) synonyms[lang] = words;
    }
    return synonyms;
  }

  /// Warning signs and tests are defined with an id and text, in any of
  /// these files, and referred to by id. Their ids are global.
  void _readDefinitions() {
    final files = [
      'redflags.yaml',
      'not-covered.yaml',
      for (final e in docsIn('pathways')) e.key,
    ];
    for (final file in files) {
      if (docs[file] case final Map<String, Object?> doc) {
        _readDefs(file, doc, 'warning_signs', signs, 'warning sign');
        if (file != 'redflags.yaml') {
          _readDefs(file, doc, 'tests', tests, 'test');
        }
      }
    }
  }

  void _readDefs(
    String file,
    Map<String, Object?> doc,
    String key,
    Map<String, _Def> into,
    String what,
  ) {
    final listAt = Loc(file, key);
    final list = readList(doc[key], listAt, report) ?? const [];
    for (final (i, item) in list.indexed) {
      final m = readMap(
        item,
        listAt.entry(i, item),
        report,
        allowed: {'id', 'text'},
      );
      if (m == null) continue;
      final id = readId(
        m['id'],
        listAt.entry(i, item).key('id'),
        report,
        what: '$what id',
      );
      final at = listAt.item(i, id);
      final text = readText(m['text'], at.key('text'), report);
      if (id == null || text == null) continue;
      if (into[id] case final prior?) {
        report.error(
          at,
          '$what "$id" is already defined in content/${prior.at.file}: '
          'ids are global, so define each once',
        );
        continue;
      }
      into[id] = (text: text, at: at.key('text'));
      scans.add((at: at.key('text'), text: text, kinds: Scan.card));
    }
  }

  Map<String, String>? _useSign(String id, Loc at) {
    final def = signs[id];
    if (def == null) {
      _unknownDefinition(
        at,
        'unknown warning sign "$id": define it under warning_signs',
        definedIn: const ['redflags.yaml', 'not-covered.yaml'],
      );
      return null;
    }
    usedSigns.add(id);
    return def.text;
  }

  Map<String, String>? _useTest(String id, Loc at) {
    final def = tests[id];
    if (def == null) {
      _unknownDefinition(
        at,
        'unknown test "$id": define it under tests',
        definedIn: const ['not-covered.yaml'],
      );
      return null;
    }
    usedTests.add(id);
    return def.text;
  }

  /// An id with no definition. Ids are global, so a file that is not there
  /// yet may define it: with allowIncomplete that is a notice, as long as
  /// one of [definedIn] or an expected pathway file is missing.
  void _unknownDefinition(
    Loc at,
    String message, {
    required List<String> definedIn,
  }) {
    final absent = [
      for (final file in definedIn)
        if (!docs.containsKey(file)) file,
      for (final id in expectedPresentations)
        if (!docs.containsKey('pathways/$id.yaml')) 'pathways/$id.yaml',
    ];
    if (absent.isEmpty) {
      report.error(at, message);
    } else {
      missing(at, '$message (content/${absent.join(', content/')} not there)');
    }
  }

  // Questions.

  void _readSharedQuestions() {
    const file = 'redflags.yaml';
    final doc = docs[file];
    if (doc is! Map<String, Object?>) return;
    const listAt = Loc(file, 'questions');
    final list = readList(doc['questions'], listAt, report) ?? const [];
    for (final (i, item) in list.indexed) {
      final m = readMap(
        item,
        listAt.entry(i, item),
        report,
        allowed: {'id', ..._contentKeys},
        hints: const {
          'ask_first': 'set ask_first where a presentation lists the question',
          'ask_if': 'set ask_if where a presentation lists the question',
        },
      );
      if (m == null) continue;
      final id = readId(
        m['id'],
        listAt.entry(i, item).key('id'),
        report,
        what: 'question id',
      );
      if (id == null) continue;
      final at = listAt.item(i, id);
      if (shared.containsKey(id)) {
        report.error(at, 'question "$id" is defined twice');
        continue;
      }
      final q = _readQuestion(m, id, at, askFirst: false, askIf: const {});
      shared[id] = q;
      definedAt[id] = at;
    }
  }

  /// Where each pathway question is first defined, so a definition anywhere
  /// can be named in a message about another file.
  void _registerQuestionDefinitions() {
    for (final MapEntry(key: file, value: doc) in docsIn('pathways')) {
      if (doc is! Map<String, Object?>) continue;
      if (doc['questions'] case final List<Object?> list) {
        for (final item in list) {
          if (item is Map<String, Object?> &&
              item['id'] is String &&
              _contentKeys.any(item.containsKey)) {
            final id = item['id'] as String;
            definedAt.putIfAbsent(id, () => Loc(file, 'questions[$id]'));
          }
        }
      }
    }
  }

  _Question _readQuestion(
    Map<String, Object?> m,
    String id,
    Loc at, {
    required bool askFirst,
    required Map<String, String> askIf,
  }) {
    final text = readText(m['text'], at.key('text'), report);
    final label = readText(m['label'], at.key('label'), report);
    final answersAt = at.key('answers');
    final answers = readIds(m['answers'], answersAt, report, what: 'answer');
    if (m['answers'] == null || (m['answers'] is List && answers.length < 2)) {
      report.error(
        answersAt,
        'needs at least two answers: they are the buttons (C2)',
      );
    }
    if (answers.toSet().length != answers.length) {
      report.error(answersAt, 'lists an answer twice');
    }
    for (final a in answers) {
      if (vocab.containsKey(a)) {
        usedVocab.add(a);
      } else if (!docs.containsKey('vocabulary/common.yaml')) {
        missing(
          answersAt,
          'answer "$a" has no label in content/vocabulary/, and '
          'content/vocabulary/common.yaml is not there yet',
        );
      } else {
        report.error(
          answersAt,
          'answer "$a" has no label in content/vocabulary/ (L1)',
        );
      }
    }
    final watchAt = at.key('watch_for');
    final watchFor = [
      for (final sign in readIds(
        m['watch_for'],
        watchAt,
        report,
        what: 'warning sign',
      ))
        ?_useSign(sign, watchAt),
    ];
    questionAnswers.putIfAbsent(id, () => answers);
    return _Question(
      id: id,
      at: at,
      text: text,
      label: label,
      answers: answers,
      watchFor: watchFor,
      askFirst: askFirst,
      askIf: askIf,
    );
  }

  // Pathways.

  List<Map<String, Object?>> _readPathways() {
    final found = <String>{};
    final presentations = <Map<String, Object?>>[];
    for (final MapEntry(key: file, value: doc) in docsIn('pathways')) {
      found.add(stem(file));
      if (_readPathway(file, doc) case final p?) presentations.add(p);
    }
    for (final id in expectedPresentations.difference(found)) {
      missing(Loc('pathways/$id.yaml'), 'missing: the $id presentation (C9)');
    }
    return presentations;
  }

  Map<String, Object?>? _readPathway(String file, Object? doc) {
    final at = Loc(file);
    final m = readMap(
      doc,
      at,
      report,
      allowed: {
        'presentation',
        'reviewed_by',
        'show_possible_causes',
        'label',
        'hint',
        'question_cap',
        'warning_signs',
        'tests',
        'differentials',
        'other_common_causes',
        'questions',
        'evidence',
      },
    );
    if (m == null) return null;
    final id = readId(
      m['presentation'],
      at.key('presentation'),
      report,
      what: 'presentation id',
    );
    if (id != null && id != stem(file)) {
      report.error(
        at.key('presentation'),
        'is "$id"; it must match the file name, "${stem(file)}"',
      );
    }
    final reviewer = readReviewer(
      m['reviewed_by'],
      at.key('reviewed_by'),
      report,
    );
    final showPossibleCauses = readBool(
      m['show_possible_causes'],
      at.key('show_possible_causes'),
      report,
      orElse: false,
    );
    final label = readText(m['label'], at.key('label'), report);
    final hint = readText(m['hint'], at.key('hint'), report);
    final cap = m['question_cap'];
    if (cap is! int || cap < 1) {
      report.error(
        at.key('question_cap'),
        'expected a whole number of questions, at least 1 (C11)',
      );
    }

    final (causeIds, causes, named) = _readCauses(
      m['differentials'],
      at.key('differentials'),
    );
    final otherCauses = _readOtherCommonCauses(
      m['other_common_causes'],
      at.key('other_common_causes'),
      named,
    );
    // Only once every cause's label reads: a label that doesn't is an error
    // already, and its name can't be counted.
    if (showPossibleCauses &&
        named.length == causes.length &&
        !_couldShowTwoNames(named, otherCauses.length)) {
      report.error(
        at.key('show_possible_causes'),
        'is on, but no card could show two names: the line shows two or '
        'three different names, never one (D9), taken from the labels of the '
        'causes outside the emergency band that apply to one person and '
        'from other_common_causes. Give a cause another disease\'s name, '
        'list an other common cause, or switch the line off',
      );
    }
    final (bank, pending) = _readBank(
      file,
      m['questions'],
      at.key('questions'),
    );
    _checkGates(bank, pending);
    final screening = [
      ...bank.values.where((q) => q.askFirst).map((q) => q.id),
      ...pending.entries.where((e) => e.value).map((e) => e.key),
    ];
    if (cap is int && screening.length >= cap) {
      report.error(
        at.key('question_cap'),
        'the ${screening.length} screening questions (ask_first) alone reach '
        'the cap of $cap: raise the cap or screen fewer (C11)',
      );
    }
    final evidence = _readEvidence(
      m['evidence'],
      at.key('evidence'),
      bank,
      pending.keys.toSet(),
      causeIds,
    );
    // With a shared question still to come, its gates can't be traced yet.
    if (pending.isEmpty) _warnUnreachable(bank, evidence);

    return {
      'presentation': id,
      'reviewed_by': reviewer,
      'show_possible_causes': showPossibleCauses,
      'label': label,
      'hint': hint,
      'question_cap': cap,
      'differentials': causes,
      if (otherCauses.isNotEmpty) 'other_common_causes': otherCauses,
      'questions': [for (final q in bank.values) _questionJson(q)],
      'evidence': [
        for (final row in evidence)
          {
            'when': row.when,
            if (row.supports.isNotEmpty) 'supports': row.supports,
            if (row.rulesOut.isNotEmpty) 'rules_out': row.rulesOut,
          },
      ],
    };
  }

  /// Every cause id read, valid or not, so evidence rows can be checked
  /// against them; the causes as JSON; and each cause whose label reads, for
  /// the possible-causes checks.
  (Set<String>, List<Map<String, Object?>>, List<_Named>) _readCauses(
    Object? value,
    Loc listAt,
  ) {
    final ids = <String>{};
    final causes = <Map<String, Object?>>[];
    final named = <_Named>[];
    final list = readList(value, listAt, report) ?? const [];
    if (list.isEmpty) {
      report.error(listAt, 'no causes: a presentation lists at least one (T1)');
    }
    for (final (i, item) in list.indexed) {
      final m = readMap(
        item,
        listAt.entry(i, item),
        report,
        allowed: {
          'id',
          'label',
          'must_not_miss',
          'band',
          'service',
          'likely_test',
          'warning_signs',
          'applies_to',
        },
      );
      if (m == null) continue;
      final id = readId(
        m['id'],
        listAt.entry(i, item).key('id'),
        report,
        what: 'cause id',
      );
      final at = listAt.item(i, id);
      if (id != null && !ids.add(id)) {
        report.error(at, 'cause "$id" is listed twice');
      }

      final label = readText(m['label'], at.key('label'), report);
      if (label != null) {
        scans.add((
          at: at.key('label'),
          text: label,
          kinds: Scan.possibleCauseName,
        ));
        // One name for one disease (D9): a label is another cause's label,
        // written the same in every language, or shares no language with
        // it. The engine keeps one cause of each label, so a label shared
        // in one language only would put one name on the line twice.
        for (final other in named) {
          final shared = _sharedLanguage(label, other.label);
          final differs = _differingLanguage(label, other.label);
          if (shared == null || differs == null) continue;
          report.error(
            at.key('label'),
            'the $shared label is the same as cause "${other.id}"\'s, but '
            'the $differs label is not written the same '
            '("${label[differs]}", "${other.label[differs]}"): causes of '
            'one disease share one name, the same in en, si and ta, and '
            'causes of different diseases share it in no language (D9)',
          );
          break;
        }
      }

      final mustNotMiss = readBool(
        m['must_not_miss'],
        at.key('must_not_miss'),
        report,
        orElse: false,
      );
      final band = _readBand(m['band'], at.key('band'));
      final service = _readService(m['service'], at.key('service'));
      final testAt = at.key('likely_test');
      Map<String, String>? test;
      if (m['likely_test'] == null) {
        report.error(testAt, 'missing: every cause names a likely test (D4)');
      } else if (readId(m['likely_test'], testAt, report, what: 'test id')
          case final t?) {
        test = _useTest(t, testAt);
      }
      final signsAt = at.key('warning_signs');
      final signIds = readIds(
        m['warning_signs'],
        signsAt,
        report,
        what: 'warning sign',
      );
      if (signIds.isEmpty) {
        report.error(
          signsAt,
          'missing: every cause lists at least one warning sign (D6)',
        );
      }
      final signTexts = [for (final s in signIds) ?_useSign(s, signsAt)];
      final appliesTo = _readAppliesTo(m['applies_to'], at.key('applies_to'));

      causes.add({
        'id': id,
        'label': label,
        'must_not_miss': mustNotMiss,
        'band': band,
        'service': service,
        'likely_test': test,
        'warning_signs': signTexts,
        if (appliesTo.isNotEmpty) 'applies_to': appliesTo,
      });
      if (label != null) {
        named.add((
          id: id ?? '',
          label: label,
          emergency: band == UrgencyBand.emergency.json,
          ageBands: [...?(appliesTo['age_bands'] as List<String>?)],
          sexes: [...?(appliesTo['sex'] as List<String>?)],
        ));
      }
    }
    return (ids, causes, named);
  }

  /// The first language in which [a] and [b] read the same once folded as
  /// the red-flag matcher folds text (case, accents, punctuation and spacing
  /// aside), or null when they share none.
  String? _sharedLanguage(Map<String, String> a, Map<String, String> b) {
    for (final lang in languages) {
      if (normalizeForMatching(a[lang]!) == normalizeForMatching(b[lang]!)) {
        return lang;
      }
    }
    return null;
  }

  /// The first language in which [a] and [b] are not written exactly the
  /// same, or null when they are the same text. The app compares names as
  /// written, so "Dengue" and "dengue" are two names to it.
  String? _differingLanguage(Map<String, String> a, Map<String, String> b) {
    for (final lang in languages) {
      if (a[lang] != b[lang]) return lang;
    }
    return null;
  }

  /// `other_common_causes` (D9): names of other common causes of the
  /// presentation that the table does not test for. The card shows them in
  /// the possible-causes line after the names of the causes left. They are
  /// names only: none is a cause in the table, so no question, band,
  /// service, test or warning sign can depend on one.
  List<Map<String, String>> _readOtherCommonCauses(
    Object? value,
    Loc listAt,
    List<_Named> named,
  ) {
    // Each name kept, with where it is written.
    final others = <(Loc, Map<String, String>)>[];
    final list = readList(value, listAt, report) ?? const [];
    if (list.length > _maxOtherCommonCauses) {
      report.error(
        listAt,
        'lists ${list.length}: at most $_maxOtherCommonCauses, because the '
        'line shows three names at most and one is always a cause from the '
        'table (D9)',
      );
    }
    for (final (i, item) in list.indexed) {
      final at = listAt.item(i);
      final name = readText(item, at, report);
      if (name == null) continue;
      scans.add((at: at, text: name, kinds: Scan.possibleCauseName));
      var ok = true;
      for (final cause in named) {
        final shared = _sharedLanguage(name, cause.label);
        if (shared == null) continue;
        report.error(
          at,
          'the $shared name is the same as cause "${cause.id}"\'s label: an '
          'other common cause is one the table does not have, under a name '
          'no cause has in any language (D9)',
        );
        ok = false;
        break;
      }
      for (final (earlierAt, earlier) in others) {
        final shared = _sharedLanguage(name, earlier);
        if (shared == null) continue;
        report.error(
          at,
          'the $shared name is the same as ${earlierAt.where}\'s: each other '
          'common cause has a name of its own in every language (D9)',
        );
        ok = false;
        break;
      }
      if (ok) others.add((at, name));
    }
    return [for (final (_, name) in others) name];
  }

  /// Whether some card could show two names (D9): for one age band and sex,
  /// the causes that apply and are outside the emergency band, where no name
  /// is shown, have two labels between them, counting [otherCauses], the
  /// other common causes, which are shown to everyone.
  bool _couldShowTwoNames(List<_Named> named, int otherCauses) {
    for (final ageBand in _ageBands) {
      for (final sex in _sexes) {
        final names = {
          for (final cause in named)
            if (!cause.emergency &&
                (cause.ageBands.isEmpty || cause.ageBands.contains(ageBand)) &&
                (cause.sexes.isEmpty || cause.sexes.contains(sex)))
              languages.map((lang) => cause.label[lang]).join('\n'),
        };
        // Other common causes never show alone: the line always has a name
        // from the table.
        if (names.isNotEmpty && names.length + otherCauses >= 2) return true;
      }
    }
    return false;
  }

  String? _readBand(Object? value, Loc at) {
    if (value == null) {
      report.error(
        at,
        'missing: needs a band (D4), one of ${_bands.join(', ')}',
      );
      return null;
    }
    if (value is String && _bands.contains(value)) return value;
    report.error(at, 'unknown band "$value": one of ${_bands.join(', ')}');
    return null;
  }

  String? _readService(Object? value, Loc at) {
    if (value == null) {
      report.error(at, 'missing: needs a service type, such as opd (D4)');
      return null;
    }
    final service = readId(value, at, report, what: 'service');
    if (service == null) return null;
    if (!cardServices.contains(service)) {
      report.error(
        at,
        'the card has no label for service "$service": one of '
        '${cardServices.join(', ')}. A new service needs '
        'outcome_service_$service in app/lib/l10n/app_en.arb, app_si.arb '
        'and app_ta.arb, and in cardServices in tools/bundle (D4)',
      );
      return null;
    }
    needServices.putIfAbsent(service, () => at);
    return service;
  }

  Map<String, Object?> _readAppliesTo(Object? value, Loc at) {
    if (value == null) return const {};
    final m = readMap(value, at, report, allowed: {'age_bands', 'sex'});
    if (m == null) return const {};
    final ages = _readOneOf(m['age_bands'], at.key('age_bands'), _ageBands);
    final sexes = _readOneOf(m['sex'], at.key('sex'), _sexes);
    return {
      if (ages.isNotEmpty) 'age_bands': ages,
      if (sexes.isNotEmpty) 'sex': sexes,
    };
  }

  /// Values from [known]; `[all]`, or none, means everyone: an empty list.
  List<String> _readOneOf(Object? value, Loc at, List<String> known) {
    final items = readList(value, at, report) ?? const [];
    if (items.contains('all')) {
      if (items.length > 1) report.error(at, '"all" stands alone');
      return const [];
    }
    final values = <String>[];
    for (final (i, item) in items.indexed) {
      if (item is String && known.contains(item)) {
        if (!values.contains(item)) values.add(item);
      } else {
        report.error(
          at.item(i),
          'unknown value "$item": one of ${known.join(', ')}, or all',
        );
      }
    }
    return values;
  }

  /// The presentation's questions in file order; and the questions listed
  /// by id that a missing file would define, each with its ask_first.
  (Map<String, _Question>, Map<String, bool>) _readBank(
    String file,
    Object? value,
    Loc listAt,
  ) {
    // Insertion order is file order.
    final bank = <String, _Question>{};
    final pending = <String, bool>{};
    final list = readList(value, listAt, report) ?? const [];
    if (list.isEmpty) report.error(listAt, 'no questions (T1)');
    for (final (i, item) in list.indexed) {
      final m = readMap(
        item,
        listAt.entry(i, item),
        report,
        allowed: {'id', 'ask_first', 'ask_if', ..._contentKeys},
      );
      if (m == null) continue;
      final id = readId(
        m['id'],
        listAt.entry(i, item).key('id'),
        report,
        what: 'question id',
      );
      if (id == null) continue;
      final at = listAt.item(i, id);
      final askFirst = readBool(
        m['ask_first'],
        at.key('ask_first'),
        report,
        orElse: false,
      );
      final askIf =
          readAnswers(m['ask_if'], at.key('ask_if'), report) ?? const {};
      if (bank.containsKey(id) || pending.containsKey(id)) {
        report.error(at, 'question "$id" is listed twice');
        continue;
      }
      inBank.add(id);

      if (_contentKeys.any(m.containsKey)) {
        final home = definedAt[id];
        if (home != null && (home.file != file || home.where != at.where)) {
          report.error(
            at,
            'question "$id" is already defined in content/${home.file}: '
            'question ids are global, so define each once'
            '${home.file == 'redflags.yaml' ? ', and list only its id here' : ''}',
          );
          continue;
        }
        bank[id] = _readQuestion(m, id, at, askFirst: askFirst, askIf: askIf);
        continue;
      }

      // Listed by id: a shared question from redflags.yaml.
      if (shared[id] case final q?) {
        bank[id] = q.placed(at, askFirst: askFirst, askIf: askIf);
      } else if (definedAt[id] case final home?) {
        report.error(
          at,
          'question "$id" is defined in content/${home.file}; a question used '
          'by more than one presentation is defined once, in '
          'content/redflags.yaml',
        );
      } else if (!docs.containsKey('redflags.yaml')) {
        missing(
          at,
          'question "$id" is not defined here, and content/redflags.yaml, '
          'where shared questions are, is not there yet',
        );
        pending[id] = askFirst;
      } else {
        report.error(
          at,
          'unknown question "$id": define it here (text, label, answers) or '
          'as a shared question in content/redflags.yaml',
        );
      }
    }
    return (bank, pending);
  }

  /// `ask_if` names a question in the bank and one of its answers; a
  /// screening question waits only on screening questions; no loops.
  void _checkGates(Map<String, _Question> bank, Map<String, bool> pending) {
    for (final q in bank.values) {
      for (final MapEntry(key: gateId, value: answer) in q.askIf.entries) {
        final at = q.at.key('ask_if').key(gateId);
        if (gateId == q.id) {
          report.error(at, 'a question cannot wait on its own answer');
          continue;
        }
        if (pending.containsKey(gateId)) continue;
        final gate = bank[gateId];
        if (gate == null) {
          report.error(
            at,
            'question "$gateId" is not in this presentation\'s questions',
          );
        } else if (!gate.answers.contains(answer)) {
          report.error(
            at,
            '"$answer" is not an answer of "$gateId" (${gate.answers.join(', ')})',
          );
        } else if (q.askFirst && !gate.askFirst) {
          report.error(
            at,
            'screening question "${q.id}" (ask_first) waits on "$gateId", '
            'which is not ask_first: mark "$gateId" ask_first too',
          );
        }
      }
    }

    // Loops: depth-first, reporting each loop once.
    final state = <String, bool>{}; // false: on the path; true: done
    void visit(_Question q, List<String> path) {
      state[q.id] = false;
      for (final gateId in q.askIf.keys) {
        final gate = bank[gateId];
        if (gate == null || gateId == q.id) continue;
        switch (state[gateId]) {
          case false:
            final loop = [...path.skip(path.indexOf(gateId)), q.id, gateId];
            report.error(
              q.at.key('ask_if'),
              'ask_if loops back on itself: ${loop.join(' → ')}',
            );
          case null:
            visit(gate, [...path, q.id]);
          case true:
            break;
        }
      }
      state[q.id] = true;
    }

    for (final q in bank.values) {
      if (!state.containsKey(q.id)) visit(q, const []);
    }
  }

  List<_Row> _readEvidence(
    Object? value,
    Loc listAt,
    Map<String, _Question> bank,
    Set<String> pending,
    Set<String> causeIds,
  ) {
    final rows = <_Row>[];
    final list = readList(value, listAt, report) ?? const [];
    for (final (i, item) in list.indexed) {
      final at = listAt.item(i);
      final m = readMap(
        item,
        at,
        report,
        allowed: {'when', 'supports', 'rules_out'},
      );
      if (m == null) continue;
      final when = readAnswers(m['when'], at.key('when'), report);
      if (when == null) continue;
      if (when.isEmpty) {
        report.error(
          at.key('when'),
          'missing: a row with no "when" would apply to every patient',
        );
      }
      for (final MapEntry(key: qid, value: answer) in when.entries) {
        if (pending.contains(qid)) continue;
        final q = bank[qid];
        if (q == null) {
          report.error(
            at.key('when').key(qid),
            'question "$qid" is not in this presentation\'s questions',
          );
        } else if (!q.answers.contains(answer)) {
          report.error(
            at.key('when').key(qid),
            '"$answer" is not an answer of "$qid" (${q.answers.join(', ')})',
          );
        }
      }
      final supports = readIds(
        m['supports'],
        at.key('supports'),
        report,
        what: 'cause id',
      );
      final rulesOut = readIds(
        m['rules_out'],
        at.key('rules_out'),
        report,
        what: 'cause id',
      );
      for (final (key, ids) in [
        ('supports', supports),
        ('rules_out', rulesOut),
      ]) {
        for (final id in ids) {
          if (!causeIds.contains(id)) {
            report.error(at.key(key), 'unknown cause "$id"');
          }
        }
      }
      if (supports.isEmpty && rulesOut.isEmpty) {
        report.warning(
          at,
          'neither supports nor rules out a cause, so it does nothing',
        );
      }
      rows.add((when: when, supports: supports, rulesOut: rulesOut));
    }
    return rows;
  }

  /// Warns on a question that can rule out a cause but that no chain of
  /// button answers opens. The engine follows `ask_if` gates to any depth
  /// (#55): every gate on such a question's way, the questions its `ask_if`
  /// names, theirs, and so on, is open while the question could rule out a
  /// cause, so the buttons reach it by giving each gate the answer it is
  /// needed with. They can't when its way needs one gate answered two ways.
  /// Then it is asked only when extraction fills its gates. That errs on the
  /// cautious side, since the cause stays in, but the author should know.
  /// Unknown gates and loops are reported by [_checkGates].
  void _warnUnreachable(Map<String, _Question> bank, List<_Row> evidence) {
    final rulesOut = {
      for (final row in evidence)
        if (row.rulesOut.isNotEmpty) ...row.when.keys,
    };
    for (final q in bank.values) {
      if (!rulesOut.contains(q.id)) continue;
      // The answer each gate on q's way is needed with, to any depth. A gate
      // reached again with the same answer has been followed already, which
      // also ends a loop.
      final way = <String, String>{};
      String? clash;
      void follow(_Question question) {
        for (final MapEntry(key: gateId, value: answer)
            in question.askIf.entries) {
          final gate = bank[gateId];
          if (gate == null || clash != null) continue;
          switch (way[gateId]) {
            case null:
              way[gateId] = answer;
              follow(gate);
            case final other when other != answer:
              clash = '"$gateId" answered both "$other" and "$answer"';
            default:
              break;
          }
        }
      }

      follow(q);
      if (clash == null) continue;
      report.warning(
        q.at,
        'can rule out a cause, but no chain of button answers opens it: the '
        'gates on its way, followed through their own ask_if, need $clash, so '
        'it is asked only when Gemini fills its gates. Change the ask_if '
        'chain so each gate on its way is needed with one answer',
      );
    }
  }

  Map<String, Object?> _questionJson(_Question q) => {
    'id': q.id,
    'text': q.text,
    'label': q.label,
    'answers': [
      for (final a in q.answers) {'id': a, ...?vocab[a]?.json},
    ],
    if (q.watchFor.isNotEmpty) 'watch_for': q.watchFor,
    if (q.askFirst) 'ask_first': true,
    if (q.askIf.isNotEmpty) 'ask_if': q.askIf,
  };

  // Red flags, not-covered card, tips, directory, model.

  Map<String, Object?>? _readRedFlags() {
    const file = 'redflags.yaml';
    const at = Loc(file);
    final doc = docs[file];
    if (doc == null) {
      missing(at, 'missing: the red-flag list (R1)');
      return null;
    }
    final m = readMap(
      doc,
      at,
      report,
      allowed: {'reviewed_by', 'warning_signs', 'questions', 'rules'},
    );
    if (m == null) return null;
    final reviewer = readReviewer(
      m['reviewed_by'],
      at.key('reviewed_by'),
      report,
    );
    final pathwaysMissing = expectedPresentations.any(
      (id) => !docs.containsKey('pathways/$id.yaml'),
    );
    final listAt = at.key('rules');
    final list = readList(m['rules'], listAt, report) ?? const [];
    if (list.isEmpty) report.error(listAt, 'no red-flag rules (R1)');
    final ids = <String>{};
    final rules = <Map<String, Object?>>[];
    for (final (i, item) in list.indexed) {
      final r = readMap(
        item,
        listAt.entry(i, item),
        report,
        allowed: {'id', 'reason', 'when', 'patterns', 'age_bands'},
      );
      if (r == null) continue;
      final id = readId(
        r['id'],
        listAt.entry(i, item).key('id'),
        report,
        what: 'rule id',
      );
      final ruleAt = listAt.item(i, id);
      if (id != null && !ids.add(id)) {
        report.error(ruleAt, 'rule "$id" is listed twice');
      }
      final reason = readText(r['reason'], ruleAt.key('reason'), report);
      if (reason != null) {
        scans.add((at: ruleAt.key('reason'), text: reason, kinds: Scan.card));
      }
      final when =
          readAnswers(r['when'], ruleAt.key('when'), report) ?? const {};
      for (final MapEntry(key: qid, value: answer) in when.entries) {
        final whenAt = ruleAt.key('when').key(qid);
        final answers = questionAnswers[qid];
        if (answers == null) {
          if (pathwaysMissing) {
            missing(
              whenAt,
              'question "$qid" is not defined, and a pathway is not there yet',
            );
          } else {
            report.error(
              whenAt,
              'unknown question "$qid": no presentation or shared question defines it',
            );
          }
        } else if (!answers.contains(answer)) {
          report.error(
            whenAt,
            '"$answer" is not an answer of "$qid" (${answers.join(', ')})',
          );
        }
      }
      final patterns = _readPatterns(r['patterns'], ruleAt.key('patterns'));
      if (when.isEmpty && patterns.values.every((p) => p.isEmpty)) {
        report.error(
          ruleAt,
          'needs answers (when) or text patterns, or it can never fire',
        );
      }
      final lacking = [
        for (final lang in _synonymLanguages)
          if (!patterns.containsKey(lang)) lang,
      ];
      if (patterns.isNotEmpty && lacking.isNotEmpty) {
        report.warning(
          ruleAt.key('patterns'),
          'no ${lacking.join(', ')} patterns: a patient typing in that '
          'language never fires this rule (R3)',
        );
      }
      final ageBands = _readOneOf(
        r['age_bands'],
        ruleAt.key('age_bands'),
        _ageBands,
      );
      rules.add({
        'id': id,
        'reason': reason,
        if (when.isNotEmpty) 'when': when,
        if (patterns.isNotEmpty) 'patterns': patterns,
        if (ageBands.isNotEmpty) 'age_bands': ageBands,
      });
    }
    return {'reviewed_by': reviewer, 'rules': rules};
  }

  /// Raw-text patterns by language. A pattern with no letter or digit folds
  /// to nothing, and the matcher drops it, so the rule could never fire on
  /// it (R3): an error here.
  Map<String, List<String>> _readPatterns(Object? value, Loc at) {
    if (value == null) return const {};
    final m = readMap(value, at, report, allowed: _synonymLanguages);
    if (m == null) return const {};
    final patterns = <String, List<String>>{};
    for (final MapEntry(key: lang, value: list) in m.entries) {
      if (!_synonymLanguages.contains(lang)) continue;
      final items = readList(list, at.key(lang), report) ?? const [];
      final kept = <String>[];
      for (final (i, item) in items.indexed) {
        if (item is! String) {
          report.error(at.key(lang).item(i), 'expected text');
        } else if (normalizeForMatching(item).isEmpty) {
          report.error(
            at.key(lang).item(i),
            'pattern "$item" has no letter or digit, so it can never match (R3)',
          );
        } else {
          kept.add(item);
        }
      }
      if (kept.isNotEmpty) patterns[lang] = kept;
    }
    return patterns;
  }

  Map<String, Object?>? _readNotCovered() {
    const file = 'not-covered.yaml';
    const at = Loc(file);
    final doc = docs[file];
    if (doc == null) {
      missing(at, 'missing: the not-covered card (C10)');
      return null;
    }
    final m = readMap(
      doc,
      at,
      report,
      allowed: {
        'reviewed_by',
        'band',
        'service',
        'likely_test',
        'tests',
        'warning_signs',
      },
    );
    if (m == null) return null;
    final reviewer = readReviewer(
      m['reviewed_by'],
      at.key('reviewed_by'),
      report,
    );
    final band = _readBand(m['band'], at.key('band'));
    final service = _readService(m['service'], at.key('service'));
    Map<String, String>? test;
    if (m['likely_test'] != null) {
      if (readId(
            m['likely_test'],
            at.key('likely_test'),
            report,
            what: 'test id',
          )
          case final t?) {
        test = _useTest(t, at.key('likely_test'));
      }
    }
    // The card shows every warning sign defined in this file, in order;
    // _readDefinitions has checked each one.
    final ids = [
      if (m['warning_signs'] case final List<Object?> list)
        for (final item in list)
          if (item case {'id': final String id}) id,
    ];
    if (ids.isEmpty) {
      report.error(
        at.key('warning_signs'),
        'missing: the not-covered card shows at least one warning sign (C10, D6)',
      );
    }
    usedSigns.addAll(ids);
    return {
      'reviewed_by': reviewer,
      'band': band,
      'service': service,
      'likely_test': ?test,
      'warning_signs': [for (final id in ids) ?signs[id]?.text],
    };
  }

  (List<Map<String, Object?>>, List<Map<String, Object?>>) _readTips() {
    final topics = <Map<String, Object?>>[];
    final tips = <Map<String, Object?>>[];
    final ids = <String>{};
    for (final MapEntry(key: file, value: doc) in docsIn('tips')) {
      final at = Loc(file);
      final m = readMap(doc, at, report, allowed: {'topic', 'label', 'tips'});
      if (m == null) continue;
      final topic = readId(
        m['topic'],
        at.key('topic'),
        report,
        what: 'topic id',
      );
      if (topic != null && topic != stem(file)) {
        report.error(
          at.key('topic'),
          'is "$topic"; it must match the file name, "${stem(file)}"',
        );
      }
      final label = readText(m['label'], at.key('label'), report);
      topics.add({'id': topic, 'label': label});
      final listAt = at.key('tips');
      final list = readList(m['tips'], listAt, report) ?? const [];
      if (list.isEmpty) report.error(listAt, 'no tips');
      for (final (i, item) in list.indexed) {
        final t = readMap(
          item,
          listAt.entry(i, item),
          report,
          allowed: {'id', 'title', 'summary', 'body', 'source', 'published'},
        );
        if (t == null) continue;
        final id = readId(
          t['id'],
          listAt.entry(i, item).key('id'),
          report,
          what: 'tip id',
        );
        final tipAt = listAt.item(i, id);
        if (id != null && !ids.add(id)) {
          report.error(tipAt, 'tip "$id" is defined twice');
        }
        final title = readText(t['title'], tipAt.key('title'), report);
        final summary = readText(t['summary'], tipAt.key('summary'), report);
        final body = t['body'] == null
            ? null
            : readText(t['body'], tipAt.key('body'), report);
        final source = readText(t['source'], tipAt.key('source'), report);
        final published = readDate(
          t['published'],
          tipAt.key('published'),
          report,
        );
        for (final (key, text) in [
          ('title', title),
          ('summary', summary),
          ('body', body),
        ]) {
          if (text != null) {
            scans.add((at: tipAt.key(key), text: text, kinds: Scan.tip));
          }
        }
        tips.add({
          'id': id,
          'topic': topic,
          'title': title,
          'summary': summary,
          'body': ?body,
          'source': source,
          'published': published,
        });
      }
    }
    return (topics, tips);
  }

  List<Map<String, Object?>> _readDirectory() {
    final columns = [
      'id',
      for (final c in _textColumns)
        for (final lang in languages) '${c}_$lang',
      'service_types',
      'free',
      'last_updated',
      'synthetic',
    ];
    const optional = ['maps_url', 'lat', 'lng'];
    final rows = <Map<String, Object?>>[];
    final ids = <String>{};
    final files = docsIn('directory').toList();
    if (files.isEmpty) {
      missing(
        const Loc('directory/'),
        'no directory file: the emergency card would list no facilities (E1, D5)',
      );
    }
    for (final MapEntry(key: file, value: doc) in files) {
      final district = readId(
        stem(file),
        Loc(file),
        report,
        what: 'district (the file name)',
      );
      if (doc is! Map<String, Object?>) continue;
      final header = (doc['columns'] as List).cast<String>();
      final headerAt = Loc(file, 'header');
      var ok = true;
      for (final c in header) {
        if (!columns.contains(c) && !optional.contains(c)) {
          report.error(headerAt, 'unknown column "$c"');
          ok = false;
        }
      }
      for (final c in columns) {
        if (!header.contains(c)) {
          report.error(headerAt, 'missing column "$c"');
          ok = false;
        }
      }
      if (!ok) continue;
      for (final (i, row)
          in (doc['rows'] as List).cast<Map<String, String>>().indexed) {
        final rawId = row['id']!.trim();
        final rowAt = Loc(
          file,
          'row ${i + 1}${rawId.isEmpty ? '' : ' ($rawId)'}',
        );
        final id = readId(rawId, rowAt.key('id'), report, what: 'facility id');
        if (id != null && !ids.add(id)) {
          report.error(rowAt, 'facility "$id" is listed twice');
        }
        final texts = <String, Map<String, String>>{};
        for (final c in _textColumns) {
          final text = {
            for (final lang in languages) lang: row['${c}_$lang']!.trim(),
          };
          for (final lang in languages) {
            if (isBlank(text[lang])) {
              report.error(rowAt.key('${c}_$lang'), 'no $lang text (L1)');
            }
          }
          texts[c] = text;
        }
        final serviceTypes = [
          for (final s in row['service_types']!.split(';'))
            if (s.trim().isNotEmpty)
              ?readId(
                s.trim(),
                rowAt.key('service_types'),
                report,
                what: 'service type',
              ),
        ];
        if (serviceTypes.isEmpty) {
          report.error(
            rowAt.key('service_types'),
            'missing: list service types separated by ;',
          );
        }
        offeredServices.addAll(serviceTypes);
        final mapsUrl = row['maps_url']?.trim() ?? '';
        if (mapsUrl.isNotEmpty && !mapsUrl.startsWith('https://')) {
          report.error(rowAt.key('maps_url'), 'expected an https:// link');
        }
        final (lat, lng) = _coordinates(row, rowAt);
        rows.add({
          'id': id,
          'district': district,
          'name': texts['name'],
          'service_types': serviceTypes,
          'clinic_days': texts['clinic_days'],
          'hours': texts['hours'],
          'services': texts['services'],
          'bring': texts['bring'],
          'free': _csvBool(row['free']!, rowAt.key('free')),
          if (mapsUrl.isNotEmpty) 'maps_url': mapsUrl,
          'last_updated': readDate(
            row['last_updated']!.trim(),
            rowAt.key('last_updated'),
            report,
          ),
          'synthetic': _csvBool(row['synthetic']!, rowAt.key('synthetic')),
          'lat': ?lat,
          'lng': ?lng,
        });
      }
    }
    return rows;
  }

  /// A directory row's `lat` and `lng` (#215): decimal degrees, both or
  /// neither, inside Sri Lanka's bounds. The app sorts places by distance
  /// from the phone with them; a row with neither comes after the rest.
  (double?, double?) _coordinates(Map<String, String> row, Loc rowAt) {
    final lat = row['lat']?.trim() ?? '';
    final lng = row['lng']?.trim() ?? '';
    if (lat.isEmpty && lng.isEmpty) return (null, null);
    if (lat.isEmpty || lng.isEmpty) {
      report.error(
        rowAt.key(lat.isEmpty ? 'lat' : 'lng'),
        'give both lat and lng, or neither',
      );
      return (null, null);
    }
    double? read(String value, String key, double min, double max) {
      final number = double.tryParse(value);
      if (number == null || !number.isFinite || number < min || number > max) {
        report.error(
          rowAt.key(key),
          'expected a number from $min to $max (Sri Lanka), got "$value"',
        );
        return null;
      }
      return number;
    }

    final a = read(lat, 'lat', 5.8, 9.9);
    final b = read(lng, 'lng', 79.5, 82.0);
    return a == null || b == null ? (null, null) : (a, b);
  }

  bool? _csvBool(String value, Loc at) {
    switch (value.trim().toLowerCase()) {
      case 'true':
        return true;
      case 'false':
        return false;
    }
    report.error(at, 'expected true or false, got "$value"');
    return null;
  }

  /// `model/model.yaml`, copied unchanged: the request builder adds the
  /// per-question enums for each request.
  Map<String, Object?>? _readModel() {
    const file = 'model/model.yaml';
    const at = Loc(file);
    final doc = docs[file];
    if (doc == null) {
      missing(
        at,
        'missing: the extraction prompt and schema (C5); without them every '
        'typed or spoken answer fails',
      );
      return null;
    }
    if (doc is! Map<String, Object?>) {
      report.error(
        at,
        'expected a mapping with version, prompt and response_schema',
      );
      return null;
    }
    for (final key in ['version', 'prompt']) {
      if (doc[key] case final String s when s.trim().isNotEmpty) continue;
      report.error(at.key(key), 'missing: expected text');
    }
    if (doc['response_schema'] is! Map<String, Object?>) {
      report.error(
        at.key('response_schema'),
        'missing: expected a JSON Schema object',
      );
    }
    return doc;
  }

  // Checks across files.

  /// Every service a card can name has a directory row, or the card lists no
  /// facilities and nothing warns (D5).
  void _checkServices() {
    if (docsIn('directory').isEmpty) return; // reported as missing
    for (final MapEntry(key: service, value: at) in needServices.entries) {
      if (!offeredServices.contains(service)) {
        report.error(
          at,
          'no directory row offers service "$service": the card would list no facilities (D5)',
        );
      }
    }
    if (!offeredServices.contains(emergencyService)) {
      report.error(
        const Loc('directory/'),
        'no directory row offers "$emergencyService", the emergency card\'s '
        'service: it would list no facilities (E1, D5)',
      );
    }
  }

  void _checkUnused() {
    for (final MapEntry(key: value, value: v) in vocab.entries) {
      if (!usedVocab.contains(value)) {
        report.warning(
          v.at,
          'answer value "$value" is not used by any question',
        );
      }
    }
    for (final (defs, used, what) in [
      (signs, usedSigns, 'warning sign'),
      (tests, usedTests, 'test'),
    ]) {
      for (final MapEntry(key: id, value: def) in defs.entries) {
        if (!used.contains(id)) {
          report.warning(def.at, '$what "$id" is not used');
        }
      }
    }
    for (final q in shared.values) {
      if (!inBank.contains(q.id)) {
        report.warning(
          q.at,
          'shared question "${q.id}" is in no presentation\'s questions, so it is never asked',
        );
      }
    }
  }

  void _scan() {
    final terms = banned;
    if (terms == null) return;
    for (final item in scans) {
      for (final kind in item.kinds) {
        for (final lang in languages) {
          final hit = terms.find(kind, item.text[lang]!);
          if (hit == null) continue;
          report.error(
            item.at,
            'the $lang text ${kind.does} ("$hit"): ${kind.rule}',
          );
          break;
        }
      }
    }
  }
}
