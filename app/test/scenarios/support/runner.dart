/// Runs one scenario through the real app: router, screens and assessment
/// flow (T17), with the real red-flag matcher (T08), differential engine and
/// card builder (T09) over a content bundle. Only the model is a stand-in,
/// answering what the scenario says it reads.
///
/// The harness answers through the screens' own models, the callbacks a tap
/// on a button calls, so it doesn't depend on button text in three
/// languages. The acceptance tests (`integration_test/`) tap the real
/// buttons.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/assessment_scope.dart';
import 'package:suwa_maga/features/assessment/check_screen.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/question_screen.dart';
import 'package:suwa_maga/features/emergency/card_parts.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/flow/assessment_flow.dart';

import '../../fakes/fakes.dart';
import 'scenario.dart';

/// The year the flow is told it is, so a birth year gives a fixed age band.
const scenarioYear = 2026;

/// The patient's name in every scenario profile. It must never reach the
/// model (X1); the captured-request check looks for it.
const scenarioPatientName = 'Nimali Scenariopatient';

/// A birth year in [band], in [scenarioYear], away from the band edges.
int birthYearFor(AgeBand band) => switch (band) {
  AgeBand.under5 => scenarioYear - 3,
  AgeBand.age5To17 => scenarioYear - 11,
  AgeBand.age18To64 => scenarioYear - 39,
  AgeBand.age65Plus => scenarioYear - 72,
};

/// The profile a scenario's patient has: a name, a year of birth and a sex
/// (P2). The flow turns the year into the age band on the phone (X2).
Profile profileFor(Scenario s) => Profile(
  name: scenarioPatientName,
  birthYear: birthYearFor(s.ageBand),
  sex: s.sex,
);

/// What the harness did on a question screen.
enum Reply { tapped, notSure, typed }

/// One question screen, as shown. [id] is null for the open prompt after
/// "Something else".
class QuestionShown {
  const QuestionShown(this.id, this.number, this.notice, this.reply);

  final String? id;
  final int number;
  final AssessmentNotice? notice;
  final Reply reply;

  @override
  String toString() =>
      '${id ?? 'open prompt'} #$number'
      '${notice == null ? '' : ' (${notice!.name})'} ${reply.name}';
}

/// One call the flow made to the matcher, the model or the engine, in order.
sealed class FlowEvent {
  const FlowEvent();
}

final class MatchTextEvent extends FlowEvent {
  const MatchTextEvent(this.text, this.rule);

  final String text;
  final RedFlagRule? rule;
}

final class MatchAnswersEvent extends FlowEvent {
  const MatchAnswersEvent(this.answers, this.rule);

  final Map<String, String> answers;
  final RedFlagRule? rule;
}

final class ExtractEvent extends FlowEvent {
  const ExtractEvent(this.request, [this.result]);

  final ExtractionRequest request;

  /// What the model returned; null when the call failed.
  final ExtractionResult? result;
}

final class EngineEvent extends FlowEvent {
  const EngineEvent(this.input, this.step);

  final EngineInput input;
  final EngineStep step;
}

/// Where a run sent the patient, as routing compares it (R2, D4): the band,
/// the service, and whether it was the emergency card (a red flag) or an
/// outcome card. The emergency card's service is the emergency unit's.
typedef Routing = ({UrgencyBand band, String service, bool emergencyCard});

/// Everything one run of a scenario showed and did.
class ScenarioRun {
  ScenarioRun({
    required this.scenario,
    required this.content,
    required this.questions,
    required this.transcript,
    required this.events,
    this.outcome,
    this.emergency,
    this.finalCheck,
    this.error,
  });

  final Scenario scenario;
  final ContentBundle content;
  final List<QuestionShown> questions;

  /// Every screen and action, for comparing two runs (T4) and for messages.
  final List<String> transcript;
  final List<FlowEvent> events;
  final OutcomeCard? outcome;
  final EmergencyCard? emergency;

  /// The last check screen shown before the card.
  final CheckModel? finalCheck;

  /// Why the run couldn't go on, if it stopped early.
  final String? error;

  /// The question screens' ids, open prompts left out, re-asks kept.
  List<String> get questionIds => [for (final q in questions) ?q.id];

  /// The first rule that fired, and whether on typed text.
  ({RedFlagRule rule, bool onText})? get fired {
    for (final e in events) {
      if (e case MatchTextEvent(:final rule?)) {
        return (rule: rule, onText: true);
      }
      if (e case MatchAnswersEvent(:final rule?)) {
        return (rule: rule, onText: false);
      }
    }
    return null;
  }

  List<ExtractionRequest> get requests => [
    for (final e in events)
      if (e case ExtractEvent(:final request)) request,
  ];

