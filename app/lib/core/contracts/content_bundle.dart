/// The content bundle: `app/assets/content.json`, written by `tools/bundle`
/// from the reviewed YAML and CSV in `content/` (T1, V1).
///
/// These classes are the JSON contract between the bundler and the app.
/// `test/fixtures/content_sample.json` is a complete example. Keys are
/// snake_case; a [LocalizedText] is always `{"en", "si", "ta"}`.
///
/// ```text
/// {
///   "content_version": "2026-12-06.1",
///   "redflags": {
///     "reviewed_by": "…",
///     "rules": [{
///       "id", "reason": text,
///       "when": {question_id: answer},          // all must hold
///       "patterns": {"en"|"si"|"ta"|"romanised": [string]}, // raw-text match
///                                               // at least one of when and patterns
///       "age_bands": [age band]                 // absent or empty: every band (R5)
///     }]
///   },
///   "presentations": [{
///     "presentation": id, "reviewed_by": "…", "show_possible_causes": false,
///     "label": text, "hint": text,              // the home screen choice
///     "question_cap": int,                      // C11
///     "differentials": [{
///       "id", "label": text,                    // the disease's name: causes of one
///                                               // disease share it (D9)
///       "must_not_miss": bool, "band", "service",
///       "likely_test": text?, "warning_signs": [text],
///       "applies_to": {"age_bands": [..], "sex": [..]}   // absent or empty: everyone
///     }],
///     "other_common_causes": [text]?,           // names only, shown after the causes' (D9)
///     "questions": [{
///       "id", "text": text, "label": text,      // label: short form for the check screen
///       "answers": [{"id", "label": text, "synonyms": {lang: [string]}?}],
///       "watch_for": [text]?,
///       "ask_first": false,                     // screening question, asked before the rest
///       "ask_if": {question_id: answer}?        // all must hold before it is asked
///     }],
///     "evidence": [{"when": {question_id: answer},     // required, never empty
///                   "supports": [id], "rules_out": [id]}]
///   }],
///   "not_covered": {"reviewed_by": "…", "band", "service", "likely_test": text?,
///                   "warning_signs": [text]},
///   "tip_topics": [{"id", "label": text}],
///   "tips": [{"id", "topic", "title": text, "summary": text, "body": text?,
///             "source": text, "published": "YYYY-MM-DD"}],
///   "directory": [{"id", "district", "name": text, "service_types": [service],
///                  "clinic_days": text, "hours": text, "services": text, "bring": text,
///                  "free": bool, "maps_url": string?, "last_updated": "YYYY-MM-DD",
///                  "synthetic": bool}],
///   "model": {"version", "prompt", "response_schema": {…}},  // optional until T10
///   "banned_terms": {                           // content/banned-terms.yaml (D3), as written there
///     "conditions"|"conclusions"|"medicines"|"doses"|"diet_and_fluids":
///       {"terms": [string], "patterns": [string]}   // all five lists, both keys in each, no other key
///   }                                           // anything else reads as no "banned_terms" at all
/// }
/// ```
///
/// A presentation in the bundle is never [Presentation.aiWritten]: no key
/// sets it.
///
/// Change this file only in a PR labelled `contract-change`.
library;

import 'common.dart';

class ContentBundle {
  const ContentBundle({
    required this.contentVersion,
    required this.redFlags,
    required this.presentations,
    required this.notCovered,
    this.tipTopics = const [],
    this.tips = const [],
    this.directory = const [],
    this.model,
    this.bannedTerms,
  });

  /// Throws [FormatException] when a required field is missing or malformed.
  factory ContentBundle.fromJson(Map<String, Object?> json) => ContentBundle(
    contentVersion: _string(json, 'content_version'),
    redFlags: RedFlags.fromJson(_object(json['redflags'])),
    presentations: _list(json['presentations'], Presentation.fromJson),
    notCovered: NotCoveredContent.fromJson(_object(json['not_covered'])),
    tipTopics: _list(json['tip_topics'], TipTopic.fromJson),
    tips: _list(json['tips'], Tip.fromJson),
    directory: _list(json['directory'], Facility.fromJson),
    model: json['model'] == null
        ? null
        : ModelSpec.fromJson(_object(json['model'])),
    bannedTerms: BannedTermLists.ifReadable(json['banned_terms']),
  );

