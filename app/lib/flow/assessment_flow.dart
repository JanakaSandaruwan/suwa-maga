import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../app/routes.dart';
import '../core/contracts/contracts.dart';
import '../features/assessment/assessment_layout.dart'
    show aiProblemLabel, languageOf;
import '../features/assessment/assessment_models.dart';
import '../features/assessment/assessment_scope.dart';
import '../features/emergency/emergency_screen.dart';
import '../features/outcome/outcome_screen.dart';
import '../gemini/gemini_table_generator.dart' show TableGenerator;
import '../gemini/generated_presentation.dart' show generatedIdPrefix;
import '../gemini/table_request.dart';
import 'generated_tree.dart';
import 'patient.dart';

/// One assessment, from "how do you feel" to the outcome card (T17): drives
/// the home, question and check screens (T14) with the red-flag matcher
/// (T08), the differential engine and card builder (T09), and answer
/// extraction (T10).
///
/// Every answer takes the same path, whether tapped, typed, spoken or fixed
/// on the check screen:
///
/// 1. Typed text goes through [RedFlagMatcher.matchText] before any model
///    call (E3). A spoken answer has no text until the model returns its
///    transcript; that is matched before any answer from the call is used.
/// 2. Extracted pairs not in the bank are dropped (C5), and
///    [RedFlagMatcher.matchAnswers] runs on the whole answer set (R1). A hit
///    at either check ends the interview on the emergency card (R2).
/// 3. The engine picks the next question or stops (T3). Once it stops, the
///    check screen plays every answer back (C7); a fix there is a new answer
///    and starts again at 2, with what the patient typed or said matched
///    again first (below). Confirming builds the card.
///
/// **What the patient typed or said** in this interview is kept on it, in
/// memory only: every typed answer, the open prompt's included, and every
/// transcript, as matched at 1. Back doesn't drop it: the answer is undone,
/// but the words were still said. A fix, or a new age band or sex from the
/// profile, matches all of it again with the current patient, then the
/// answers, then runs the engine (R1, E3 order), so a rule limited to the
/// new age band can fire on words typed before the change (R5). A fix alone
/// can't make a text-only rule newly match, since the age band is the
/// matcher's only other input, but it runs the same check. The kept text
/// is never stored or logged; it is dropped when the interview ends (a card,
/// or back home), when a new one starts, and with the app when it closes
/// (P4, X1). Each text went to the model once, as the answer of its own
/// reading, and the kept text is not added to any later reading. One part
/// of it can go into one more request: with a table generator (#161), the
/// words typed or said on the open prompt, and no others, are the problem a
/// Gemini-written table is asked for. What was typed or said as the answer
/// to a question from a table is never in that request.
///
/// The model is only ever reached through [AnswerExtractor], so the request
/// builder in `lib/gemini/` is the one place that talks to Gemini (X1, X2).
/// The call has a timeout, and on any failure the screen asks the patient
/// to tap or type, using nothing from the call. The 1990 button, the warning
/// signs and Back never wait on it (E1, E3).
///
/// Apart from that call the flow is deterministic: no clock (beyond the age
/// band, worked out from the profile when the interview starts, and again if
/// the profile changes), no randomness, so the same answers for the same
/// patient give the same questions and the same card (T4).
///
/// **Unclear answers (C6).** A typed or spoken answer that leaves the
/// question on screen unanswered (uncertain, nothing matched, or about other
/// questions only) marks it unclear, and the engine runs; when it asks the
/// same question again, that screen says so. A question unclear a second
/// time, or answered "I am not sure", goes into [EngineInput.unsure] and is
/// never asked again.
///
/// **Counting (C11).** Each question screen shown counts, re-asks included,
/// and the count goes to the engine, whose cap applies. The open prompt
/// after "Something else" is not a question from the table and doesn't
/// count.
///
/// **The open prompt** ("Something else", or speaking on home) is read
/// against every presentation's questions. `nothing_matched` there, the first
/// answer, gives the not-covered card (C10). Otherwise the presentation is
/// the one whose own questions (not the shared screening ones) the answer
/// filled most, ties to bundle order. The prompt gets two tries in all: a
/// reading that fills none of those questions, or that fails or times out
/// (the prompt has nothing to tap), uses one, and after both the
/// not-covered card shows (D1). Later in the interview, `nothing_matched`
/// just means the question is unclear.
///
/// **Back** goes to the screen before, as it was, undoing the answer given
/// since: question to question, check to the last question, the first
/// question (or the open prompt) to home. Android's back gesture comes here
/// through the screens' `onBack`, so it never closes the app mid-interview.
///
/// **A tapped warning sign** (a question's `watch_for`) opens the emergency
/// card at once, without a reason line: the sign is not a red-flag rule, and
/// the patient knows what they tapped.
///
/// **Voice** stays off (`onSpoken: null`) unless [voice] is set, which waits
/// for the microphone permission (T03, #4). The flow passes a clip straight
/// to [AnswerExtractor.extract], never stores or logs it, holds no reference
/// to it once the call completes, fails or times out, and zero-fills its
/// bytes then. A clip that arrives when no answer can be taken is zero-filled
/// at once.
///
/// **The profile** gives the age band and sex (P2, X2). With no profile
/// saved, an assessment starts on the profile screen instead (A3). Only while
/// no store is wired, until T12 (#13), is everyone [Patient.fallback].
///
/// **A profile changed mid-interview (P3).** The check screen's profile line
/// opens the profile, and when it closes the flow reads it again. A new age
/// band or sex is a new answer, as a fix is (R1): red flags on what the
/// patient typed or said and on the answers so far, then the engine, which
/// may give the emergency card (R5), more questions, or a new check screen.
/// If Back left the check screen while the profile was read, that check runs
/// when the question on screen is answered: for a typed or spoken answer,
/// before the model call (E3). A new age in the same band only
/// changes the profile line; a new name changes nothing. Confirm waits for
/// the read.
///
/// **A problem with no reviewed table (#161).** Only with a [TableGenerator],
/// which `main.dart` makes behind a build switch that is off by default;
/// without one, everything above is all there is. With one, an opening that a
/// reading says names no problem the bundle has a table for gets questions
/// Gemini writes for it, where it got the not-covered card.
///
/// 1. The words have been through the red-flag matcher by then, and so have
///    the answers the reading filled (E3, R1). The table request holds the
///    words typed or said on the open prompt in this interview, the
///    language, the age band and the sex, and nothing else (X1, X2): no
///    answer typed to a question from a table.
/// 2. A waiting screen shows meanwhile, with the 1990 button and a way to
///    leave (E1). Leaving drops the reply when it comes.
/// 3. Any failure ends on the not-covered card, as before: offline, Firebase
///    not started, a failed or late call, `covered: false`, a table the
///    safety check rejects, one that cannot be converted, or a reply that
///    comes after the patient changed the app's language. No error is shown.
/// 4. Otherwise the interview runs through the same loop as any other, with
///    the table's own evaluator as its engine ([GeneratedTree]): every
///    reviewed screening question, then Gemini's. The red-flag rules run on
///    every answer as always. A question Gemini wrote is answered by tapping
///    only, and no request to the model ever lists one, so none of Gemini's
///    words goes back to it.
/// 5. After the check screen, an outcome in the emergency band is the
///    emergency card, which holds reviewed words only. Any other is the
///    card builder's card for a Gemini-written table.
///
/// A reading that failed is not a reading that named no problem: the open
/// prompt's two tries and the not-covered card after them are unchanged.
/// A choice tapped on home still runs its reviewed table.
class AssessmentFlow extends ChangeNotifier implements AssessmentDriver {
  /// Callers name the private parameters without the underscore:
  /// `content:`, `redFlags:`, `engine:`, `cards:`, `extractor:`, `profiles:`,
  /// `tables:`.
  AssessmentFlow({
    required this._content,
    required this._redFlags,
    required this._engine,
    required this._cards,
    required this._extractor,
    this._profiles,
    this._tables,
    this.voice = false,
    this.timeout = defaultTimeout,
    int Function()? year,
  }) : _year = year ?? (() => DateTime.now().year);