  /// The engine's last input and step, or null if it never ran.
  EngineEvent? get lastEngine => events.whereType<EngineEvent>().lastOrNull;

  /// The presentation the interview walked, or null if none was chosen.
  Presentation? get presentation => switch (lastEngine) {
    final e? => content.presentation(e.input.presentationId),
    null => null,
  };

  /// The band the patient was sent to: emergency for the emergency card.
  UrgencyBand? get band =>
      emergency != null ? UrgencyBand.emergency : outcome?.band;

  /// The directory service of the emergency unit: the emergency card lists
  /// its facilities (D5), and an outcome card in the emergency band names it
  /// (D4).
  String get emergencyService => ContentCardBuilder(content).emergencyService;

  /// Where the patient was sent, as routing compares it; null with no card.
  Routing? get routing => switch ((emergency, outcome)) {
    (_?, _) => (
      band: UrgencyBand.emergency,
      service: emergencyService,
      emergencyCard: true,
    ),
    (null, final card?) => (
      band: card.band,
      service: card.service,
      emergencyCard: false,
    ),
    (null, null) => null,
  };

  @override
  String toString() =>
      [...transcript, if (error != null) 'error: $error'].join('\n');
}

/// Drives scenarios over one content bundle.
class ScenarioRunner {
  /// [engine] and [cards] replace the real ones only in the tests that show
  /// the checks catch a broken one (`checks_test.dart`).
  ScenarioRunner(this.content, {this.engine, this.cards});

  final ContentBundle content;
  final DifferentialEngine? engine;
  final CardBuilder? cards;

  /// More screens than any table should need; past this the run stops.
  static const maxScreens = 60;

