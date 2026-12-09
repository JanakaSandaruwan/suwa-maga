import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../app/routes.dart';
import '../core/contracts/contracts.dart';
import '../engine/card/reviewed_table_signs.dart' show withReviewedTableSigns;
import '../features/assessment/assessment_layout.dart'
    show aiProblemLabel, languageOf;
import '../features/assessment/assessment_models.dart';
import '../features/assessment/assessment_scope.dart';
import '../features/emergency/emergency_screen.dart';
import '../features/outcome/outcome_screen.dart';
import '../features/report/report_step.dart';
import '../gemini/gemini_report_reader.dart' show ReportReader;
import '../gemini/gemini_table_generator.dart' show TableGenerator;
import '../gemini/generated_presentation.dart' show generatedIdPrefix;
import '../gemini/report_values.dart' show ReportValues;
import '../gemini/table_request.dart';
import '../report/report_crop.dart';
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
///    the answer set as always. A question Gemini wrote is answered by
///    tapping only, and no request to the model ever lists one, so none of
///    Gemini's words goes back to it.
/// 5. After the check screen, an outcome in the emergency band is the
///    emergency card, which holds reviewed words only. Any other is the
///    card builder's card for a Gemini-written table.
///
/// A reading that failed is not a reading that named no problem: the open
/// prompt's two tries and the not-covered card after them are unchanged.
///
/// **A problem that has a reviewed table (#176).** Only with a
/// [TableGenerator] and a danger check, which `main.dart` makes together
/// behind the same switch; without both, a choice tapped on home, or words
/// read as one, runs its reviewed table whole, as above. With both, the
/// reviewed table keeps two jobs and Gemini writes the rest.
///
/// 1. **The danger check first.** The reviewed engine on a copy of the
///    table in which only the emergency band is left to settle
///    (`dangerCheckTable`): the table's screening questions, then only the
///    questions that can rule an emergency cause out. The red-flag rules run
///    on every answer, as on any reviewed question.
/// 2. **An emergency there is today's.** When the danger check's outcome is
///    in the emergency band, the reviewed engine takes the answers and goes
///    on from the reviewed table: its questions where the card is not yet
///    settled, the check screen, and the card the table gives today.
/// 3. **Otherwise a tree request,** holding the patient's own words from
///    the open prompt, or the reviewed label of the problem they tapped; the
///    language, the age band and the sex; and every reviewed question that
///    has an answer, with that answer, as reviewed text (X1, X2). The
///    waiting screen shows meanwhile, as in 2 above.
/// 4. **Then Gemini's questions,** answered by tapping only and marked. The
///    reviewed questions are not asked again and their answers are kept:
///    the check screen plays them back with the rest and each can be fixed
///    there. After every answer and every fix the red-flag rules and the
///    danger check run again on the reviewed answers, so a fix can still
///    lead to a reviewed question or to today's emergency card.
/// 5. **A tree is used only for the request it was written for.** A fix to
///    a reviewed answer, or a new age band, sex or language, makes another
///    request: a second wait, a second call and new questions. When fixes
///    lead back to the answers a tree was written for, that tree is used
///    again, with the answers already given to its questions.
/// 6. **The card** is the card after a Gemini-written table, never below
///    "see a doctor today". Its reviewed warning signs are the reviewed
///    table's, whole and first, and then those of the not-covered card that
///    the table's list lacks.
/// 7. **A tree that fails goes on from the hard-coded table,** with every
///    answer to it kept and none asked again, and the interview stays there:
///    the failures of 3 above, and a table the evaluator refuses. Never the
///    not-covered card and never an error.
/// 8. **So does leaving the waiting screen.** The reply is dropped, and from
///    the patient's next answer the check goes on from the hard-coded table
///    and asks for no tree again: nobody has to wait out a call to carry on.
///
/// **A test report (#163).** Only with a [ReportReader], which `main.dart`
/// makes with the table generator, behind the same switch; without one, no
/// report is asked for and everything above is all there is. With one, a
/// check that reaches questions Gemini writes asks once, before the first of
/// them, whether the patient has a recent test report.
///
/// 1. **When.** For a problem with a reviewed table: when the danger check
///    has found no emergency, before the tree request. For a problem with
///    none: after the reviewed screening questions, before the first question
///    Gemini wrote. So never before the danger check, and never on the way
///    to today's emergency card.
/// 2. **Three choices:** a photo, typing, or no report. The screen opens the
///    photo screen itself and hands the flow the framed crop and nothing
///    else. The flow passes that crop to the reader, keeps no reference to it
///    afterwards and never stores it; a waiting screen shows meanwhile, with
///    the 1990 button and a way to stop. The reader builds the request: the
///    flow builds none and names no transport.
/// 3. **The values screen, always.** What was read is only a start: the
///    patient sees each value as read beside the value the app will use,
///    changes, removes or adds values, and confirms. Nothing reaches a
///    request before that: it is C7 for the report, and the one guard
///    against a wrong unit. A read that fails, is late or comes back empty,
///    or whose wait the patient stops, opens the same screen with a line
///    that the photo was not read: the patient types, or goes on without a
///    report. Never an error and never a dead end.
/// 4. **What is confirmed goes into the tree request** as
///    `TableRequest.testValues`: tests, numbers and units, and no text (X1,
///    X2). With a reviewed table that is the one request after the danger
///    check, so no extra call; the comparison of requests reads the values,
///    so other values make another request (5 above). With no reviewed table
///    the tree was written before the screening questions: a second tree is
///    asked for, with the values and the screening answers, and used in
///    place of the first. When that fails, or the patient leaves its wait,
///    the first goes on. "No report" makes no call.
/// 5. **When the tree that would carry the values does not come,** because
///    the request fails or the patient leaves its wait, the check goes on
///    without them: from the hard-coded table, or with the first tree of a
///    problem that has no table. From then on no request can carry a value,
///    so no report is asked for in that check and no photo is read: the
///    report question and the values screen are taken off the steps, and
///    Back cannot return to them. If the patient had confirmed values, the
///    next screen says once that the app could not use them and to show the
///    report to the doctor ([AssessmentNotice.reportNotUsed]): the next
///    question, or the check screen when no question is left. Never the
///    card.
/// 6. **The answer is part of the state** ([_State.report]): a fix, a new
///    age band or a change of table keeps it, so the question is asked once
///    in a check, and Back to before it undoes it. It is dropped with the
///    interview, like every answer, and stored nowhere (P4, X3).
/// 7. **A report never lowers the urgency,** and no rule here reads a value:
///    the red-flag rules, the danger check, the evaluator and its floor are
///    as they were. The values only go to Gemini, to write the questions.
///
/// The red-flag rules name reviewed question ids only. They fire on an
/// answer to a reviewed question and on typed or spoken words, never on a
/// tap on a question Gemini wrote.
class AssessmentFlow extends ChangeNotifier implements AssessmentDriver {
  /// Callers name the private parameters without the underscore:
  /// `content:`, `redFlags:`, `engine:`, `cards:`, `extractor:`, `profiles:`,
  /// `tables:`, `dangerCheck:`, `reports:`.
  AssessmentFlow({
    required this._content,
    required this._redFlags,
    required this._engine,
    required this._cards,
    required this._extractor,
    this._profiles,
    this._tables,
    this._dangerCheck,
    this._reports,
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

  /// Writes a table for a problem no reviewed table covers (#161), and with
  /// [_dangerCheck] for one that has a reviewed table (#176). Null unless
  /// `main.dart` made one: then a problem with no table gets the not-covered
  /// card, a reviewed table runs whole, and no table request is ever built.
  final TableGenerator? _tables;

  /// The danger check of the reviewed tables (#176): the reviewed engine
  /// over `dangerCheckContent`, which asks a table's screening questions and
  /// then only what can settle the emergency band. Null unless `main.dart`
  /// made one, which it does only with [_tables]. Without both, a reviewed
  /// table runs whole on [_engine], as it always has.
  final DifferentialEngine? _dangerCheck;

  /// Reads the framed part of a report photo (#163). Null unless `main.dart`
  /// made one, which it does only with [_tables]: then the patient is never
  /// asked about a test report, and no request carries a test value. With
  /// one, the report question is asked before any question Gemini writes,
  /// and a patient who types the values needs no call of it at all.
  final ReportReader? _reports;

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

  // The test report (#163).

  /// "No, I do not have one": the check goes on, and no request carries a
  /// test value.
  void _onReportNone(_Report step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    _advance(context, interview, step.state.reported(null));
  }

  /// "Yes, I will type the values": the values screen, empty.
  void _onReportType(_Report step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    _push(context, interview, _Values(step.state));
  }

  /// The patient photographed a report, framed its results, saw what would
  /// be sent and agreed: [crop] is that framed part, as the report photo
  /// screen handed it back. It is read, with a waiting screen up meanwhile,
  /// and then the values screen shows what was read, for the patient to
  /// check against the paper (C7). Nothing read counts before that.
  ///
  /// **The crop** goes to the reader and nowhere else (X1, X3): the reader
  /// builds the request, which holds the crop and nothing about the patient.
  /// It is held here in memory only, for the length of this call, and never
  /// put on the interview, stored or logged.
  ///
  /// **Any failure opens the values screen empty,** with a line that the
  /// photo was not read: offline, Firebase not started, a failed or late
  /// call, a picture Gemini could not read, or nothing usable on it. The
  /// patient types the values there or goes on without them. Nothing is
  /// logged, and no error is shown.
  ///
  /// **Leaving the wait** ([_onStopReading]) opens the same screen at once,
  /// and the reply is dropped when it comes. Neither the 1990 button nor the
  /// way out waits on the call (E1, E3).
  Future<void> _onReportPhoto(
    _Report step,
    BuildContext context,
    ReportCrop crop,
  ) async {
    final interview = _current(step);
    final reader = _reports;
    if (interview == null || reader == null) return;
    // No photo goes to the reader for values no request can carry. The
    // report question is taken off the steps when that becomes so
    // ([_Interview.withoutReport]), so this is a second guard: nothing is
    // read, and the check goes on as after "no".
    if (interview.noTreeToCome(step.state.presentation!)) {
      return _advance(context, interview, step.state.reported(null));
    }
    // As in [_writeTable]: the router's navigator outlives the screen
    // [context] belongs to.
    final navigator = GoRouter.of(context).routerDelegate.navigatorKey;
    final wait = _Reading(step.state);
    _push(context, interview, wait);

    ReportValues? read;
    try {
      read = await reader.read(crop);
    } catch (_) {
      // All alike to the patient.
      read = null;
    }

    // The patient left the wait, or the interview ended: drop the reply.
    if (!identical(_interview, interview) || !identical(interview.top, wait)) {
      return;
    }
    final here = navigator.currentContext;
    if (here == null || !here.mounted) return;
    final nothing = read == null || (read.isEmpty && read.refused.isEmpty);
    _push(
      here,
      interview,
      _Values(step.state, values: nothing ? null : read, notRead: nothing),
    );
  }

  /// The patient left the wait for a reading, by its button, the back link
  /// or the phone's back: the values screen, for typing, with the line that
  /// the photo was not read. The reply is dropped when it comes
  /// ([_onReportPhoto]).
  void _onStopReading(_Reading step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    _push(context, interview, _Values(step.state, notRead: true));
  }

  /// "Use these values": the patient has checked [values] against the paper
  /// (C7). From here they are part of the answers ([_State.report]), and
  /// the request for Gemini's questions carries them. With none left on the
  /// screen it is as if the patient had answered no.
  void _onUseValues(_Values step, BuildContext context, ReportValues values) {
    final interview = _current(step);
    if (interview == null) return;
    // Back returns to this screen as the patient left it: with the tests
    // still named as not read ([ReportValues.refused]), under the title and
    // the lines it had.
    step.values = values;
    // The answers hold what was confirmed and nothing else: no refused test.
    _advance(
      context,
      interview,
      step.state.reported(
        values.isEmpty
            ? null
            : ReportValues(values: values.values, ns1: values.ns1),
      ),
    );
  }

  /// "Go on without a report": as if the patient had answered no.
  void _onSkipValues(_Values step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    _advance(context, interview, step.state.reported(null));
  }

  // Both.

  void _onBack(_Step step, BuildContext context) {
    final interview = _current(step);
    if (interview == null) return;
    interview.steps.removeLast();
    // #176: the patient left the wait for a tree after the danger check.
    // They must not have to sit through a call to carry on (Q3), so this
    // check goes on from the hard-coded table from their next answer and
    // asks for no tree again. Set here, not when the late reply comes: an
    // answer given before it cannot start a second request.
    if (step is _Wait && step.afterDangerCheck) {
      interview.hardCoded = true;
      // #163: with no tree to come there is nothing a report could go into,
      // so the report screens go from the steps, and the patient is back on
      // the last question, as before there was a report question. If they
      // had confirmed values for this tree, that screen says they were not
      // used.
      interview.withoutReport(confirmed: step.withValues);
    }
    // #163, a problem with no table: the patient left the wait for the tree
    // written with their test values. The early tree goes on from their next
    // answer, no tree with values is asked for again, and the report screens
    // go as above: the patient is back on the last screening question, which
    // says the values were not used.
    if (step is _Wait && step.afterReport) {
      interview.earlyTreeOnly = true;
      interview.withoutReport(confirmed: true);
    }
    final previous = interview.top;
    if (previous == null) {
      _finish();
      context.go(Routes.home);
      return;
    }
    // #163: said once, on the first screen after the values were not used.
    // On any other Back there is nothing to say, and a notice the screen had
    // goes, as always.
    final unused = interview.takeValuesNotUsed();
    if (previous is _Ask) {
      previous
        ..busy = false
        ..notice = unused ? AssessmentNotice.reportNotUsed : null;
    } else if (previous is _Check) {
      previous.reportNotUsed = unused;
    }
    _show(context, interview, previous, from: step);
  }

  // The interview.

  /// Red flags on the answer set (after a fix or a new age band or sex, on
  /// what was typed or said first), then the engine: the next question, the
  /// check screen, or with [confirmed] the card. [from] is the question just
  /// answered, so that asking it again is shown as a re-ask (C6).
  ///
  /// Which engine (#161, #176), for the presentation of [state]:
  ///
  /// - a reviewed table, with no table generator or no danger check, or once
  ///   this interview goes on from the hard-coded table: the reviewed engine,
  ///   as always;
  /// - a reviewed table otherwise, and the questions Gemini wrote after one:
  ///   that table's danger check first. A question it asks is asked. An
  ///   outcome in the emergency band hands the answers to the reviewed
  ///   engine on the reviewed table, which gives today's questions, check
  ///   screen and card. Otherwise Gemini's questions follow. The tree in use
  ///   picks the next one with its evaluator if it was written for the
  ///   request these answers make ([_treeRequest]); if there is none yet, or
  ///   the request is now another, one is asked for or found again
  ///   ([_afterDangerCheck]);
  /// - a table Gemini wrote for a problem with no reviewed table: its
  ///   evaluator.
  ///
  /// The report question (#163) is asked from here, once in a check and
  /// only with a report reader: when the danger check has found no emergency
  /// and before the tree request, or, for a problem with no reviewed table,
  /// before the first question Gemini wrote. With values confirmed, such a
  /// problem runs on the tree written with them ([_withValues]) in place of
  /// the early one.
  ///
  /// Nothing is kept between calls but the trees themselves, so a fix, Back
  /// or a new age band runs the danger check and the comparison again on the
  /// answers as they now are.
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

    // #176: the danger check of the reviewed table, before any question
    // Gemini wrote for it and again after each of them.
    final written = interview.writtenAs(presentation);
    final reviewed = written != null
        ? written.reviewed
        : _dangerCheckedFirst(interview, presentation);
    final dangerCheck = _dangerCheck;
    List<LocalizedText>? reviewedSigns;
    if (reviewed != null && dangerCheck != null) {
      final danger = dangerCheck.next(_input(interview, state, reviewed));
      switch (danger) {
        case AskQuestion():
          return _take(context, interview, state, danger, from: from);
        case EngineOutcome(band: UrgencyBand.emergency):
          // Today's emergency card: the reviewed engine on the reviewed
          // table, with every answer to it kept. It may ask on where the
          // card is not settled yet, plays the answers back, and builds the
          // card, all as with no generator. Answers to questions Gemini
          // wrote are not that table's: they are set aside ([_State.left]),
          // and come back if a fix leads to the same tree again.
          final kept = state.onto(reviewed);
          return _take(
            context,
            interview,
            kept,
            _engine.next(_input(interview, kept, reviewed)),
            from: from,
            confirmed: confirmed,
          );
        case EngineOutcome(:final warningSigns):
          reviewedSigns = warningSigns;
        case NotCovered():
          // No cause of the table applies to this patient: not an
          // emergency, and the table has no warning signs to give.
          reviewedSigns = const [];
      }
      // #163: the report question, once, now that the danger check has
      // found no emergency and before any tree is asked for. Its answer is
      // part of the state, so a fix keeps it and Back undoes it.
      if (_reports != null && state.report == null) {
        return _push(context, interview, _Report(state));
      }
      // A tree is used only for the request it was written for. With no
      // tree yet, or after a fix, a new age band or sex, a new language or
      // other test values that make the request another one, Gemini's
      // questions for these answers are asked for, or found again
      // ([_afterDangerCheck]).
      final request = _treeRequest(
        languageOf(context),
        interview,
        state,
        reviewed,
      );
      if (written == null || !_sameRequest(written.request, request)) {
        unawaited(
          _afterDangerCheck(
            context,
            interview,
            state.onto(reviewed),
            request,
            from: from,
          ),
        );
        return;
      }
    }

    // #161, #176: a Gemini-written table has an evaluator of its own. Every
    // other presentation runs on the reviewed engine.
    final tree = written != null
        ? written.tree
        : interview.treeOf(presentation);
    final next = (tree?.engine ?? _engine).next(
      _input(interview, state, presentation),
    );

    // #163, a problem with no reviewed table. Its tree was asked for before
    // the screening questions, so it was written without any test value.
    if (written == null && tree != null && _reports != null) {
      final report = state.report;
      if (report == null) {
        // The report question, once: after the reviewed screening questions
        // and before the first question Gemini wrote. Not once the early
        // tree goes on alone: no request could carry the values.
        if (next case AskQuestion(:final questionId)
            when !interview.earlyTreeOnly &&
                questionId.startsWith(generatedIdPrefix)) {
          return _push(context, interview, _Report(state));
        }
      } else {
        // With values, the tree written for those values; with none, the
        // early one. A tree for these values is asked for once: when that
        // fails, or the patient leaves its wait, the early tree goes on.
        final values = report.values;
        var wanted = values == null
            ? interview.tree
            : interview.treeWith(values);
        if (wanted == null && values != null && !interview.earlyTreeOnly) {
          unawaited(_withValues(context, interview, state, values, from: from));
          return;
        }
        wanted ??= interview.tree;
        if (wanted != null && !identical(wanted, tree)) {
          return _advance(
            context,
            interview,
            state.onto(wanted.presentation),
            from: from,
            confirmed: confirmed,
          );
        }
      }
    }
    _take(
      context,
      interview,
      state,
      next,
      from: from,
      confirmed: confirmed,
      reviewedSigns: reviewedSigns,
    );
  }

  /// What an engine reads for [state], as the table [presentation].
  ///
  /// The screens counted are those of reviewed questions: the question cap
  /// is a reviewed table's, set for its own questions, and a question Gemini
  /// wrote must not use it up. The evaluator of a Gemini-written table has
  /// no cap and does not read the count.
  EngineInput _input(
    _Interview interview,
    _State state,
    Presentation presentation,
  ) => EngineInput(
    presentationId: presentation.id,
    answers: state.answers,
    ageBand: interview.patient.ageBand,
    sex: interview.patient.sex,
    questionsShown: state.shown - state.generatedShown,
    unsure: state.unsure,
  );

  /// Acts on [next], an engine's step for [state]: the question's screen,
  /// the check screen, or with [confirmed] the card.
  ///
  /// [reviewedSigns] are the warning signs of the reviewed table whose
  /// danger check ran before the questions Gemini wrote (#176), as that
  /// check's outcome gives them; null on every other path.
  void _take(
    BuildContext context,
    _Interview interview,
    _State state,
    EngineStep next, {
    String? from,
    bool confirmed = false,
    List<LocalizedText>? reviewedSigns,
  }) {
    final presentation = state.presentation!;
    switch (next) {
      case AskQuestion(:final questionId):
        final question =
            presentation.question(questionId) ??
            (throw StateError('The engine asked $questionId, not in the bank'));
        final shown = state.shown + 1;
        // C6 first: a question asked again says so. Otherwise, once, that
        // the confirmed test values were not used (#163), on the first
        // question after the tree that would have carried them did not come.
        final notice = questionId == from
            ? AssessmentNotice.askAgain
            : interview.takeValuesNotUsed()
            ? AssessmentNotice.reportNotUsed
            : null;
        _push(
          context,
          interview,
          _Ask(
            state.showing(questionId),
            question: question,
            number: shown,
            notice: notice,
          ),
        );
      case EngineOutcome(band: UrgencyBand.emergency)
          when confirmed && presentation.aiWritten:
        // #161: the emergency card, which holds reviewed words only. The
        // table gave no reviewed reason to show, so the card has none.
        _emergency(context, _cards.emergency(null));
      case EngineOutcome() when confirmed:
        _finish();
        final card = _cards.outcome(
          presentation: presentation,
          result: next,
          answers: state.answers,
        );
        OutcomeScreen.open(
          context,
          // #176: the reviewed table's warning signs, whole and first, in
          // front of the not-covered card's, which are all a problem with no
          // table has.
          reviewedSigns == null
              ? card
              : withReviewedTableSigns(
                  card,
                  reviewed: reviewedSigns,
                  written: next.warningSigns,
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
        //
        // #163: when no question was left to ask after the confirmed test
        // values were not used, this screen is the one that says so.
        _push(
          context,
          interview,
          _Check(state, reportNotUsed: interview.takeValuesNotUsed()),
          replace: interview.top is _Check,
        );
    }
  }

  /// [presentation] when it is a reviewed table whose danger check runs
  /// before questions Gemini writes for it (#176); null when it runs whole
  /// on the reviewed engine instead. That is: with no table generator or no
  /// danger check (the switch is off); once this interview goes on from the
  /// hard-coded table, after a tree that failed or a wait the patient left;
  /// and for a presentation that is not one of the bundle's.
  Presentation? _dangerCheckedFirst(
    _Interview interview,
    Presentation presentation,
  ) {
    if (_tables == null || _dangerCheck == null || interview.hardCoded) {
      return null;
    }
    return identical(_content.presentation(presentation.id), presentation)
        ? presentation
        : null;
  }

  /// The tree request for [state], which holds the answers to the reviewed
  /// table [reviewed] (#176), in [language].
  ///
  /// **What it holds** (X1, X2), and nothing else:
  ///
  /// - the problem: the words the patient typed or said on the open prompt
  ///   in this interview, if any ([_Interview.opening]); otherwise the
  ///   reviewed label of the problem they tapped, in [language];
  /// - the language, the age band and the sex;
  /// - what is already known: every question of the reviewed table that has
  ///   an answer, with that answer, each as the reviewed text the patient
  ///   read ([KnownAnswer.of]). So also an answer a reading filled from
  ///   their words, which went there as one of the question's own choices.
  ///   A question answered "I am not sure" is left out. Nothing typed or
  ///   said as an answer is in it ([_Interview.said]), and no question
  ///   Gemini wrote: only [reviewed]'s questions are read.
  TableRequest _treeRequest(
    AppLanguage language,
    _Interview interview,
    _State state,
    Presentation reviewed,
  ) => TableRequest(
    problem: interview.opening.isEmpty
        ? reviewed.label.of(language)
        : interview.opening.join('\n'),
    language: language,
    ageBand: interview.patient.ageBand,
    sex: interview.patient.sex,
    known: [
      for (final question in reviewed.questions)
        if (state.answers[question.id] case final id?)
          if (question.answer(id) case final answer?)
            KnownAnswer.of(question, answer, language),
    ],
    // #163: the test values the patient confirmed on the values screen, and
    // none they did not. Each is a test, a number and a unit, with no text.
    testValues: state.report?.values,
  );

  /// The danger check of the reviewed table of [state] found no emergency
  /// (#176), and no tree in use was written for [request], the tree request
  /// for [state] ([_treeRequest]): Gemini's questions for these answers come
  /// next.
  ///
  /// - **A tree this interview already has for the same request is used
  ///   again,** with no wait and no call: after Back to a reviewed question
  ///   and the same answer, or after fixes that lead back to the answers it
  ///   was written for. The answers the patient gave to its questions before
  ///   an answer took the check off that tree come back with it
  ///   ([_State.onto]), so none of them is asked twice.
  /// - **Otherwise a tree is asked for,** with the waiting screen up
  ///   meanwhile. Not once this interview goes on from the hard-coded table
  ///   ([_Interview.hardCoded]): then it goes on from there.
  ///
  /// E3 holds as in [_writeTable]: the words went through the matcher when
  /// they were typed or their transcript came back, and the answers in
  /// [_advance], just before this.
  ///
  /// **Any failure goes on from the hard-coded table**, as today, with every
  /// answer to it kept and none asked again: offline, Firebase not started,
  /// a failed or late call, `covered: false`, a table the safety check
  /// rejects, one that cannot be converted or that the evaluator refuses, or
  /// a reply that comes after the patient changed the app's language. Never
  /// the not-covered card, and no error is shown. The interview then stays
  /// on the hard-coded table: no second wait.
  ///
  /// **Leaving the waiting screen does the same** ([_onBack]): the reply is
  /// dropped when it comes, and the patient's next answer goes on from the
  /// hard-coded table. A patient with no signal does not have to sit through
  /// a failed call to carry on (Q3).
  Future<void> _afterDangerCheck(
    BuildContext context,
    _Interview interview,
    _State state,
    TableRequest request, {
    String? from,
  }) async {
    final tables = _tables;
    final reviewed = state.presentation!;

    for (final had in interview.written) {
      if (identical(had.reviewed, reviewed) &&
          _sameRequest(had.request, request)) {
        return _advance(
          context,
          interview,
          state.onto(had.tree.presentation),
          from: from,
        );
      }
    }
    // No tree is asked for again: the reviewed engine takes [state], whose
    // table then runs whole ([_dangerCheckedFirst]).
    if (tables == null || interview.hardCoded) {
      return _advance(context, interview, state, from: from);
    }

    // As in [_writeTable]: the router's navigator outlives the screen
    // [context] belongs to.
    final navigator = GoRouter.of(context).routerDelegate.navigatorKey;
    final wait = _Wait(
      afterDangerCheck: true,
      withValues: request.testValues != null,
    );
    _push(context, interview, wait);

    GeneratedTree? tree;
    try {
      final table = await tables.generate(request);
      tree = GeneratedTree.afterDangerCheck(
        table,
        content: _content,
        reviewed: reviewed,
      );
    } catch (_) {
      // All alike to the patient, and nothing is logged: an error may hold
      // their words.
      tree = null;
    }

    // The patient left the waiting screen, or the interview ended: drop the
    // reply. [_onBack] has already put the interview on the hard-coded
    // table.
    if (!identical(_interview, interview) || !identical(interview.top, wait)) {
      return;
    }
    final here = navigator.currentContext;
    if (here == null || !here.mounted) return;
    // The waiting screen stays on top until the next screen takes its place
    // ([_push]), so that screen is shown from the one that is up.
    //
    // A table in a language the app is no longer in is a failure like the
    // rest.
    if (tree == null || languageOf(here) != request.language) {
      interview.hardCoded = true;
      // #163: the hard-coded table has no place for test values. The report
      // screens go from the steps, and the next screen says, once, that the
      // values the patient confirmed were not used.
      interview.withoutReport(confirmed: wait.withValues);
      return _advance(here, interview, state, from: from);
    }
    interview.written.add(_Written(reviewed, request, tree));
    _advance(here, interview, state.onto(tree.presentation), from: from);
  }

  /// A problem with no reviewed table, and the patient has confirmed the
  /// test values [values] (#163). The tree in use was asked for before the
  /// screening questions, without them, so a new one is asked for, with the
  /// waiting screen up meanwhile, and used in its place.
  ///
  /// **The request** (X1, X2) holds what the first one did, the words typed
  /// or said on the open prompt, the language, the age band and the sex;
  /// and two things more: every reviewed screening question that has an
  /// answer, with that answer, as the reviewed text the patient read
  /// ([KnownAnswer.of]); and the confirmed values, each a test, a number and
  /// a unit. No question Gemini wrote is in it: none has been asked yet, and
  /// only the reviewed questions of the table are read.
  ///
  /// **Any failure goes on with the early tree,** without the values:
  /// offline, a failed or late call, `covered: false`, a table the safety
  /// check rejects or that cannot be converted, or a reply that comes after
  /// the patient changed the app's language. So does leaving the wait
  /// ([_onBack]). No tree with values is asked for again in this interview
  /// and no report is asked for: the report question and the values screen
  /// go from the steps ([_Interview.withoutReport]), and the next screen
  /// says, once, that the values were not used. No error is shown, and
  /// nothing is logged.
  Future<void> _withValues(
    BuildContext context,
    _Interview interview,
    _State state,
    ReportValues values, {
    String? from,
  }) async {
    final tables = _tables;
    if (tables == null) {
      interview
        ..earlyTreeOnly = true
        ..withoutReport(confirmed: true);
      return _advance(context, interview, state, from: from);
    }
    final language = languageOf(context);
    final request = TableRequest(
      problem: interview.opening.join('\n'),
      language: language,
      ageBand: interview.patient.ageBand,
      sex: interview.patient.sex,
      known: [
        for (final question in state.presentation!.questions)
          if (!question.id.startsWith(generatedIdPrefix))
            if (state.answers[question.id] case final id?)
              if (question.answer(id) case final answer?)
                KnownAnswer.of(question, answer, language),
      ],
      testValues: values,
    );
    // As in [_writeTable]: the router's navigator outlives the screen
    // [context] belongs to.
    final navigator = GoRouter.of(context).routerDelegate.navigatorKey;
    final wait = _Wait(afterReport: true);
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
      // All alike to the patient, and nothing is logged.
      tree = null;
    }

    // The patient left the waiting screen, or the interview ended: drop the
    // reply. [_onBack] has already put the interview on the early tree.
    if (!identical(_interview, interview) || !identical(interview.top, wait)) {
      return;
    }
    final here = navigator.currentContext;
    if (here == null || !here.mounted) return;
    if (tree == null || languageOf(here) != request.language) {
      interview
        ..earlyTreeOnly = true
        ..withoutReport(confirmed: true);
      return _advance(here, interview, state, from: from);
    }
    interview.withValues.add(_WithValues(values, tree));
    _advance(here, interview, state.onto(tree.presentation), from: from);
  }

  /// Whether [a] and [b] ask for the same table: every field a request of
  /// [_treeRequest] carries, which are the problem, the language, the age
  /// band, the sex, what is known and the test values. Compared here, in the
  /// flow: the request's own class is in `gemini/` and has no equality.
  static bool _sameRequest(TableRequest a, TableRequest b) {
    if (a.problem != b.problem ||
        a.language != b.language ||
        a.ageBand != b.ageBand ||
        a.sex != b.sex ||
        a.known.length != b.known.length ||
        !_sameValues(a.testValues, b.testValues)) {
      return false;
    }
    for (final (i, known) in a.known.indexed) {
      final other = b.known[i];
      if (known.question != other.question || known.answer != other.answer) {
        return false;
      }
    }
    return true;
  }

  /// Whether [a] and [b] put the same test values into a request (#163):
  /// the same tests with the same standard numbers, and the same dengue NS1
  /// result. None at all is the same as an empty set. What is not sent is
  /// not compared: the number and unit a value was read as, and the tests
  /// that were refused.
  static bool _sameValues(ReportValues? a, ReportValues? b) {
    final aValues = a?.values ?? const [];
    final bValues = b?.values ?? const [];
    if (a?.ns1 != b?.ns1 || aValues.length != bValues.length) return false;
    // Both are in the order of the tests, one value for a test at most.
    for (final (i, value) in aValues.indexed) {
      final other = bValues[i];
      if (value.test != other.test || value.number != other.number) {
        return false;
      }
    }
    return true;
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
    if (from is _Wait || from is _Reading) {
      // #176, #163: a waiting screen is not a step to come back to.
      // Whatever follows takes its place and is shown from it, the screen
      // that is up. A check screen that follows one replaces it, as after a
      // fix.
      interview.steps.removeLast();
      if (step is _Check && interview.top is _Check) {
        interview.steps.removeLast();
      }
    } else if (replace) {
      interview.steps.removeLast();
    }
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
        _question = _questionModel(interview, step);
      case _Wait():
        _question = QuestionModel.preparing(
          onBack: (context) => _onBack(step, context),
        );
      case _Report():
        _question = QuestionModel.report(
          ReportAsk(
            onPhoto: (context, crop) =>
                unawaited(_onReportPhoto(step, context, crop)),
            onType: (context) => _onReportType(step, context),
            onNone: (context) => _onReportNone(step, context),
            onBack: (context) => _onBack(step, context),
          ),
        );
      case _Reading():
        _question = QuestionModel.report(
          ReportReadWait(onStop: (context) => _onStopReading(step, context)),
        );
      case _Values():
        _question = QuestionModel.report(
          ReportCheck(
            values: step.values,
            fromPhoto: step.fromPhoto,
            notRead: step.notRead,
            onUse: (context, values) => _onUseValues(step, context, values),
            onSkip: (context) => _onSkipValues(step, context),
            onBack: (context) => _onBack(step, context),
          ),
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
      _question = _questionModel(interview, step);
    }
    notifyListeners();
  }

  QuestionModel _questionModel(_Interview interview, _Ask step) =>
      QuestionModel(
        question: step.question,
        number: step.number,
        busy: step.busy,
        notice: step.notice,
        // #161: the screen says who wrote the question, and takes taps only.
        aiWritten: step.generated,
        // #200: the screen says why these questions are the same whatever the
        // problem is.
        safetyQuestion: _safetyQuestion(interview, step),
        onAnswer: (context, id, answer) => _onAnswer(step, context, id, answer),
        onNotSure: (context, id) => _onNotSure(step, context, id),
        onTyped: (context, text) => unawaited(_onTyped(step, context, text)),
        onSpoken: voice && !step.generated
            ? (context, clip) => unawaited(_onSpoken(step, context, clip))
            : null,
        onWarningSign: _onWarningSign,
        onBack: (context) => _onBack(step, context),
      );

  /// Whether [step] asks one of the reviewed screening questions that come
  /// before the questions Gemini wrote for a problem with no reviewed table
  /// (#161). Such a tree's presentation holds those questions and Gemini's
  /// and no other ([GeneratedTree.from]), so it is every question of it that
  /// Gemini did not write. Never the open prompt, and never a question of a
  /// reviewed table, on its danger check or after it (#176):
  /// [_Interview.treeOf] knows no tree written after a danger check.
  static bool _safetyQuestion(_Interview interview, _Ask step) {
    final presentation = step.state.presentation;
    return step.question != null &&
        !step.generated &&
        presentation != null &&
        interview.treeOf(presentation) != null;
  }

  CheckModel _checkModel(_Interview interview, _Check step) {
    final patient = interview.patient;
    return CheckModel(
      presentation: step.state.presentation!,
      answers: step.state.answers,
      asked: step.state.asked,
      unsure: step.state.unsure,
      age: patient.age,
      sex: patient.age == null ? null : patient.sex,
      reportNotUsed: step.reportNotUsed,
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
  /// from a table is never here. With a table generator (#161, #176) these
  /// words, and no others of the patient's, are the problem a Gemini-written
  /// table is asked for; when there are none, because they tapped a choice
  /// on home, the problem is that choice's reviewed label. Kept and cleared
  /// as [said] is; Back does not drop them.
  final List<String> opening = [];

  /// Whether [said] is matched again, with the current patient, before the
  /// next answers are used: set by a fix and by a new age band or sex.
  bool recheck = false;

  /// The table Gemini wrote for this interview's problem, once it has
  /// (#161). Its evaluator runs its presentation and no other. It was asked
  /// for before the screening questions, so with no test value: the early
  /// tree.
  GeneratedTree? tree;

  /// The trees Gemini wrote for this interview's problem with the patient's
  /// test values (#163), each with the values it was written for. One is
  /// used in place of [tree] while the answers hold those values. Kept so
  /// that the same values give the same questions again with no second
  /// call, after Back.
  final List<_WithValues> withValues = [];

  /// Whether no tree with test values is asked for again (#163): set when
  /// one failed, and when the patient left the wait for one, and never
  /// unset. [tree] then goes on, as if the patient had no report.
  bool earlyTreeOnly = false;

  /// The tree of a problem with no reviewed table whose presentation is
  /// [presentation]: [tree], or one of [withValues]. Null for any other.
  GeneratedTree? treeOf(Presentation presentation) {
    if (identical(tree?.presentation, presentation)) return tree;
    for (final other in withValues) {
      if (identical(other.tree.presentation, presentation)) return other.tree;
    }
    return null;
  }

  /// The tree written for the test values [values], or null.
  GeneratedTree? treeWith(ReportValues values) {
    for (final other in withValues) {
      if (AssessmentFlow._sameValues(other.values, values)) return other.tree;
    }
    return null;
  }

  /// The trees Gemini wrote in this interview after a reviewed table's
  /// danger check (#176), each with the request it was written for. A tree
  /// is used for that request and no other. Kept so that the same answers
  /// give the same questions again with no second call, after Back or after
  /// fixes that lead back to them, and so that a screen still on the way
  /// back finds the tree its question came from. A different request asks
  /// for a new tree, which is added.
  final List<_Written> written = [];

  /// The tree whose presentation is [presentation], or null.
  _Written? writtenAs(Presentation presentation) {
    for (final tree in written) {
      if (identical(tree.tree.presentation, presentation)) return tree;
    }
    return null;
  }

  /// Whether this interview goes on from the hard-coded table (#176): set
  /// when a tree asked for after the danger check failed, and when the
  /// patient left the wait for one, and never unset. From then on a reviewed
  /// table runs whole on the reviewed engine, as with no generator, and no
  /// tree is asked for again. A screen that is still on a tree this
  /// interview already has goes on with it while the request is the one it
  /// was written for: that needs no call.
  bool hardCoded = false;

  /// Whether no tree request is still to come that could carry test values
  /// for a check on [presentation] (#163): a problem with no reviewed table
  /// that goes on with its early tree only ([earlyTreeOnly]), or any other
  /// once the interview goes on from the hard-coded table ([hardCoded]).
  /// Then no report is asked for and no photo is read.
  bool noTreeToCome(Presentation presentation) =>
      treeOf(presentation) != null ? earlyTreeOnly : hardCoded;

  /// Whether the patient is still to be told that the test values they
  /// confirmed were not used (#163): set by [withoutReport], and unset when
  /// the next screen says so ([takeValuesNotUsed]).
  bool valuesNotUsed = false;

  /// [hardCoded] or [earlyTreeOnly] has just been set: no tree request is to
  /// come that could carry test values (#163). The report question and the
  /// values screen go from the steps, wherever they are, so Back cannot
  /// return to a screen that says the values are used, or to one that can
  /// start a read. With [confirmed], the patient had confirmed values for
  /// the tree that did not come, and is told so on the next screen.
  void withoutReport({required bool confirmed}) {
    steps.removeWhere((step) => step is _Report || step is _Values);
    if (confirmed) valuesNotUsed = true;
  }

  /// Whether the screen about to be shown says that the confirmed test
  /// values were not used. True once for each time they were not.
  bool takeValuesNotUsed() {
    final tell = valuesNotUsed;
    valuesNotUsed = false;
    return tell;
  }

  final List<_Step> steps = [];

  _Step? get top => steps.lastOrNull;
}

/// The tree Gemini wrote after the danger check of [reviewed] (#176), and
/// the [request] it was written for.
class _Written {
  const _Written(this.reviewed, this.request, this.tree);

  final Presentation reviewed;
  final TableRequest request;

  /// Its presentation holds [reviewed]'s questions, then Gemini's.
  final GeneratedTree tree;
}

/// A tree Gemini wrote for a problem with no reviewed table, with the test
/// [values] the patient confirmed (#163).
class _WithValues {
  const _WithValues(this.values, this.tree);

  final ReportValues values;
  final GeneratedTree tree;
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
    this.generatedShown = 0,
    this.left,
    this.report,
  });

  /// Null on the open prompt, before the problem is known.
  final Presentation? presentation;

  /// The state this one came from when an answer took the check off a tree
  /// Gemini wrote (#176): a fix, or a new age band or sex, that made a
  /// danger-check emergency or a different tree request. It still holds the
  /// answers to that tree's questions, which no other table has. They come
  /// back when the same tree is used again ([onto]), so no question of it is
  /// asked twice. Null when no tree was left that way. It may have a [left]
  /// of its own, from a tree left before it.
  ///
  /// It belongs to this state and those that follow from it. Back returns to
  /// an earlier state, which never had it: Back forgets what came after, for
  /// these answers as for any other.
  final _State? left;

  /// The patient's answer to the report question (#163): null until it has
  /// been answered. It is part of the answers, kept like them: a fix, a new
  /// age band or a change of table carries it on, so the question is asked
  /// once in a check, and Back to before it undoes it.
  final _Reported? report;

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

  /// Of [shown], the screens of questions Gemini wrote (#161, #176). They
  /// number the screens like any other, and are not counted against a
  /// reviewed table's question cap.
  final int generatedShown;

  _State _copy({
    Map<String, String>? answers,
    Set<String>? unsure,
    Set<String>? unclear,
    Set<String>? asked,
    int? shown,
    int? generatedShown,
    _Reported? report,
  }) => _State(
    presentation: presentation,
    answers: Map.unmodifiable(answers ?? this.answers),
    unsure: Set.unmodifiable(unsure ?? this.unsure),
    unclear: Set.unmodifiable(unclear ?? this.unclear),
    asked: Set.unmodifiable(asked ?? this.asked),
    shown: shown ?? this.shown,
    generatedShown: generatedShown ?? this.generatedShown,
    left: left,
    report: report ?? this.report,
  );

  /// The report question answered (#163): with [values], the test values
  /// the patient confirmed on the values screen, or with none.
  _State reported(ReportValues? values) => _copy(report: _Reported(values));

  /// This state as one of the table [table] (#176): what was answered,
  /// unsure, unclear and asked among [table]'s questions, and the screens
  /// counted as they are.
  ///
  /// - **From a reviewed table to the questions Gemini wrote after it,**
  ///   whose presentation holds every reviewed question: nothing is left
  ///   behind. If an answer took the check off this same tree earlier
  ///   ([left]), what the patient had answered to the questions Gemini wrote
  ///   comes back: the answers, the "not sure"s, and which had a screen.
  /// - **The other way,** the answers to Gemini's questions are not the
  ///   reviewed table's. They stay in [left] of the new state.
  _State onto(Presentation table) {
    if (identical(table, presentation)) return this;
    bool has(String id) => table.question(id) != null;
    bool written(String id) => id.startsWith(generatedIdPrefix);
    final leaving = presentation?.aiWritten ?? false;
    // The latest state of [table] that an answer left, if any.
    _State? before;
    for (var s = left; s != null && before == null; s = s.left) {
      if (identical(s.presentation, table)) before = s;
    }
    return _State(
      presentation: table,
      answers: Map.unmodifiable({
        for (final MapEntry(key: id, value: answer) in answers.entries)
          if (table.question(id)?.answer(answer) != null) id: answer,
        if (before != null)
          for (final MapEntry(key: id, value: answer) in before.answers.entries)
            if (written(id)) id: answer,
      }),
      unsure: Set.unmodifiable({
        ...unsure.where(has),
        ...?before?.unsure.where(written),
      }),
      unclear: Set.unmodifiable(unclear.where(has)),
      asked: Set.unmodifiable({
        ...asked.where(has),
        ...?before?.asked.where(written),
      }),
      shown: shown,
      generatedShown: generatedShown,
      left: leaving ? this : left,
      report: report,
    );
  }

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
  _State showing(String id) => _copy(
    asked: {...asked, id},
    shown: shown + 1,
    generatedShown: id.startsWith(generatedIdPrefix)
        ? generatedShown + 1
        : generatedShown,
  );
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

/// The waiting screen, while Gemini writes a table (#161, #176, #163). On the
/// question route, and never left in the steps once the reply has come.
final class _Wait extends _Step {
  _Wait({
    this.afterDangerCheck = false,
    this.afterReport = false,
    this.withValues = false,
  }) : super(const _State());

  /// Whether the table is one asked for after a reviewed table's danger
  /// check (#176). A patient who leaves such a wait goes on from the
  /// hard-coded table ([_Interview.hardCoded]). A problem with no table
  /// (#161) has none to go on from, and leaving its wait changes nothing.
  final bool afterDangerCheck;

  /// Whether the table is the one asked for with the patient's test values,
  /// for a problem with no reviewed table (#163). A patient who leaves such
  /// a wait goes on with the tree written before it
  /// ([_Interview.earlyTreeOnly]).
  final bool afterReport;

  /// With [afterDangerCheck]: whether the request carries test values the
  /// patient confirmed (#163). When this tree does not come, the patient is
  /// told that the values were not used.
  final bool withValues;

  @override
  String get route => Routes.question;
}

final class _Check extends _Step {
  _Check(super.state, {this.reportNotUsed = false});

  /// Whether the screen says that the confirmed test values were not used
  /// (#163): only when it is the first screen after the tree that would
  /// have carried them did not come, with no question left to say it on.
  bool reportNotUsed;

  @override
  String get route => Routes.check;
}

/// The report question (#163): does the patient have a recent test report?
/// On the question route. [state] holds the answers so far, with the report
/// question not yet answered.
final class _Report extends _Step {
  _Report(super.state);

  @override
  String get route => Routes.question;
}

/// The wait while the framed part of a report photo is read (#163). On the
/// question route, and never left in the steps: the values screen takes its
/// place, when the reply comes or when the patient leaves.
final class _Reading extends _Step {
  _Reading(super.state);

  @override
  String get route => Routes.question;
}

/// The values screen (#163): the test values for the patient to confirm,
/// change, remove or add to. On the question route.
final class _Values extends _Step {
  _Values(super.state, {this.values, this.notRead = false})
    : fromPhoto = values != null;

  /// What the screen opens with: what was read from the photo, and once the
  /// patient has confirmed, what is on the screen then, so that Back returns
  /// to the screen as they left it: the values they confirmed, and the tests
  /// still named as not read. Null for typing, and after a photo that was
  /// not read, until the patient confirms. In memory only, and gone with
  /// the interview (X3).
  ReportValues? values;

  /// Whether the screen opened with what was read from a photo. Its title
  /// then says to check the values, and otherwise to type them, also when
  /// Back returns to it.
  final bool fromPhoto;

  /// Whether the screen says that the photo was not read.
  final bool notRead;

  @override
  String get route => Routes.question;
}

/// The patient's answer to the report question (#163).
@immutable
class _Reported {
  const _Reported(this.values);

  /// The test values the patient confirmed, each in its standard unit and
  /// inside its bounds, and the dengue NS1 result. Null when they have no
  /// report, went on without one, or confirmed nothing.
  final ReportValues? values;
}