  /// How long a typed or spoken answer may take to read before the screen
  /// asks the patient to tap or type instead. Long enough for a 30-second
  /// clip on a slow connection.
  static const defaultTimeout = Duration(seconds: 20);

  final ContentBundle _content;
  final RedFlagMatcher _redFlags;
  final DifferentialEngine _engine;
  final CardBuilder _cards;
  final AnswerExtractor _extractor;

  /// The profile (P2). With a store but no saved profile, an assessment
  /// starts on the profile screen (A3). Null only until T12 (#13) is wired
  /// into `main.dart`; meanwhile every patient is [Patient.fallback].
  final ProfileStore? _profiles;

  /// Writes a table for a problem no reviewed table covers (#161). Null
  /// unless `main.dart` made one: such a problem then gets the not-covered
  /// card, and no table request is ever built.
  final TableGenerator? _tables;

  /// Whether the home and question screens offer the speak button.
  final bool voice;
  final Duration timeout;

  /// The current year, for the age band.
  final int Function() _year;

  _Interview? _interview;
  int _starts = 0;
  bool _homeBusy = false;
  AssessmentNotice? _homeNotice;
  QuestionModel? _question;
  CheckModel? _check;

  @override
  HomeModel get home => HomeModel(
    presentations: _content.presentations,
    onChoose: _onChoose,
    onSomethingElse: _onSomethingElse,
    onSpoken: voice ? _onHomeSpoken : null,
    busy: _homeBusy,
    notice: _homeNotice,
    anyProblem: _tables != null,
  );

  @override
  QuestionModel? get question => _question;

