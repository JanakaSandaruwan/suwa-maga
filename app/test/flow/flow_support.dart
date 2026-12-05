/// A test rig for the assessment flow: the real app, router and screens,
/// the real red-flag matcher, engine and card builder over a small test
/// bundle, and a scripted extractor in place of Gemini. Test text only, not
/// clinical content.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/card_parts.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/flow/assessment_flow.dart';

import '../fakes/fakes.dart';

LocalizedText text(String en) =>
    LocalizedText(en: en, si: '[si] $en', ta: '[ta] $en');

Question _question(
  String id,
  String asked,
  Map<String, String> answers, {
  bool askFirst = false,
  Map<String, String> askIf = const {},
  List<String> watchFor = const [],
}) => Question(
  id: id,
  text: text(asked),
  label: text('Label $id'),
  answers: [
    for (final MapEntry(:key, :value) in answers.entries)
      AnswerOption(id: key, label: text(value)),
  ],
  askFirst: askFirst,
  askIf: askIf,
  watchFor: [for (final sign in watchFor) text(sign)],
);

const _yesNo = {'yes': 'Yes', 'no': 'No'};

/// A screening question both presentations share.
final _bleeding = _question(
  'q_bleeding',
  'Any bleeding?',
  _yesNo,
  askFirst: true,
  watchFor: ['Bleeding gums'],
);

Differential _cause(
  String id,
  UrgencyBand band, {
  bool mustNotMiss = false,
  String? test,
}) => Differential(
  id: id,
  label: text('Cause $id'),
  band: band,
  service: 'opd',
  mustNotMiss: mustNotMiss,
  likelyTest: test == null ? null : text(test),
  warningSigns: [text('Sign $id')],
);

/// Fever, for an adult: Any bleeding? (screening), then How many days?
/// Under 3 days ends on self care. 3 days or more asks Any rash?: no ends on
/// "see a doctor today" with the test "Blood test"; yes rules out every
/// cause, which gives the not-covered card after the check screen.
final fever = Presentation(
  id: 'fever',
  reviewedBy: 'Test reviewer (not clinical content)',
  label: text('Fever'),
  hint: text('Hot or shivering'),
  questionCap: 4,
  differentials: [
    _cause(
      'f_serious',
      UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'Blood test',
    ),
    _cause('f_mild', UrgencyBand.selfCare),
  ],
  questions: [
    _bleeding,
    _question(
      'q_days',
      'How many days of fever?',
      {'under_3': 'Under 3 days', '3_plus': '3 days or more'},
      watchFor: ['Very sleepy'],
    ),
    _question('q_rash', 'Any rash?', _yesNo, askIf: {'q_days': '3_plus'}),
  ],
  evidence: const [
    Evidence(
      when: {'q_days': 'under_3'},
      supports: ['f_mild'],
      rulesOut: ['f_serious'],
    ),
    Evidence(
      when: {'q_days': '3_plus', 'q_rash': 'no'},
      supports: ['f_serious'],
      rulesOut: ['f_mild'],
    ),
    Evidence(
      when: {'q_days': '3_plus', 'q_rash': 'yes'},
      rulesOut: ['f_serious', 'f_mild'],
    ),
  ],
);

/// Cough, cap 3: Any bleeding?, Wheezing?, Phlegm?, Worse at night?. With
/// yes to each, no cause is ruled out, so the third screen reaches the cap
/// and the card takes the most urgent band, "see a doctor today" (C11).
final cough = Presentation(
  id: 'cough',
  reviewedBy: 'Test reviewer (not clinical content)',
  label: text('Cough'),
  hint: text('Cough or hard to breathe'),
  questionCap: 3,
  differentials: [
    _cause('c_a', UrgencyBand.seeDoctorToday, mustNotMiss: true),
    _cause('c_b', UrgencyBand.seeDoctorSoon),
    _cause('c_c', UrgencyBand.selfCare),
  ],
  questions: [
    _bleeding,
    _question('q_wheeze', 'Wheezing?', _yesNo),
    _question('q_phlegm', 'Phlegm?', _yesNo),
    _question('q_night', 'Worse at night?', _yesNo),
  ],
  evidence: const [
    Evidence(when: {'q_wheeze': 'no'}, rulesOut: ['c_a']),
    Evidence(when: {'q_phlegm': 'no'}, rulesOut: ['c_b']),
    Evidence(when: {'q_night': 'no'}, rulesOut: ['c_c']),
  ],
);

final bleedingRule = RedFlagRule(
  id: 'rf_bleeding',
  reason: text('bleeding'),
  when: const {'q_bleeding': 'yes'},
  patterns: const {
    'en': ['vomiting blood'],
  },
);

final childFeverRule = RedFlagRule(
  id: 'rf_child_fever',
  reason: text('a long fever in a young child'),
  when: const {'q_days': '3_plus'},
  ageBands: const {AgeBand.under5},
);

Facility _facility(String id, String service) => Facility(
  id: id,
  district: 'test',
  name: text('Facility $id'),
  serviceTypes: [service],
  clinicDays: text('Days'),
  hours: text('Hours'),
  services: text('Services'),
  bring: text('Bring'),
  free: true,
  lastUpdated: DateTime(2026, 12, 1),
  synthetic: true,
);

ContentBundle flowContent() => ContentBundle(
  contentVersion: 'flow-test',
  redFlags: RedFlags(
    reviewedBy: 'Test reviewer',
    rules: [bleedingRule, childFeverRule],
  ),
  presentations: [fever, cough],
  notCovered: NotCoveredContent(
    reviewedBy: 'Test reviewer',
    band: UrgencyBand.seeDoctorSoon,
    service: 'opd',
    warningSigns: [text('Not-covered sign')],
  ),
  directory: [_facility('opd_1', 'opd'), _facility('etu_1', 'etu')],
);

