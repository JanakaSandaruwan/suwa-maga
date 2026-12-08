/// Small differential tables for engine and card tests. Test text only, not
/// clinical content.
library;

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

LocalizedText text(String en) =>
    LocalizedText(en: en, si: '[si] $en', ta: '[ta] $en');

/// A cause. Its label is `Label <id>`, a name of its own, unless [name] is
/// given: causes of one disease share a name (D9).
Differential cause(
  String id, {
  String? name,
  UrgencyBand band = UrgencyBand.seeDoctorSoon,
  String service = 'opd',
  bool mustNotMiss = false,
  String? test,
  List<String>? signs,
  Set<AgeBand> ageBands = const {},
  Set<Sex> sexes = const {},
}) => Differential(
  id: id,
  label: text(name ?? 'Label $id'),
  band: band,
  service: service,
  mustNotMiss: mustNotMiss,
  likelyTest: test == null ? null : text(test),
  warningSigns: [
    for (final s in signs ?? ['Sign $id']) text(s),
  ],
  ageBands: ageBands,
  sexes: sexes,
);

Question question(
  String id, {
  List<String> answers = const ['yes', 'no'],
  bool askFirst = false,
  Map<String, String> askIf = const {},
}) => Question(
  id: id,
  text: text('Question $id?'),
  label: text('Short $id'),
  answers: [
    for (final a in answers) AnswerOption(id: a, label: text('Answer $id $a')),
  ],
  askFirst: askFirst,
  askIf: askIf,
);

Evidence row(
  Map<String, String> when, {
  List<String> supports = const [],
  List<String> rulesOut = const [],
}) => Evidence(when: when, supports: supports, rulesOut: rulesOut);

Presentation table({
  String id = 'p',
  required List<Differential> causes,
  required List<Question> questions,
  List<Evidence> evidence = const [],
  int cap = 8,
  bool showPossibleCauses = false,
  List<String> otherCommonCauses = const [],
}) => Presentation(
  id: id,
  reviewedBy: 'Test reviewer (not clinical content)',
  label: text('Presentation $id'),
  hint: text('Hint $id'),
  questionCap: cap,
  differentials: causes,
  questions: questions,
  evidence: evidence,
  showPossibleCauses: showPossibleCauses,
  otherCommonCauses: [for (final name in otherCommonCauses) text(name)],
);

Facility facility(String id, List<String> serviceTypes) => Facility(
  id: id,
  district: 'test_district',
  name: text('Facility $id'),
  serviceTypes: serviceTypes,
  clinicDays: text('Days $id'),
  hours: text('Hours $id'),
  services: text('Services $id'),
  bring: text('Bring $id'),
  free: true,
  lastUpdated: DateTime(2026, 12, 1),
  synthetic: true,
);

ContentBundle bundle(
  List<Presentation> presentations, {
  List<Facility> directory = const [],
  List<String> notCoveredSigns = const ['Not-covered sign'],
  UrgencyBand notCoveredBand = UrgencyBand.seeDoctorSoon,
  String notCoveredService = 'opd',
  String? notCoveredTest = 'Not-covered test',
}) => ContentBundle(
  contentVersion: 'test',
  redFlags: const RedFlags(reviewedBy: 'Test reviewer', rules: []),
  presentations: presentations,
  notCovered: NotCoveredContent(
    reviewedBy: 'Test reviewer',
    band: notCoveredBand,
    service: notCoveredService,
    likelyTest: notCoveredTest == null ? null : text(notCoveredTest),
    warningSigns: [for (final s in notCoveredSigns) text(s)],
  ),
  directory: directory,
);

/// Runs the engine on [presentation] for an adult woman unless told
/// otherwise, with [bundle]'s not-covered card unless told otherwise.
EngineStep step(
  Presentation presentation, {
  Map<String, String> answers = const {},
  Set<String> unsure = const {},
  int shown = 0,
  AgeBand ageBand = AgeBand.age18To64,
  Sex sex = Sex.female,
  UrgencyBand notCoveredBand = UrgencyBand.seeDoctorSoon,
  String notCoveredService = 'opd',
  List<String> notCoveredSigns = const ['Not-covered sign'],
}) =>
    TableDifferentialEngine(
      bundle(
        [presentation],
        notCoveredBand: notCoveredBand,
        notCoveredService: notCoveredService,
        notCoveredSigns: notCoveredSigns,
      ),
    ).next(
      EngineInput(
        presentationId: presentation.id,
        answers: answers,
        ageBand: ageBand,
        sex: sex,
        questionsShown: shown,
        unsure: unsure,
      ),
    );

/// The question id asked, or fails.
String asked(EngineStep s) => switch (s) {
  AskQuestion(:final questionId) => questionId,
  _ => throw StateError('Expected a question, got $s'),
};

/// The outcome, or fails.
EngineOutcome outcomeOf(EngineStep s) => switch (s) {
  final EngineOutcome o => o,
  _ => throw StateError('Expected an outcome, got $s'),
};

/// The English text of [texts], for readable expectations.
List<String> en(Iterable<LocalizedText> texts) => [for (final t in texts) t.en];

String _all(LocalizedText? t) => t == null ? '-' : '${t.en}|${t.si}|${t.ta}';

/// Everything a step says, as text, so two steps can be compared (T4).
String describeStep(EngineStep s) => switch (s) {
  AskQuestion(:final questionId) => 'ask $questionId',
  NotCovered() => 'not covered',
  EngineOutcome() =>
    'outcome ${s.band.json} ${s.service} test=${_all(s.likelyTest)} '
        'signs=${s.warningSigns.map(_all)} causes=${s.possibleCauseIds} '
        'capped=${s.capped}',
};

/// Everything a card says, as text, so two cards can be compared (T4).
List<String> describeCard(OutcomeCard c) => [
  'band ${c.band.json}',
  'service ${c.service}',
  for (final f in c.facilities) 'facility ${f.id}',
  'test ${_all(c.likelyTest)}',
  for (final s in c.warningSigns) 'sign ${_all(s)}',
  for (final l in c.summary) 'summary ${_all(l.question)}: ${_all(l.answer)}',
  for (final p in c.possibleCauses) 'possible ${_all(p)}',
  'capped ${c.capped}',
  'not covered ${c.notCovered}',
];