  @override
  CheckModel? get check => _check;

  // Home.

  Future<void> _onChoose(BuildContext context, String presentationId) async {
    final presentation = _content.presentation(presentationId);
    if (presentation == null || _homeBusy) return;
    final interview = await _begin(context);
    if (interview == null || !context.mounted) return;
    _advance(context, interview, _State(presentation: presentation));
  }

  Future<void> _onSomethingElse(BuildContext context) async {
    if (_homeBusy) return;
    final interview = await _begin(context);
    if (interview == null || !context.mounted) return;
    _push(context, interview, _Ask(const _State(), number: 1));
  }

  Future<void> _onHomeSpoken(BuildContext context, SpokenAnswer clip) async {
    if (_homeBusy) return _wipe(clip);
    final interview = await _begin(context);
    if (interview == null || !context.mounted) return _wipe(clip);
    final result = await _read(context, interview, null, clip);
    if (result == null || !context.mounted) return;
    // E3: the transcript before any answer from the call is used.
    if (_textHit(context, interview, result.transcript!, opening: true)) {
      return;
    }
    _useOpening(context, interview, null, result);
  }

  /// Starts a new interview for the profile's patient. Null when a later
  /// start overtook this one, or when there is no profile yet: the patient
  /// then goes to the profile screen first (A3), so nobody is assessed with
  /// a guessed age band or sex.
  Future<_Interview?> _begin(BuildContext context) async {
    final start = ++_starts;
    final store = _profiles;
    final profile = await store?.load();
    if (start != _starts || !context.mounted) return null;
    final Patient patient;
    if (profile != null) {
      patient = Patient.fromProfile(profile, year: _year());
    } else if (store == null) {
      // Only until T12 (#13) is wired into main.dart; see Patient.fallback.
      patient = Patient.fallback;
    } else {
      context.go(Routes.profile);
      return null;
    }
    _homeNotice = null;
    // P4: nothing typed or said in an earlier interview carries over.
    _interview?.said.clear();
    _interview?.opening.clear();
    return _interview = _Interview(patient);
  }

  // Question screen.

  void _onAnswer(_Ask step, BuildContext context, String id, String answer) {
    final interview = _current(step);
    final question = step.question;
    if (interview == null || step.busy || question == null) return;
    if (question.id != id || question.answer(answer) == null) return;
    _advance(context, interview, step.state.answer({id: answer}), from: id);
  }

  void _onNotSure(_Ask step, BuildContext context, String id) {
    final interview = _current(step);
    if (interview == null || step.busy || step.question?.id != id) return;
    _advance(context, interview, step.state.notSure(id), from: id);
  }

  Future<void> _onTyped(_Ask step, BuildContext context, String text) async {
    final interview = _current(step);
    // #161: a question Gemini wrote takes taps only.
    if (interview == null || step.busy || step.generated) return;
    // E3: red flags on the raw text, before any model call.
    if (_textHit(context, interview, text, opening: step.question == null)) {
      return;
    }
    if (_recheckHit(context, interview, step)) return;
    final result = await _read(context, interview, step, TypedAnswer(text));
    if (result == null || !context.mounted) return;
    _useReading(context, interview, step, result);
  }

  Future<void> _onSpoken(
    _Ask step,
    BuildContext context,
    SpokenAnswer clip,
  ) async {
    final interview = _current(step);
    if (interview == null || step.busy || step.generated) return _wipe(clip);
    // E3: what is known before the call is checked before it.
    if (_recheckHit(context, interview, step)) return _wipe(clip);
    final result = await _read(context, interview, step, clip);
    if (result == null || !context.mounted) return;
    // E3: the transcript before any answer from the call is used.
    if (_textHit(
      context,
      interview,
      result.transcript!,
      opening: step.question == null,
    )) {
      return;
    }
    _useReading(context, interview, step, result);
  }

  /// Works on any screen, busy or not, and whatever the interview's state:
  /// the emergency path never waits (E3).
  void _onWarningSign(BuildContext context, LocalizedText sign) {
    if (!context.mounted) return;
    _emergency(context, _cards.emergency(null));
  }

  // Check screen.

  void _onConfirm(_Check step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    // The profile was just closed and is still being read: confirm once it
    // is, and only if this check screen still stands. A new age band or sex
    // replaces it, and the card must not be built for the old patient.
    if (interview.reloading case final reloading?) {
      unawaited(
        reloading.then((_) {
          if (context.mounted) _onConfirm(step, context);
        }),
      );
      return;
    }
    _advance(context, interview, step.state, confirmed: true);
  }

  void _onFix(_Check step, BuildContext context, String id, String answer) {
    final interview = _current(step);
    final question = step.state.presentation?.question(id);
    if (interview == null || question?.answer(answer) == null) return;
    if (step.state.answers[id] == answer) return;
    // R1: a fix is a new answer: red flags, what was typed or said first,
    // then the engine.
    interview.recheck = true;
    _advance(context, interview, step.state.answer({id: answer}));
  }