  /// Runs [s] once, in a fresh app. With [probe], the last check screen
  /// changes that answer instead of confirming (used to show a red-flag
  /// value fixed there gives the emergency card).
  Future<ScenarioRun> run(
    WidgetTester tester,
    Scenario s, {
    MapEntry<String, String>? probe,
  }) async {
    final events = <FlowEvent>[];
    final flow = AssessmentFlow(
      content: content,
      redFlags: _RecordingMatcher(
        ContentRedFlagMatcher(content.redFlags.rules),
        events,
      ),
      engine: _RecordingEngine(
        engine ?? TableDifferentialEngine(content),
        events,
      ),
      cards: cards ?? ContentCardBuilder(content),
      extractor: _StandInModel(s.extracted, events),
      profiles: InMemoryProfileStore(profileFor(s)),
      year: () => scenarioYear,
    );

    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UrlOpenerScope(
        opener: const _NoDialler(),
        child: AssessmentScope(
          driver: flow,
          child: SuwaMagaApp(key: ObjectKey(flow), initialLanguage: s.language),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final questions = <QuestionShown>[];
    final transcript = <String>[];
    final fixes = [...s.fixes.entries];
    var typed = false;
    var probed = false;
    CheckModel? finalCheck;
    String? error;
    OutcomeCard? outcome;
    EmergencyCard? emergency;

    final home = flow.home;
    final homeContext = tester.element(find.byType(HomeView));
    if (s.presentation case final id?) {
      transcript.add('home: $id');
      home.onChoose(homeContext, id);
    } else {
      transcript.add('home: something else');
      home.onSomethingElse(homeContext);
    }
    await tester.pumpAndSettle();

    for (var screen = 0; ; screen++) {
      if (screen == maxScreens) {
        error = 'no card after $maxScreens screens';
        break;
      }
      if (_on<OutcomeScreen>()) {
        outcome = routeExtra<OutcomeCard>(
          tester.element(find.byType(OutcomeScreen)),
        );
        transcript.add('outcome: ${describeOutcome(outcome)}');
        break;
      }
      if (_on<EmergencyScreen>()) {
        emergency = routeExtra<EmergencyCard>(
          tester.element(find.byType(EmergencyScreen)),
        );
        transcript.add('emergency: ${describeEmergency(emergency)}');
        break;
      }
      if (_on<QuestionView>()) {
        final model = flow.question!;
        final context = tester.element(find.byType(QuestionView));
        final question = model.question;
        final Reply reply;
        if (question == null) {
          // The open prompt: the patient says the same thing each time.
          reply = Reply.typed;
          typed = true;
          model.onTyped(context, s.text!);
        } else if (!typed && s.text != null) {
          reply = Reply.typed;
          typed = true;
          model.onTyped(context, s.text!);
        } else if (s.notSure.contains(question.id)) {
          reply = Reply.notSure;
          model.onNotSure(context, question.id);
        } else if (s.answers[question.id] case final answer?) {
          reply = Reply.tapped;
          model.onAnswer(context, question.id, answer);
        } else {
          error =
              'the app asked "${question.id}", which the scenario neither '
              'answers nor lists in not_sure';
          break;
        }
        final shown = QuestionShown(
          question?.id,
          model.number,
          model.notice,
          reply,
        );
        questions.add(shown);
        transcript.add('question: $shown');
      } else if (_on<CheckView>()) {
        final model = flow.check!;
        final context = tester.element(find.byType(CheckView));
        finalCheck = model;
        final held = [
          for (final q in model.presentation.questions)
            if (model.answers[q.id] case final a?)
              '${q.id}=$a'
            else if (model.unsure.contains(q.id))
              '${q.id}=not sure',
        ];
        transcript.add('check: ${model.presentation.id} ${held.join(', ')}');
        if (fixes.isNotEmpty) {
          final fix = fixes.removeAt(0);
          transcript.add('fix: ${fix.key}=${fix.value}');
          model.onFix(context, fix.key, fix.value);
        } else if (probe != null && !probed) {
          probed = true;
          transcript.add('probe fix: ${probe.key}=${probe.value}');
          model.onFix(context, probe.key, probe.value);
        } else {
          transcript.add('confirm');
          model.onConfirm(context);
        }
      } else if (_on<HomeView>()) {
        error = 'back on the home screen with no card';
        break;
      } else {
        error = 'on a screen the harness doesn\'t know';
        break;
      }
      await tester.pumpAndSettle();
    }

    return ScenarioRun(
      scenario: s,
      content: content,
      questions: questions,
      transcript: transcript,
      events: events,
      outcome: outcome,
      emergency: emergency,
      finalCheck: finalCheck,
      error: error,
    );
  }

  static bool _on<T extends Widget>() => find.byType(T).evaluate().isNotEmpty;
}

String _text(LocalizedText? t) => t == null ? '-' : '${t.en}|${t.si}|${t.ta}';

/// Everything on an outcome card, as one line (T4).
String describeOutcome(OutcomeCard? card) {
  if (card == null) return 'no card';
  return [
    'band=${card.band.json}',
    'service=${card.service}',
    'facilities=${card.facilities.map((f) => f.id).join('+')}',
    'test=${_text(card.likelyTest)}',
    'signs=${card.warningSigns.map(_text).join('+')}',
    'summary=${card.summary.map((l) => '${_text(l.question)}:${_text(l.answer)}').join('+')}',
    'causes=${card.possibleCauses.map(_text).join('+')}',
    if (card.capped) 'capped',
    if (card.notCovered) 'not covered',
  ].join(' ');
}

/// Everything on an emergency card, as one line (T4).
String describeEmergency(EmergencyCard? card) {
  if (card == null) return 'no card';
  return 'reason=${_text(card.reason)} '
      'facilities=${card.facilities.map((f) => f.id).join('+')}';
}

/// Answers what the scenario says the model reads, or finds nothing.
class _StandInModel implements AnswerExtractor {
  _StandInModel(this._answers, this._events);

  final Map<String, String>? _answers;
  final List<FlowEvent> _events;

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) {
    final answers = _answers;
    final result = answers == null || answers.isEmpty
        ? const ExtractionResult(nothingMatched: true)
        : ExtractionResult(answers: answers);
    _events.add(ExtractEvent(request, result));
    return Future.value(result);
  }
}

class _RecordingMatcher implements RedFlagMatcher {
  _RecordingMatcher(this._inner, this._events);

  final RedFlagMatcher _inner;
  final List<FlowEvent> _events;

  @override
  RedFlagRule? matchText(String rawAnswer, {required AgeBand ageBand}) {
    final rule = _inner.matchText(rawAnswer, ageBand: ageBand);
    _events.add(MatchTextEvent(rawAnswer, rule));
    return rule;
  }

  @override
  RedFlagRule? matchAnswers(
    Map<String, String> answers, {
    required AgeBand ageBand,
  }) {
    final rule = _inner.matchAnswers(answers, ageBand: ageBand);
    _events.add(MatchAnswersEvent(Map.unmodifiable(answers), rule));
    return rule;
  }
}

class _RecordingEngine implements DifferentialEngine {
  _RecordingEngine(this._inner, this._events);

  final DifferentialEngine _inner;
  final List<FlowEvent> _events;

  @override
  EngineStep next(EngineInput input) {
    final step = _inner.next(input);
    _events.add(EngineEvent(input, step));
    return step;
  }
}

/// Never dials: a scenario never taps 1990, and a test must not call.
class _NoDialler implements UrlOpener {
  const _NoDialler();

  @override
  Future<bool> open(Uri uri) async => false;
}