/// A profile store whose next reads can be held, or fail. Tests change the
/// profile through [profile], as the profile screen would.
class HeldProfileStore extends InMemoryProfileStore {
  HeldProfileStore(super.profile);

  Completer<void>? gate;
  bool fail = false;

  @override
  Future<Profile?> load() async {
    await gate?.future;
    if (fail) throw StateError('unreadable');
    return profile;
  }
}

/// The real matcher, logging each call to [log].
class LoggingRedFlagMatcher implements RedFlagMatcher {
  LoggingRedFlagMatcher(this._inner, this.log);

  final RedFlagMatcher _inner;
  final List<String> log;

  @override
  RedFlagRule? matchText(String rawAnswer, {required AgeBand ageBand}) {
    log.add('matchText:$rawAnswer');
    return _inner.matchText(rawAnswer, ageBand: ageBand);
  }

  @override
  RedFlagRule? matchAnswers(
    Map<String, String> answers, {
    required AgeBand ageBand,
  }) {
    log.add('matchAnswers');
    return _inner.matchAnswers(answers, ageBand: ageBand);
  }
}

/// The real engine, logging each call to [log] and keeping its inputs.
class LoggingEngine implements DifferentialEngine {
  LoggingEngine(this._inner, this.log);

  final DifferentialEngine _inner;
  final List<String> log;
  final List<EngineInput> inputs = [];

  @override
  EngineStep next(EngineInput input) {
    log.add('engine');
    inputs.add(input);
    return _inner.next(input);
  }
}

/// Answers with the next of [replies], each given the request; once they
/// run out, fails like a phone with no network.
class ScriptedExtractor implements AnswerExtractor {
  ScriptedExtractor(this.log);

  final List<String> log;
  final List<ExtractionRequest> requests = [];
  final List<Future<ExtractionResult> Function(ExtractionRequest)> replies = [];

  void reply(ExtractionResult result) =>
      replies.add((_) => Future.value(result));

  void fail([Object error = const SocketException()]) =>
      replies.add((_) => Future.error(error));

  /// A reply that waits for the returned completer.
  Completer<ExtractionResult> hold() {
    final completer = Completer<ExtractionResult>();
    replies.add((_) => completer.future);
    return completer;
  }

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) {
    log.add('extract');
    requests.add(request);
    if (replies.isEmpty) return Future.error(const SocketException());
    return replies.removeAt(0)(request);
  }
}

/// Stands in for a network error.
class SocketException implements Exception {
  const SocketException();
}

/// The app with the flow above it, as `main.dart` wires it.
class FlowRig {
  FlowRig({
    ContentBundle? content,
    AnswerExtractor? extractor,
    ProfileStore? profiles,
    bool voice = false,
  }) : content = content ?? flowContent() {
    redFlags = LoggingRedFlagMatcher(
      ContentRedFlagMatcher(this.content.redFlags.rules),
      log,
    );
    engine = LoggingEngine(TableDifferentialEngine(this.content), log);
    this.extractor = extractor ?? ScriptedExtractor(log);
    flow = AssessmentFlow(
      content: this.content,
      redFlags: redFlags,
      engine: engine,
      cards: ContentCardBuilder(this.content),
      extractor: this.extractor,
      profiles: profiles,
      voice: voice,
      year: () => 2026,
    );
  }

  final ContentBundle content;
  final List<String> log = [];
  late final LoggingRedFlagMatcher redFlags;
  late final LoggingEngine engine;
  late final AnswerExtractor extractor;
  late final AssessmentFlow flow;

  /// The extractor, when the rig made it.
  ScriptedExtractor get model => extractor as ScriptedExtractor;

  /// Calls the app made to close itself (Android back on the last page).
  final List<String> systemPops = [];

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') systemPops.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      AssessmentScope(
        driver: flow,
        // A fresh app, router and all, for each rig.
        child: SuwaMagaApp(key: ObjectKey(flow)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The question on screen, or null on the open prompt.
  String? get questionId => flow.question?.question?.id;
  int? get number => flow.question?.number;
}

/// Which screen is showing.
enum Showing { home, question, check, outcome, emergency }

Showing showing(WidgetTester tester) {
  final found = {
    Showing.home: find.byType(HomeView),
    Showing.question: find.byType(QuestionView),
    Showing.check: find.byType(CheckView),
    Showing.outcome: find.byType(OutcomeScreen),
    Showing.emergency: find.byType(EmergencyScreen),
  }.entries.where((e) => e.value.evaluate().isNotEmpty).map((e) => e.key);
  expect(found, hasLength(1), reason: 'one screen at a time: $found');
  return found.single;
}

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Types [answer] and sends it. Pumps once: the screen may be busy.
Future<void> typeAnswer(WidgetTester tester, String answer) async {
  await tester.enterText(find.byType(TextField), answer);
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pump();
}

/// Android's back gesture, through the router like the real phone.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

BuildContext questionContext(WidgetTester tester) =>
    tester.element(find.byType(QuestionView));

/// The card the outcome route was opened with.
OutcomeCard shownCard(WidgetTester tester) =>
    routeExtra<OutcomeCard>(tester.element(find.byType(OutcomeScreen)))!;

/// The card the emergency route was opened with.
EmergencyCard shownEmergency(WidgetTester tester) =>
    routeExtra<EmergencyCard>(tester.element(find.byType(EmergencyScreen)))!;