  void _onFixNotSure(_Check step, BuildContext context, String id) {
    final interview = _current(step);
    if (interview == null || step.state.presentation?.question(id) == null) {
      return;
    }
    if (step.state.unsure.contains(id)) return;
    interview.recheck = true;
    _advance(context, interview, step.state.notSure(id));
  }

  void _onChangeProblem(_Check step, BuildContext context) {
    if (_current(step) == null) return;
    _finish();
    context.go(Routes.home);
  }

  /// The patient closed the profile they opened from the check screen (P3).
  /// It is read again and becomes the interview's patient. A new age band or
  /// sex is a new answer, as a fix is (R1), and what the patient typed or
  /// said is matched again first: a rule limited to the new age band may
  /// match words typed before (R5). A new age in the same band only changes
  /// the profile line; a new name changes nothing. A profile that can't be
  /// read leaves the patient as it was.
  Future<void> _onProfileClosed(_Check step, BuildContext context) async {
    final interview = _current(step);
    final store = _profiles;
    if (interview == null || store == null) return;
    final reading = store.load().catchError((Object _) => null);
    interview.reloading = reading;
    final profile = await reading;
    if (identical(interview.reloading, reading)) interview.reloading = null;
    // The interview ended meanwhile: the next one reads the profile afresh.
    if (profile == null || !identical(_interview, interview)) return;

    final before = interview.patient;
    final after = Patient.fromProfile(profile, year: _year());
    interview.patient = after;
    final changed = after.ageBand != before.ageBand || after.sex != before.sex;
    // Before the next answers are used: at once on the check screen, or when
    // Back left it meanwhile, once the question on screen is answered, and
    // for a typed or spoken answer before the model call (E3).
    if (changed) interview.recheck = true;
    // On a question, its answer runs the engine with the new patient.
    final top = interview.top;
    if (top is! _Check || !context.mounted) return;
    if (changed) {
      _advance(context, interview, top.state);
    } else if (after.age != before.age) {
      _show(context, interview, top, from: top);
    }
  }

  // Both.

  void _onBack(_Step step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    interview.steps.removeLast();
    final previous = interview.top;
    if (previous == null) {
      _finish();
      context.go(Routes.home);
      return;
    }
    if (previous is _Ask) {
      previous
        ..busy = false
        ..notice = null;
    }
    _show(context, interview, previous, from: step);
  }

  // The interview.

  /// Red flags on the answer set (after a fix or a new age band or sex, on
  /// what was typed or said first), then the engine: the next question, the
  /// check screen, or with [confirmed] the card. [from] is the question just
  /// answered, so that asking it again is shown as a re-ask (C6).
  void _advance(
    BuildContext context,
    _Interview interview,
    _State state, {
    String? from,
    bool confirmed = false,
  }) {
    final presentation = state.presentation!;
    final rule = _redFlagIn(interview, state.answers);
    if (rule != null) return _emergency(context, _cards.emergency(rule));

    // #161: a Gemini-written table has an evaluator of its own. Every other
    // presentation runs on the reviewed engine.
    final tree = interview.tree;
    final engine = tree != null && identical(tree.presentation, presentation)
        ? tree.engine
        : _engine;
    final next = engine.next(
      EngineInput(
        presentationId: presentation.id,
        answers: state.answers,
        ageBand: interview.patient.ageBand,
        sex: interview.patient.sex,
        questionsShown: state.shown,
        unsure: state.unsure,
      ),
    );
    switch (next) {
      case AskQuestion(:final questionId):
        final question =
            presentation.question(questionId) ??
            (throw StateError('The engine asked $questionId, not in the bank'));
        final shown = state.shown + 1;
        _push(
          context,
          interview,
          _Ask(
            state.showing(questionId),
            question: question,
            number: shown,
            notice: questionId == from ? AssessmentNotice.askAgain : null,
          ),
        );
      case EngineOutcome(band: UrgencyBand.emergency)
          when confirmed && presentation.aiWritten:
        // #161: the emergency card, which holds reviewed words only. The
        // table gave no reviewed reason to show, so the card has none.
        _emergency(context, _cards.emergency(null));
      case EngineOutcome() when confirmed:
        _finish();
        OutcomeScreen.open(
          context,
          _cards.outcome(
            presentation: presentation,
            result: next,
            answers: state.answers,
          ),
        );
      case NotCovered() when confirmed:
        _finish();
        OutcomeScreen.open(
          context,
          _cards.notCovered(presentation: presentation, answers: state.answers),
        );
      case EngineOutcome() || NotCovered():
        // C7: every answer is played back before any outcome. A fix that
        // leaves the engine stopped replaces the check screen.
        _push(
          context,
          interview,
          _Check(state),
          replace: interview.top is _Check,
        );
    }
  }