  final String contentVersion;
  final RedFlags redFlags;
  final List<Presentation> presentations;

  /// The card for answers no presentation covers (C10, D1).
  final NotCoveredContent notCovered;
  final List<TipTopic> tipTopics;
  final List<Tip> tips;
  final List<Facility> directory;
  final ModelSpec? model;

  /// The lists of `content/banned-terms.yaml` (D3), which `tools/bundle`
  /// scans reviewed card text with. The app scans a Gemini-written table
  /// with the same lists before any word of it is shown (#161, #167). Null
  /// when the bundle has none, or has lists that cannot be read in full
  /// ([BannedTermLists.ifReadable]): then no such table is asked for,
  /// because a missing list, or half of one, must not pass for a whole one.
  /// That is the one malformed part of a bundle [ContentBundle.fromJson]
  /// does not throw on: the rest of the app needs none of it.
  final BannedTermLists? bannedTerms;

  Presentation? presentation(String id) {
    for (final p in presentations) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class RedFlags {
  const RedFlags({required this.reviewedBy, required this.rules});

  factory RedFlags.fromJson(Map<String, Object?> json) => RedFlags(
    reviewedBy: _reviewedBy(json),
    rules: _list(json['rules'], RedFlagRule.fromJson),
  );

  final String reviewedBy;
  final List<RedFlagRule> rules;
}

/// One clinician-authored red flag (R1, R3, R5).
class RedFlagRule {
  const RedFlagRule({
    required this.id,
    required this.reason,
    this.when = const {},
    this.patterns = const {},
    this.ageBands = const {},
  });

  factory RedFlagRule.fromJson(Object? json) {
    final j = _object(json);
    final rule = RedFlagRule(
      id: _string(j, 'id'),
      reason: LocalizedText.fromJson(j['reason']),
      when: _answers(j['when']),
      patterns: _stringLists(j['patterns']),
      ageBands: _set(j['age_bands'], AgeBand.fromJson),
    );
    if (rule.when.isEmpty && rule.patterns.values.every((p) => p.isEmpty)) {
      throw FormatException(
        'Red flag ${rule.id} has neither "when" nor "patterns"',
      );
    }
    return rule;
  }

  final String id;

  /// What the patient told us, for the emergency card, e.g. "bleeding gums".
  final LocalizedText reason;

  /// Answers that together trigger the rule: question id to answer id. An
  /// empty map never matches answers: the rule is text-only.
  final Map<String, String> when;

  /// Raw-text patterns keyed by `en`, `si`, `ta` and `romanised`.
  final Map<String, List<String>> patterns;

  /// Bands the rule applies to; empty means every band.
  final Set<AgeBand> ageBands;

  bool appliesTo(AgeBand band) => ageBands.isEmpty || ageBands.contains(band);
}

/// One presentation's differential table and question bank (T1, T2).
class Presentation {
  const Presentation({
    required this.id,
    required this.reviewedBy,
    required this.label,
    required this.hint,
    required this.questionCap,
    required this.differentials,
    required this.questions,
    required this.evidence,
    this.showPossibleCauses = false,
    this.otherCommonCauses = const [],
    this.aiWritten = false,
  });

  /// Never [aiWritten]: no key in the bundle sets it.
  factory Presentation.fromJson(Object? json) {
    final j = _object(json);
    return Presentation(
      id: _string(j, 'presentation'),
      reviewedBy: _reviewedBy(j),
      showPossibleCauses: j['show_possible_causes'] == true,
      label: LocalizedText.fromJson(j['label']),
      hint: LocalizedText.fromJson(j['hint']),
      questionCap: _int(j, 'question_cap'),
      differentials: _list(j['differentials'], Differential.fromJson),
      otherCommonCauses: _list(
        j['other_common_causes'],
        LocalizedText.fromJson,
      ),
      questions: _list(j['questions'], Question.fromJson),
      evidence: _list(j['evidence'], Evidence.fromJson),
    );
  }

  final String id;
  final String reviewedBy;

  /// Whether the card may show the possible-causes line (D9). Off by default.
  final bool showPossibleCauses;

  /// Names of other common causes of this presentation that the table does
  /// not test for (D9). The card builder shows them in the possible-causes
  /// line after the names of the causes left, to three names in all, and
  /// never without one of those. They are names only: no question, band,
  /// service, likely test or warning sign depends on one, and the engine
  /// never picks or returns one. The bundler keeps each different, in every
  /// language, from every cause's [Differential.label]. Empty by default,
  /// and then the line shows the causes' names alone.
  final List<LocalizedText> otherCommonCauses;

  /// True only for a table Gemini wrote for one patient's problem (#161).
  /// Its questions that are not `ask_first`, every cause's label and every
  /// cause's warning signs are then a model's words, in one language, which
  /// no clinician and no translator has read; its `ask_first` questions are
  /// still the reviewed screening questions. Wherever such words show, the
  /// screen says that AI wrote them and no doctor has checked them, and the
  /// card builder keeps them apart from reviewed text
  /// (`OutcomeCard.aiWarningSigns`). False for every presentation in the
  /// bundle.
  final bool aiWritten;

  /// The home screen choice, e.g. "Fever or chills".
  final LocalizedText label;
  final LocalizedText hint;

  /// Most questions to ask before routing to the most cautious band (C11).
  final int questionCap;
  final List<Differential> differentials;
  final List<Question> questions;
  final List<Evidence> evidence;

  Question? question(String id) {
    for (final q in questions) {
      if (q.id == id) return q;
    }
    return null;
  }

  Differential? differential(String id) {
    for (final d in differentials) {
      if (d.id == id) return d;
    }
    return null;
  }
}

/// A possible cause behind a presentation. Its [label] is shown only in the
/// possible-causes line (D9), never as a conclusion (D3).
///
/// The [label] is the name of the disease, and a table may split one disease
/// into several causes, one for each band it can have. Those causes share
/// one label, and the line shows a name once. The bundler checks that two
/// causes of a presentation have either the same label, written the same in
/// en, si and ta, or labels that differ in all three, so [LocalizedText]
/// equality decides whether two causes have one name.
class Differential {
  const Differential({
    required this.id,
    required this.label,
    required this.band,
    required this.service,
    required this.warningSigns,
    this.mustNotMiss = false,
    this.likelyTest,
    this.ageBands = const {},
    this.sexes = const {},
  });

  factory Differential.fromJson(Object? json) {
    final j = _object(json);
    final appliesTo = j['applies_to'] == null
        ? const <String, Object?>{}
        : _object(j['applies_to']);
    return Differential(
      id: _string(j, 'id'),
      label: LocalizedText.fromJson(j['label']),
      mustNotMiss: j['must_not_miss'] == true,
      band: UrgencyBand.fromJson(_string(j, 'band')),
      service: _string(j, 'service'),
      likelyTest: j['likely_test'] == null
          ? null
          : LocalizedText.fromJson(j['likely_test']),
      warningSigns: _list(j['warning_signs'], LocalizedText.fromJson),
      ageBands: _set(appliesTo['age_bands'], AgeBand.fromJson),
      sexes: _set(appliesTo['sex'], Sex.fromJson),
    );
  }

  final String id;
  final LocalizedText label;
  final bool mustNotMiss;
  final UrgencyBand band;

  /// Service type, matched against [Facility.serviceTypes], e.g. `opd`, `etu`.
  final String service;
  final LocalizedText? likelyTest;
  final List<LocalizedText> warningSigns;

  /// Who the cause applies to; an empty set means everyone.
  final Set<AgeBand> ageBands;
  final Set<Sex> sexes;

  bool appliesTo(AgeBand band, Sex sex) =>
      (ageBands.isEmpty || ageBands.contains(band)) &&
      (sexes.isEmpty || sexes.contains(sex));
}

class Question {
  const Question({
    required this.id,
    required this.text,
    required this.label,
    required this.answers,
    this.watchFor = const [],
    this.askFirst = false,
    this.askIf = const {},
  });

  factory Question.fromJson(Object? json) {
    final j = _object(json);
    return Question(
      id: _string(j, 'id'),
      text: LocalizedText.fromJson(j['text']),
      label: LocalizedText.fromJson(j['label']),
      answers: _list(j['answers'], AnswerOption.fromJson),
      watchFor: _list(j['watch_for'], LocalizedText.fromJson),
      askFirst: j['ask_first'] == true,
      askIf: _answers(j['ask_if']),
    );
  }

  final String id;

  /// The question as asked.
  final LocalizedText text;

  /// Short form for the check screen and the doctor summary, e.g. "How long".
  final LocalizedText label;

  /// The fixed answers; these are the buttons (C2).
  final List<AnswerOption> answers;

  /// Warning signs listed under the question ("tell us straight away if …").
  final List<LocalizedText> watchFor;

  /// A screening question, e.g. a red-flag check the clinician wants asked by
  /// button so the offline path covers it. Asked before any other question,
  /// in file order, unless already answered.
  final bool askFirst;

  /// Asked only when every answer here holds: question id to answer id.
  final Map<String, String> askIf;

  AnswerOption? answer(String id) {
    for (final a in answers) {
      if (a.id == id) return a;
    }
    return null;
  }
}

class AnswerOption {
  const AnswerOption({
    required this.id,
    required this.label,
    this.synonyms = const {},
  });

  factory AnswerOption.fromJson(Object? json) {
    final j = _object(json);
    return AnswerOption(
      id: _string(j, 'id'),
      label: LocalizedText.fromJson(j['label']),
      synonyms: _stringLists(j['synonyms']),
    );
  }

  final String id;
  final LocalizedText label;

  /// Other ways people say it, keyed by `en`, `si`, `ta` and `romanised`;
  /// used in the model prompt (C4).
  final Map<String, List<String>> synonyms;
}

/// When every answer in [when] is given, the [supports] causes gain a point
/// and the [rulesOut] causes are dropped.
class Evidence {
  const Evidence({
    required this.when,
    this.supports = const [],
    this.rulesOut = const [],
  });

  /// A row with no `when` would apply to every patient, so it is an error.
  factory Evidence.fromJson(Object? json) {
    final j = _object(json);
    final when = _answers(j['when']);
    if (when.isEmpty) {
      throw const FormatException('Evidence row needs a non-empty "when"');
    }
    return Evidence(
      when: when,
      supports: _list(j['supports'], _asString),
      rulesOut: _list(j['rules_out'], _asString),
    );
  }

  final Map<String, String> when;
  final List<String> supports;
  final List<String> rulesOut;
}

/// Reviewed clinical text like a presentation, so it needs a reviewer (T2).
class NotCoveredContent {
  const NotCoveredContent({
    required this.reviewedBy,
    required this.band,
    required this.service,
    required this.warningSigns,
    this.likelyTest,
  });

  factory NotCoveredContent.fromJson(Map<String, Object?> json) =>
      NotCoveredContent(
        reviewedBy: _reviewedBy(json),
        band: UrgencyBand.fromJson(_string(json, 'band')),
        service: _string(json, 'service'),
        likelyTest: json['likely_test'] == null
            ? null
            : LocalizedText.fromJson(json['likely_test']),
        warningSigns: _list(json['warning_signs'], LocalizedText.fromJson),
      );

  final String reviewedBy;
  final UrgencyBand band;
  final String service;
  final LocalizedText? likelyTest;
  final List<LocalizedText> warningSigns;
}

class TipTopic {
  const TipTopic({required this.id, required this.label});

  factory TipTopic.fromJson(Object? json) {
    final j = _object(json);
    return TipTopic(
      id: _string(j, 'id'),
      label: LocalizedText.fromJson(j['label']),
    );
  }

  final String id;
  final LocalizedText label;
}

/// An approved health tip (H1–H3).
class Tip {
  const Tip({
    required this.id,
    required this.topic,
    required this.title,
    required this.summary,
    required this.source,
    required this.published,
    this.body,
  });

  factory Tip.fromJson(Object? json) {
    final j = _object(json);
    return Tip(
      id: _string(j, 'id'),
      topic: _string(j, 'topic'),
      title: LocalizedText.fromJson(j['title']),
      summary: LocalizedText.fromJson(j['summary']),
      body: j['body'] == null ? null : LocalizedText.fromJson(j['body']),
      source: LocalizedText.fromJson(j['source']),
      published: _date(j, 'published'),
    );
  }

  final String id;

  /// A [TipTopic.id].
  final String topic;
  final LocalizedText title;
  final LocalizedText summary;
  final LocalizedText? body;
  final LocalizedText source;
  final DateTime published;
}

/// A directory row (F1–F3). The only source of facility details (D5).
class Facility {
  const Facility({
    required this.id,
    required this.district,
    required this.name,
    required this.serviceTypes,
    required this.clinicDays,
    required this.hours,
    required this.services,
    required this.bring,
    required this.free,
    required this.lastUpdated,
    required this.synthetic,
    this.mapsUrl,
    this.lat,
    this.lng,
  });

  factory Facility.fromJson(Object? json) {
    final j = _object(json);
    return Facility(
      id: _string(j, 'id'),
      district: _string(j, 'district'),
      name: LocalizedText.fromJson(j['name']),
      serviceTypes: _list(j['service_types'], _asString),
      clinicDays: LocalizedText.fromJson(j['clinic_days']),
      hours: LocalizedText.fromJson(j['hours']),
      services: LocalizedText.fromJson(j['services']),
      bring: LocalizedText.fromJson(j['bring']),
      free: _bool(j, 'free'),
      mapsUrl: _optionalString(j, 'maps_url'),
      lastUpdated: _date(j, 'last_updated'),
      synthetic: _bool(j, 'synthetic'),
      lat: _optionalDouble(j, 'lat'),
      lng: _optionalDouble(j, 'lng'),
    );
  }

  final String id;
  final String district;
  final LocalizedText name;
  final List<String> serviceTypes;
  final LocalizedText clinicDays;
  final LocalizedText hours;
  final LocalizedText services;
  final LocalizedText bring;
  final bool free;
  final String? mapsUrl;

  /// Shown wherever the row is shown (F2).
  final DateTime lastUpdated;

  /// Synthetic rows are labelled as such on screen (F3).
  final bool synthetic;

  /// Where the place is, in decimal degrees, or both null (#215). Only the
  /// app reads them, to put the place nearest the phone first; they are
  /// from OpenStreetMap and not checked on the ground.
  final double? lat;
  final double? lng;
}

/// The extraction prompt and response schema (C5), from `content/model/`.
class ModelSpec {
  const ModelSpec({
    required this.version,
    required this.prompt,
    required this.responseSchema,
  });

  factory ModelSpec.fromJson(Map<String, Object?> json) => ModelSpec(
    version: _string(json, 'version'),
    prompt: _string(json, 'prompt'),
    responseSchema: _object(json['response_schema']),
  );

  final String version;
  final String prompt;
  final Map<String, Object?> responseSchema;
}

/// The five lists of `content/banned-terms.yaml` (D3), each as that file
/// writes it. The file's header says how a term and a pattern match.
class BannedTermLists {
  const BannedTermLists({
    required this.conditions,
    required this.conclusions,
    required this.medicines,
    required this.doses,
    required this.dietAndFluids,
  });

  /// Every list must be there, and no other: a list left out, or one this
  /// class does not know, would turn its check off in silence. The same
  /// holds inside each list ([BannedTermList.fromJson]).
  factory BannedTermLists.fromJson(Map<String, Object?> json) {
    const keys = {
      'conditions',
      'conclusions',
      'medicines',
      'doses',
      'diet_and_fluids',
    };
    for (final key in json.keys) {
      if (!keys.contains(key)) {
        throw FormatException('Unknown banned-terms list', key);
      }
    }
    BannedTermList list(String key) =>
        BannedTermList.fromJson(_object(json[key]));
    return BannedTermLists(
      conditions: list('conditions'),
      conclusions: list('conclusions'),
      medicines: list('medicines'),
      doses: list('doses'),
      dietAndFluids: list('diet_and_fluids'),
    );
  }

  /// A bundle's `banned_terms`, or null when it has none or it cannot be
  /// read in full ([BannedTermLists.fromJson] throws).
  ///
  /// Null, not an error, so that a bundle with lists the app cannot read
  /// still loads: the reviewed checks, the emergency card and the 1990
  /// button need none of them. What it costs is the Gemini-written table
  /// (#161), which is never asked for without every list: text is scanned
  /// with all five or not shown at all, never with half a list.
  static BannedTermLists? ifReadable(Object? json) {
    if (json is! Map<String, Object?>) return null;
    try {
      return BannedTermLists.fromJson(json);
    } on FormatException {
      return null;
    }
  }

  /// Names of conditions. Card text never holds one; only the names in the
  /// possible-causes line may (D3, D9).
  final BannedTermList conditions;

  /// Wording that states a conclusion, such as "diagnosis" or a percentage.
  final BannedTermList conclusions;
  final BannedTermList medicines;
  final BannedTermList doses;
  final BannedTermList dietAndFluids;
}

/// One list of `content/banned-terms.yaml`: its terms and its patterns
/// (regular expressions), both as written there.
class BannedTermList {
  const BannedTermList({this.terms = const [], this.patterns = const []});

  /// Both keys must be there, each a list of strings, and no other key: a
  /// key left out or misspelt would turn that part of the scan off in
  /// silence. `tools/bundle` always writes both, empty when the file has
  /// none.
  factory BannedTermList.fromJson(Map<String, Object?> json) {
    for (final key in json.keys) {
      if (key != 'terms' && key != 'patterns') {
        throw FormatException('Unknown key in a banned-terms list', key);
      }
    }
    List<String> strings(String key) => switch (json[key]) {
      final List<Object?> items => [for (final item in items) _asString(item)],
      final v => throw FormatException('Expected "$key" to be a list', v),
    };
    return BannedTermList(
      terms: strings('terms'),
      patterns: strings('patterns'),
    );
  }

  final List<String> terms;
  final List<String> patterns;
}

Map<String, Object?> _object(Object? json) => json is Map<String, Object?>
    ? json
    : throw FormatException('Expected an object', json);

String _asString(Object? json) =>
    json is String ? json : throw FormatException('Expected a string', json);

String _string(Map<String, Object?> json, String key) => switch (json[key]) {
  final String s => s,
  final v => throw FormatException('Expected "$key" to be a string', v),
};

String? _optionalString(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      null => null,
      final String s => s,
      final v => throw FormatException('Expected "$key" to be a string', v),
    };

double? _optionalDouble(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      null => null,
      final num n => n.toDouble(),
      final other => throw FormatException(
        '"$key": expected a number, got $other',
      ),
    };

int _int(Map<String, Object?> json, String key) => switch (json[key]) {
  final int i => i,
  final v => throw FormatException('Expected "$key" to be an integer', v),
};

bool _bool(Map<String, Object?> json, String key) => switch (json[key]) {
  final bool b => b,
  final v => throw FormatException('Expected "$key" to be true or false', v),
};

DateTime _date(Map<String, Object?> json, String key) {
  final value = _string(json, key);
  return DateTime.tryParse(value) ??
      (throw FormatException('Expected "$key" to be a date', value));
}

/// An unreviewed file is never served (T2): `reviewed_by` must be filled in.
String _reviewedBy(Map<String, Object?> json) => switch (json['reviewed_by']) {
  final String s when s.trim().isNotEmpty => s,
  final v => throw FormatException(
    'Expected "reviewed_by" to name a reviewer',
    v,
  ),
};

List<T> _list<T>(Object? json, T Function(Object?) read) => switch (json) {
  null => <T>[],
  final List<Object?> items => [for (final item in items) read(item)],
  _ => throw FormatException('Expected a list', json),
};

Set<T> _set<T>(Object? json, T Function(String) read) =>
    _list(json, (e) => read(_asString(e))).toSet();

Map<String, String> _answers(Object? json) => json == null
    ? const {}
    : _object(json)
          .map((question, answer) => MapEntry(question, _asString(answer)));

Map<String, List<String>> _stringLists(Object? json) => json == null
    ? const {}
    : _object(json).map((key, items) => MapEntry(key, _list(items, _asString)));
