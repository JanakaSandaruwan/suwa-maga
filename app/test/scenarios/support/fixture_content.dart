/// A content bundle shaped like the real one, for the scenario harness and
/// the acceptance tests while `content/` has no clinical content yet (T05 to
/// T07). Test text only, not clinical content: every cause, rule and sign
/// here is made up to exercise the code paths.
///
/// It has what the real bundle will have: the two C9 presentations, `fever`
/// and `cough_breathing`, sharing one screening question defined once
/// (`breathing_hard`); red flags on answers and on typed text in English,
/// Sinhala, Tamil and romanised form, two of them only for under 5 and 65+
/// (R5); must-not-miss causes, one only for under 5; a cause in the
/// emergency band, with the emergency unit as its service, also only for
/// under 5; a follow-up behind `ask_if`; a points-only question; the
/// possible-causes line on for one presentation and off for the other (D9);
/// a not-covered card; and an OPD and an emergency unit in the directory.
///
/// `fixtures/*.yaml` next to this folder walk it. Their expected bands are
/// the ones this table was written to give.
library;

import 'package:suwa_maga/core/contracts/contracts.dart';

/// Test text in all three languages: English, and the language marked.
LocalizedText fixtureText(String en) =>
    LocalizedText(en: en, si: '[si] $en', ta: '[ta] $en');

const _yesNo = ['yes', 'no'];

final _answerLabels = <String, String>{
  'yes': 'Yes',
  'no': 'No',
  'under_2_days': 'Less than 2 days',
  '2_to_4_days': '2 to 4 days',
  'over_4_days': 'More than 4 days',
  'under_1_week': 'Less than a week',
  '1_to_3_weeks': '1 to 3 weeks',
  'over_3_weeks': 'More than 3 weeks',
};

Question _question(
  String id,
  String text,
  String label, {
  List<String> answers = _yesNo,
  bool askFirst = false,
  Map<String, String> askIf = const {},
  List<String> watchFor = const [],
}) => Question(
  id: id,
  text: fixtureText(text),
  label: fixtureText(label),
  answers: [
    for (final a in answers)
      AnswerOption(id: a, label: fixtureText(_answerLabels[a]!)),
  ],
  askFirst: askFirst,
  askIf: askIf,
  watchFor: [for (final sign in watchFor) _signs[sign]!],
);

/// Warning signs, defined once and named by id, as in `content/`.
final _signs = <String, LocalizedText>{
  'blue_lips': fixtureText('Lips or face turning blue'),
  'bleeding_gums': fixtureText('Bleeding from the gums or nose'),
  'very_sleepy': fixtureText('Very sleepy or hard to wake'),
  'fever_past_week': fixtureText('Fever still there after a week'),
  'fever_past_3_days': fixtureText('Fever still there after 3 days'),
  'breathing_harder': fixtureText('Breathing gets harder'),
  'coughing_blood': fixtureText('Coughing up blood'),
  'cough_past_3_weeks': fixtureText('Cough still there after 3 weeks'),
  'not_better': fixtureText('Not getting better'),
};

final _tests = <String, LocalizedText>{
  'full_blood_count': fixtureText('Full blood count'),
  'urine_test': fixtureText('Urine test'),
  'chest_xray': fixtureText('Chest X-ray'),
  'sputum_test': fixtureText('Sputum test'),
  'peak_flow': fixtureText('Peak flow test'),
  'doctor_check': fixtureText('A check by a doctor'),
};

Differential _cause(
  String id,
  String label,
  UrgencyBand band, {
  required String test,
  required List<String> signs,
  String service = 'opd',
  bool mustNotMiss = false,
  Set<AgeBand> ageBands = const {},
}) => Differential(
  id: id,
  label: fixtureText(label),
  band: band,
  service: service,
  mustNotMiss: mustNotMiss,
  likelyTest: _tests[test]!,
  warningSigns: [for (final s in signs) _signs[s]!],
  ageBands: ageBands,
);

/// The shared screening question, defined once (in `redflags.yaml` in the
/// real content) and listed by both presentations.
final _breathingHard = _question(
  'breathing_hard',
  'Is it very hard to breathe right now?',
  'Very hard to breathe',
  askFirst: true,
  watchFor: ['blue_lips'],
);