  /// Uses a reading of the answer to [step], a question from the table.
  void _useReading(
    BuildContext context,
    _Interview interview,
    _Ask step,
    ExtractionResult result,
  ) {
    final presentation = step.state.presentation;
    final question = step.question;
    if (presentation == null || question == null) {
      return _useOpening(context, interview, step, result);
    }
    final answers = _inBank(result.answers, _bank([presentation]));
    var state = step.state.answer(answers);
    // C6: the question on screen is asked again rather than guessed.
    if (!answers.containsKey(question.id)) {
      state = state.unclearAnswer(question.id);
    }
    _advance(context, interview, state, from: question.id);
  }

  /// Uses a reading of the open prompt: on home ([step] null) or after
  /// "Something else".
  void _useOpening(
    BuildContext context,
    _Interview interview,
    _Ask? step,
    ExtractionResult result,
  ) {
    final answers = _inBank(result.answers, _bank(_content.presentations));
    final rule = _redFlagIn(interview, answers);
    if (rule != null) return _emergency(context, _cards.emergency(rule));

    final presentation = _presentationFor(answers);
    if (result.nothingMatched ||
        (presentation == null && (step?.lastTry ?? false))) {
      // C10: the first answer fits no presentation.
      return _noTable(context, interview, answers);
    }
    if (presentation == null) {
      // C6: something was said, but nothing that tells us the problem.
      _push(
        context,
        interview,
        _Ask(
          const _State(),
          number: 2,
          notice: AssessmentNotice.askAgain,
          lastTry: true,
        ),
      );
      return;
    }
    // Only the chosen presentation's answers carry over: the shared
    // screening questions are in every bank, so their answers stay. Answers
    // to another presentation's own questions are set aside, because its
    // table isn't the one walked: neither the engine nor the card could use
    // them, and the check screen plays back only what is used (C7).
    _advance(
      context,
      interview,
      _State(
        presentation: presentation,
        answers: _inBank(answers, _bank([presentation])),
      ),
    );
  }

  /// The not-covered card, for an opening that names no problem we cover
  /// (C10, D1). Offline content: the OPD and the warning signs.
  void _notCovered(BuildContext context) {
    _finish();
    OutcomeScreen.open(context, _cards.notCovered());
  }

  /// An opening that names no problem a reviewed table covers (C10), as a
  /// reading said: [answers] are what it filled. With no generator that is
  /// the not-covered card. With one (#161), Gemini is asked to write a table
  /// for the patient's words.
  void _noTable(
    BuildContext context,
    _Interview interview,
    Map<String, String> answers,
  ) {
    final tables = _tables;
    if (tables == null) return _notCovered(context);
    unawaited(_writeTable(context, interview, tables, answers));
  }

  /// Asks [tables] for a table, with the waiting screen up meanwhile, then
  /// starts the interview from it. Any failure gives the not-covered card.
  ///
  /// E3 holds: every text in [_Interview.opening], as every text in
  /// [_Interview.said], went through [RedFlagMatcher.matchText] when it was
  /// typed, or when its transcript came back, and [answers] went through
  /// [RedFlagMatcher.matchAnswers] in [_useOpening]. Neither the 1990 button
  /// nor Back waits on the call.
  Future<void> _writeTable(
    BuildContext context,
    _Interview interview,
    TableGenerator tables,
    Map<String, String> answers,
  ) async {
    // X1, X2: the patient's own words, the language, the age band and the
    // sex. Nothing else exists on a TableRequest. The words are what was
    // typed or said on the open prompt in this interview, oldest first, and
    // only that ([_Interview.opening]): not [_Interview.said], which also
    // holds what was typed as an answer to a question from a table, and
    // which Back does not empty.
    final request = TableRequest(
      problem: interview.opening.join('\n'),
      language: languageOf(context),
      ageBand: interview.patient.ageBand,
      sex: interview.patient.sex,
    );
    // The waiting screen takes the place of the screen [context] belongs to,
    // which is gone by the time the reply comes. The router's navigator
    // outlives both.
    final navigator = GoRouter.of(context).routerDelegate.navigatorKey;
    final wait = _Wait();
    _push(context, interview, wait);

    GeneratedTree? tree;
    try {
      final table = await tables.generate(request);
      tree = GeneratedTree.from(
        table,
        content: _content,
        label: aiProblemLabel(),
      );
    } catch (_) {
      // Offline, Firebase not started, a failed or late call, `covered:
      // false`, a table the safety check rejects, or one that cannot be
      // converted: all alike to the patient. Nothing is logged: an error may
      // hold their words.
      tree = null;
    }

    // The patient left the waiting screen, or the interview ended: drop the
    // reply.
    if (!identical(_interview, interview) || !identical(interview.top, wait)) {
      return;
    }
    final here = navigator.currentContext;
    if (here == null || !here.mounted) return;
    // The patient changed the app's language during the wait: the table is
    // in the language it was asked for in, and its questions would stand in
    // one language among reviewed text in another. A failure like the rest.
    if (languageOf(here) != request.language) tree = null;
    if (tree == null) return _notCovered(here);

    // The waiting screen is not a step to come back to: Back from the first
    // question goes to the open prompt, or home.
    interview.steps.removeLast();
    interview.tree = tree;
    // The reading's answers to the screening questions carry over, as they
    // do into a reviewed presentation. It cannot have answered a question
    // Gemini wrote: none is ever in a request.
    _advance(
      here,
      interview,
      _State(
        presentation: tree.presentation,
        answers: _inBank(answers, _bank([tree.presentation])),
      ),
    );
  }

  /// The presentation whose own questions [answers] fill most, ties to
  /// bundle order; null if they fill none. Shared screening questions
  /// (`ask_first`) don't tell presentations apart, so they don't count.
  Presentation? _presentationFor(Map<String, String> answers) {
    Presentation? best;
    var most = 0;
    for (final p in _content.presentations) {
      final filled = p.questions
          .where((q) => !q.askFirst && answers.containsKey(q.id))
          .length;
      if (filled > most) {
        best = p;
        most = filled;
      }
    }
    return best;
  }

  /// Sends [answer] to the model for [step] (home when null), with the
  /// screen busy meanwhile. Null when the patient has moved on, or when the
  /// call failed, timed out, or a spoken answer came back without a
  /// transcript; then the screen asks them to tap or type (E3). The open
  /// prompt has nothing to tap, so there a failure uses up one of its two
  /// tries, and after both the not-covered card shows (D1): offline, and
  /// until Firebase is started (T03), every call fails.
  Future<ExtractionResult?> _read(
    BuildContext context,
    _Interview interview,
    _Ask? step,
    PatientAnswer answer,
  ) async {
    final presentation = step?.state.presentation;
    final request = ExtractionRequest(
      answer: answer,
      language: languageOf(context),
      ageBand: interview.patient.ageBand,
      sex: interview.patient.sex,
      questions: _bank(
        presentation == null ? _content.presentations : [presentation],
      ),
      currentQuestionId: step?.question?.id,
    );
    _setBusy(interview, step, busy: true);

    ExtractionResult? result;
    try {
      result = await _extractor.extract(request).timeout(timeout);
      if (answer is SpokenAnswer && (result.transcript?.trim() ?? '') == '') {
        result = null;
      }
    } catch (_) {
      // Network, App Check, quota, a broken response or the timeout: the
      // details don't matter to the patient, and logging could leak.
      result = null;
    } finally {
      if (answer is SpokenAnswer) _wipe(answer);
    }

    // The patient left the screen (Back, a warning sign) or the interview
    // ended meanwhile: drop the result.
    if (!identical(_interview, interview) || !identical(interview.top, step)) {
      return null;
    }
    if (result != null && context.mounted) {
      _setBusy(interview, step, busy: false);
      return result;
    }
    if (step != null && step.question == null && context.mounted) {
      if (step.lastTry) {
        _notCovered(context);
        return null;
      }
      step.lastTry = true;
    }
    _setBusy(interview, step, busy: false, notice: AssessmentNotice.tapOrType);
    return null;
  }

  /// R2: a red flag in typed text or a transcript ends the interview. The
  /// text is kept on the interview, to match again if the patient changes.
  /// [opening] says it was typed or said on the open prompt, not as the
  /// answer to a question from a table: only such a text may become the
  /// problem a Gemini-written table is asked for (#161).
  bool _textHit(
    BuildContext context,
    _Interview interview,
    String text, {
    required bool opening,
  }) {
    interview.said.add(text);
    if (opening) interview.opening.add(text);
    final rule = _redFlags.matchText(text, ageBand: interview.patient.ageBand);
    if (rule == null) return false;
    _emergency(context, _cards.emergency(rule));
    return true;
  }

  /// R1: the rule the whole answer set [answers] triggers, or null. After a
  /// fix or a new age band or sex ([_Interview.recheck]), everything the
  /// patient typed or said in this interview is matched first, again, with
  /// the current patient: text before answers, as at the first check (E3),
  /// so a rule limited to the new age band can fire on earlier words (R5).
  RedFlagRule? _redFlagIn(_Interview interview, Map<String, String> answers) {
    final ageBand = interview.patient.ageBand;
    if (interview.recheck) {
      interview.recheck = false;
      for (final said in interview.said) {
        final rule = _redFlags.matchText(said, ageBand: ageBand);
        if (rule != null) return rule;
      }
    }
    return _redFlags.matchAnswers(answers, ageBand: ageBand);
  }

  /// A new age band or sex not yet checked: the profile read landed after
  /// Back left the check screen ([_Interview.recheck]). A typed or spoken
  /// answer to [step] runs that check, kept text then the answers so far,
  /// before its model call, so the emergency card never waits on the call
  /// and still shows when it fails (E3).
  bool _recheckHit(BuildContext context, _Interview interview, _Ask step) {
    if (!interview.recheck) return false;
    final rule = _redFlagIn(interview, step.state.answers);
    if (rule == null) return false;
    _emergency(context, _cards.emergency(rule));
    return true;
  }