/// Fever, possible causes off, cap 5. For an adult: the screening question,
/// then bleeding (it can rule out the must-not-miss cause), then how long.
/// An under-5 also gets "very sleepy", which can rule out the cause only
/// under-5s have.
final fixtureFever = Presentation(
  id: 'fever',
  reviewedBy: 'Fixture, not clinical content',
  label: fixtureText('Fever'),
  hint: fixtureText('Hot body or shivering'),
  questionCap: 5,
  differentials: [
    _cause(
      'fv_serious',
      'Fixture cause A',
      UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'full_blood_count',
      signs: ['bleeding_gums', 'very_sleepy'],
    ),
    _cause(
      'fv_child',
      'Fixture cause B',
      UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      ageBands: {AgeBand.under5},
      test: 'full_blood_count',
      signs: ['very_sleepy'],
    ),
    _cause(
      'fv_soon',
      'Fixture cause C',
      UrgencyBand.seeDoctorSoon,
      test: 'urine_test',
      signs: ['fever_past_week'],
    ),
    _cause(
      'fv_mild',
      'Fixture cause D',
      UrgencyBand.selfCare,
      test: 'doctor_check',
      signs: ['fever_past_3_days'],
    ),
  ],
  questions: [
    _breathingHard,
    _question(
      'fever_days',
      'How many days have you had the fever?',
      'How long',
      answers: ['under_2_days', '2_to_4_days', 'over_4_days'],
    ),
    _question(
      'bleeding',
      'Any bleeding from the gums or nose?',
      'Bleeding',
      watchFor: ['bleeding_gums'],
    ),
    _question(
      'rash',
      'Is there a rash?',
      'Rash',
      askIf: {'fever_days': 'over_4_days'},
    ),
    _question('drowsy', 'Very sleepy or hard to wake?', 'Very sleepy'),
    _question('body_ache', 'Does your body ache?', 'Body ache'),
  ],
  evidence: const [
    Evidence(
      when: {'fever_days': 'under_2_days'},
      supports: ['fv_mild'],
      rulesOut: ['fv_soon'],
    ),
    Evidence(when: {'bleeding': 'no'}, rulesOut: ['fv_serious']),
    Evidence(
      when: {'bleeding': 'yes'},
      supports: ['fv_serious'],
      rulesOut: ['fv_mild'],
    ),
    Evidence(
      when: {'fever_days': 'over_4_days', 'rash': 'yes'},
      supports: ['fv_serious'],
      rulesOut: ['fv_mild'],
    ),
    Evidence(
      when: {'fever_days': 'over_4_days', 'rash': 'no'},
      supports: ['fv_soon'],
      rulesOut: ['fv_mild'],
    ),
    Evidence(when: {'drowsy': 'no'}, rulesOut: ['fv_child']),
    // Points only: never asked by button, counts when typed.
    Evidence(when: {'body_ache': 'yes'}, supports: ['fv_mild']),
  ],
);

/// Cough or breathing difficulty, possible causes on, cap 4, so a long
/// interview ends on the cap with the most urgent band left (C11). An
/// under-5 with a wheeze gets the outcome card in the emergency band, at
/// the emergency unit, with no possible causes (D4, D9).
final fixtureCough = Presentation(
  id: 'cough_breathing',
  reviewedBy: 'Fixture, not clinical content',
  showPossibleCauses: true,
  label: fixtureText('Cough or hard to breathe'),
  hint: fixtureText('Cough, wheeze or short of breath'),
  questionCap: 4,
  differentials: [
    _cause(
      'cb_chest',
      'Fixture cause E',
      UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'chest_xray',
      signs: ['breathing_harder'],
    ),
    _cause(
      'cb_long',
      'Fixture cause F',
      UrgencyBand.seeDoctorSoon,
      mustNotMiss: true,
      test: 'sputum_test',
      signs: ['coughing_blood', 'cough_past_3_weeks'],
    ),
    _cause(
      'cb_wheezy',
      'Fixture cause G',
      UrgencyBand.seeDoctorSoon,
      test: 'peak_flow',
      signs: ['breathing_harder'],
    ),
    _cause(
      'cb_cold',
      'Fixture cause H',
      UrgencyBand.selfCare,
      test: 'doctor_check',
      signs: ['not_better'],
    ),
    _cause(
      'cb_child_wheeze',
      'Fixture cause I',
      UrgencyBand.emergency,
      service: 'etu',
      mustNotMiss: true,
      ageBands: {AgeBand.under5},
      test: 'doctor_check',
      signs: ['blue_lips', 'breathing_harder'],
    ),
  ],
  questions: [
    _breathingHard,
    _question(
      'cough_weeks',
      'How long have you had the cough?',
      'How long',
      answers: ['under_1_week', '1_to_3_weeks', 'over_3_weeks'],
    ),
    _question(
      'wheeze',
      'Is there a whistling sound when you breathe?',
      'Wheeze',
    ),
    _question('phlegm', 'Do you cough up phlegm?', 'Phlegm'),
    _question('night_sweats', 'Do you sweat a lot at night?', 'Night sweats'),
  ],
  evidence: const [
    Evidence(
      when: {'cough_weeks': 'under_1_week'},
      supports: ['cb_cold'],
      rulesOut: ['cb_long'],
    ),
    Evidence(
      when: {'cough_weeks': 'over_3_weeks'},
      supports: ['cb_long'],
      rulesOut: ['cb_cold'],
    ),
    Evidence(when: {'wheeze': 'yes'}, supports: ['cb_wheezy']),
    Evidence(
      when: {'wheeze': 'no'},
      rulesOut: ['cb_wheezy', 'cb_child_wheeze'],
    ),
    Evidence(when: {'phlegm': 'no'}, rulesOut: ['cb_chest']),
    Evidence(when: {'night_sweats': 'no'}, rulesOut: ['cb_long']),
  ],
);