  void _emergency(BuildContext context, EmergencyCard card) {
    _finish();
    EmergencyScreen.open(context, card);
  }

  /// Ends the interview. The screens keep their last models until they are
  /// gone; callbacks from them find no interview and do nothing.
  void _finish() {
    // P4, X1: what the patient typed or said goes with the interview.
    _interview?.said.clear();
    _interview?.opening.clear();
    _interview = null;
    _homeBusy = false;
    _homeNotice = null;
    notifyListeners();
  }

  _Interview? _current(_Step step) {
    final interview = _interview;
    return interview != null && identical(interview.top, step)
        ? interview
        : null;
  }

  void _push(
    BuildContext context,
    _Interview interview,
    _Step step, {
    bool replace = false,
  }) {
    final from = interview.top;
    if (replace) interview.steps.removeLast();
    interview.steps.add(step);
    _show(context, interview, step, from: from);
  }

  /// Shows [step]: its model first, then the route, unless the screen it
  /// replaces is on the same route (question to question, or to and from the
  /// waiting screen, which the question route shows): the new model swaps it
  /// in place.
  void _show(
    BuildContext context,
    _Interview interview,
    _Step step, {
    _Step? from,
  }) {
    switch (step) {
      case _Ask():
        _question = _questionModel(step);
      case _Wait():
        _question = QuestionModel.preparing(
          onBack: (context) => _onBack(step, context),
        );
      case _Check():
        _check = _checkModel(interview, step);
    }
    notifyListeners();
    if (from?.route == step.route) return;
    context.go(step.route);
  }

  void _setBusy(
    _Interview interview,
    _Ask? step, {
    required bool busy,
    AssessmentNotice? notice,
  }) {
    if (step == null) {
      _homeBusy = busy;
      if (!busy) _homeNotice = notice;
    } else {
      step.busy = busy;
      if (!busy) step.notice = notice ?? step.notice;
      _question = _questionModel(step);
    }
    notifyListeners();
  }

  QuestionModel _questionModel(_Ask step) => QuestionModel(
    question: step.question,
    number: step.number,
    busy: step.busy,
    notice: step.notice,
    // #161: the screen says who wrote the question, and takes taps only.
    aiWritten: step.generated,
    onAnswer: (context, id, answer) => _onAnswer(step, context, id, answer),
    onNotSure: (context, id) => _onNotSure(step, context, id),
    onTyped: (context, text) => unawaited(_onTyped(step, context, text)),
    onSpoken: voice && !step.generated
        ? (context, clip) => unawaited(_onSpoken(step, context, clip))
        : null,
    onWarningSign: _onWarningSign,
    onBack: (context) => _onBack(step, context),
  );

  CheckModel _checkModel(_Interview interview, _Check step) {
    final patient = interview.patient;
    return CheckModel(
      presentation: step.state.presentation!,
      answers: step.state.answers,
      asked: step.state.asked,
      unsure: step.state.unsure,
      age: patient.age,
      sex: patient.age == null ? null : patient.sex,
      onConfirm: (context) => _onConfirm(step, context),
      onFix: (context, id, answer) => _onFix(step, context, id, answer),
      onFixNotSure: (context, id) => _onFixNotSure(step, context, id),
      onChangeProblem: (context) => _onChangeProblem(step, context),
      // With no store there is no profile to open.
      onProfileClosed: _profiles == null
          ? null
          : (context) => unawaited(_onProfileClosed(step, context)),
      onBack: (context) => _onBack(step, context),
    );
  }

  /// The questions the model may answer: question id to answer ids, from
  /// [presentations] in bundle order. Question ids are global.
  ///
  /// Never a question Gemini wrote (#161): those take taps only. So of a
  /// Gemini-written table, only its reviewed screening questions are here,
  /// and no request to the model lists an id or a word the model wrote.
  static Map<String, List<String>> _bank(Iterable<Presentation> presentations) {
    final bank = <String, List<String>>{};
    for (final p in presentations) {
      for (final q in p.questions) {
        if (q.id.startsWith(generatedIdPrefix)) continue;
        bank.putIfAbsent(q.id, () => [for (final a in q.answers) a.id]);
      }
    }
    return bank;
  }

  /// C5: only pairs the bank has.
  static Map<String, String> _inBank(
    Map<String, String> answers,
    Map<String, List<String>> bank,
  ) => {
    for (final MapEntry(key: id, value: answer) in answers.entries)
      if (bank[id]?.contains(answer) ?? false) id: answer,
  };

  static void _wipe(SpokenAnswer clip) {
    try {
      clip.audio.fillRange(0, clip.audio.length, 0);
    } on UnsupportedError {
      // An unmodifiable view: its owner wipes it.
    }
  }
}