/// Red flags on answers and on typed text, two of them only for the age
/// bands that escalate earlier (R5).
final fixtureRedFlags = RedFlags(
  reviewedBy: 'Fixture, not clinical content',
  rules: [
    RedFlagRule(
      id: 'rf_breathing_hard',
      reason: fixtureText('very hard breathing'),
      when: const {'breathing_hard': 'yes'},
      patterns: const {
        'en': ['cannot breathe', "can't breathe"],
        'si': ['හුස්ම ගන්න බැහැ'],
        'ta': ['மூச்சு விட முடியவில்லை'],
        'romanised': ['husma ganna bae', 'moochu vida mudiyala'],
      },
    ),
    RedFlagRule(
      id: 'rf_vomiting_blood',
      reason: fixtureText('vomiting blood'),
      patterns: const {
        'en': ['vomiting blood', 'vomited blood'],
        'si': ['ලේ වමනය'],
        'ta': ['இரத்த வாந்தி'],
        'romanised': ['le vamane', 'ratha vaanthi'],
      },
    ),
    RedFlagRule(
      id: 'rf_drowsy',
      reason: fixtureText('being very sleepy'),
      when: const {'drowsy': 'yes'},
    ),
    RedFlagRule(
      id: 'rf_long_fever_young_old',
      reason: fixtureText('a long fever'),
      when: const {'fever_days': 'over_4_days'},
      ageBands: const {AgeBand.under5, AgeBand.age65Plus},
    ),
    RedFlagRule(
      id: 'rf_bleeding_child',
      reason: fixtureText('bleeding in a young child'),
      when: const {'bleeding': 'yes'},
      ageBands: const {AgeBand.under5},
    ),
  ],
);

Facility _facility(String id, String name, List<String> services) => Facility(
  id: id,
  district: 'anuradhapura',
  name: fixtureText(name),
  serviceTypes: services,
  clinicDays: fixtureText('Every day'),
  hours: fixtureText('Open all day'),
  services: fixtureText('Outpatient and emergency care'),
  bring: fixtureText('Your clinic book'),
  free: true,
  lastUpdated: DateTime(2026, 12, 1),
  synthetic: true,
);

/// [fixtureCough] with [names] as its other common causes (D9): names the
/// possible-causes line may show after the names of the causes left. The
/// table's causes, questions and evidence are [fixtureCough]'s own.
Presentation fixtureCoughWithOtherCommonCauses(List<String> names) =>
    Presentation(
      id: fixtureCough.id,
      reviewedBy: fixtureCough.reviewedBy,
      showPossibleCauses: fixtureCough.showPossibleCauses,
      label: fixtureCough.label,
      hint: fixtureCough.hint,
      questionCap: fixtureCough.questionCap,
      differentials: fixtureCough.differentials,
      questions: fixtureCough.questions,
      evidence: fixtureCough.evidence,
      otherCommonCauses: [for (final name in names) fixtureText(name)],
    );

/// The fixture bundle. [model] is the extraction prompt and schema, for the
/// captured-request check; the acceptance tests on a phone run without it.
/// [cough] stands in for [fixtureCough] when given.
ContentBundle fixtureContent({ModelSpec? model, Presentation? cough}) =>
    ContentBundle(
      contentVersion: 'scenario-fixture',
      redFlags: fixtureRedFlags,
      presentations: [fixtureFever, cough ?? fixtureCough],
      notCovered: NotCoveredContent(
        reviewedBy: 'Fixture, not clinical content',
        band: UrgencyBand.seeDoctorSoon,
        service: 'opd',
        likelyTest: _tests['doctor_check'],
        warningSigns: [_signs['breathing_harder']!, _signs['very_sleepy']!],
      ),
      directory: [
        _facility('fx_opd', 'Fixture clinic', ['opd']),
        _facility('fx_hospital', 'Fixture hospital', ['opd', 'etu']),
      ],
      model: model,
    );