/// One assessment: who it is for, and the screens shown, newest last.
class _Interview {
  _Interview(this.patient);

  /// From the profile when the interview starts, and again when the patient
  /// closes the profile they opened from the check screen.
  Patient patient;

  /// The profile being read again; Confirm waits for it.
  Future<Object?>? reloading;

  /// What the patient typed, and the transcripts of what they said, in this
  /// interview, oldest first: every text [AssessmentFlow._textHit] matched.
  /// In memory only, and only here: never stored or logged, and cleared when
  /// the interview ends or another starts (P4, X1). Each text went to the
  /// model once, as the answer of its own reading; this list is never put
  /// into a request. [opening] is the part of it that may be.
  final List<String> said = [];

  /// The texts in [said] that were typed or said on the open prompt (on
  /// home, or after "Something else"), oldest first: the patient's own words
  /// for their problem. A text typed or said as the answer to a question
  /// from a table is never here. With a table generator (#161) these words,
  /// and no others, are the problem a Gemini-written table is asked for.
  /// Kept and cleared as [said] is; Back does not drop them.
  final List<String> opening = [];

  /// Whether [said] is matched again, with the current patient, before the
  /// next answers are used: set by a fix and by a new age band or sex.
  bool recheck = false;

  /// The table Gemini wrote for this interview's problem, once it has
  /// (#161). Its evaluator runs its presentation and no other.
  GeneratedTree? tree;

  final List<_Step> steps = [];

  _Step? get top => steps.lastOrNull;
}

/// The answers at one point of the interview: what the engine reads and the
/// check screen plays back. Immutable, so Back can return to an earlier one.
@immutable
class _State {
  const _State({
    this.presentation,
    this.answers = const {},
    this.unsure = const {},
    this.unclear = const {},
    this.asked = const {},
    this.shown = 0,
  });

  /// Null on the open prompt, before the problem is known.
  final Presentation? presentation;

  /// Question id to answer id; only pairs in the presentation's bank.
  final Map<String, String> answers;

  /// "I am not sure", or unclear twice (C6): never asked again.
  final Set<String> unsure;

  /// Questions whose typed or spoken answer was unclear once (C6).
  final Set<String> unclear;

  /// Questions that had their own screen (the check screen lists the rest
  /// under "Also told us").
  final Set<String> asked;

  /// Question screens shown, re-asks included (C11).
  final int shown;

  _State _copy({
    Map<String, String>? answers,
    Set<String>? unsure,
    Set<String>? unclear,
    Set<String>? asked,
    int? shown,
  }) => _State(
    presentation: presentation,
    answers: Map.unmodifiable(answers ?? this.answers),
    unsure: Set.unmodifiable(unsure ?? this.unsure),
    unclear: Set.unmodifiable(unclear ?? this.unclear),
    asked: Set.unmodifiable(asked ?? this.asked),
    shown: shown ?? this.shown,
  );

  /// New answers. The latest word on a question wins, so an answer takes it
  /// out of [unsure].
  _State answer(Map<String, String> pairs) => _copy(
    answers: {...answers, ...pairs},
    unsure: unsure.difference(pairs.keys.toSet()),
  );

  _State notSure(String id) =>
      _copy(answers: {...answers}..remove(id), unsure: {...unsure, id});

  /// The answer to [id] was unclear: the first time it may be asked again,
  /// the second time it is unsure (C6).
  _State unclearAnswer(String id) =>
      unclear.contains(id) ? notSure(id) : _copy(unclear: {...unclear, id});

  /// [id] gets a screen of its own: one more shown (C11).
  _State showing(String id) => _copy(asked: {...asked, id}, shown: shown + 1);
}

sealed class _Step {
  _Step(this.state);

  final _State state;

  /// The route that shows this step.
  String get route;
}

/// A question screen; the open prompt when [question] is null.
final class _Ask extends _Step {
  _Ask(
    super.state, {
    this.question,
    required this.number,
    this.notice,
    this.lastTry = false,
  });

  final Question? question;
  final int number;
  AssessmentNotice? notice;
  bool busy = false;

  /// Whether Gemini wrote [question] (#161): then it takes taps only, and
  /// its screen says who wrote it. A reviewed id never has this prefix.
  bool get generated => question?.id.startsWith(generatedIdPrefix) ?? false;

  @override
  String get route => Routes.question;

  /// The open prompt gets two tries in all, whether a reading named no
  /// problem or failed. On its last try, the next such reading gives the
  /// not-covered card.
  bool lastTry;
}

/// The waiting screen, while Gemini writes a table (#161). On the question
/// route, and never left in the steps once the reply has come.
final class _Wait extends _Step {
  _Wait() : super(const _State());

  @override
  String get route => Routes.question;
}

final class _Check extends _Step {
  _Check(super.state);

  @override
  String get route => Routes.check;
}
