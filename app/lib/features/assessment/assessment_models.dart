/// What each assessment screen shows and where its taps go. The flow (T17)
/// builds these; the screens only render them and report back. Every word on
/// screen comes from the content bundle or the ARB files, never from the model.
///
/// Every callback gets the screen's [BuildContext] first, so the flow can
/// navigate from it: `context.go(Routes.check)`,
/// `OutcomeScreen.open(context, card)`, `EmergencyScreen.open(context, card)`.
/// After an `await`, check `context.mounted` before using it: the patient may
/// have left the screen, or the flow may have replaced it with a new question.
library;

import 'package:flutter/widgets.dart';

import '../../core/contracts/contracts.dart';

/// A reviewed message the flow can show above a screen's inputs. An enum, so
/// no model text can reach the screen this way.
enum AssessmentNotice {
  /// The answer to the question on screen was unclear (uncertain, or nothing
  /// matched), so it is asked again (C6).
  askAgain,

  /// The model call failed or timed out: tap or type instead, and no answer
  /// from that call is used (E3).
  tapOrType,
}

/// The home screen: how do you feel (C1).
class HomeModel {
  const HomeModel({
    required this.presentations,
    required this.onChoose,
    required this.onSomethingElse,
    this.onSpoken,
    this.busy = false,
    this.notice,
  });

  /// One choice each, in bundle order, with its reviewed label and hint.
  final List<Presentation> presentations;

  /// The patient tapped a presentation.
  final void Function(BuildContext context, String presentationId) onChoose;

  /// "Something else": the patient will say it in their own words, so the
  /// flow opens the question screen with no question (the open prompt).
  final void Function(BuildContext context) onSomethingElse;

  /// A spoken answer. Its recording file is already deleted when this is
  /// called; the clip exists only as bytes. Null hides the speak button, for
  /// example if Sinhala ships as text only (L8), or until the microphone
  /// permission is declared (T03).
  final void Function(BuildContext context, SpokenAnswer answer)? onSpoken;

  /// True while the flow waits on the model. Inputs are disabled; the 1990
  /// button is not (E1, E3).
  final bool busy;
  final AssessmentNotice? notice;
}

/// The question screen: one question per screen (C8), its declared answers as
/// buttons (C2), typing and voice underneath (C3).
class QuestionModel {
  const QuestionModel({
    required this.question,
    required this.number,
    required this.onAnswer,
    required this.onNotSure,
    required this.onTyped,
    required this.onWarningSign,
    this.onSpoken,
    this.onBack,
    this.busy = false,
    this.notice,
  });

  /// The question from the presentation's table. Its buttons are its declared
  /// answers and nothing else. Null for the open prompt after "Something else",
  /// which has no buttons, only typing and voice.
  final Question? question;

  /// This screen's place in the interview, re-asks included (C11): the
  /// "Question 2" line. A new number gives a fresh screen: the typed text is
  /// cleared.
  final int number;

  /// A tapped button: the question's id and one of its declared answer ids.
  final void Function(BuildContext context, String questionId, String answerId)
  onAnswer;

  /// "I am not sure" (C6).
  final void Function(BuildContext context, String questionId) onNotSure;

  /// Typed text, trimmed and never empty. The flow checks it for red flags
  /// before any model call (E3).
  final void Function(BuildContext context, String text) onTyped;

  /// The patient tapped one of the question's `watch_for` signs ("tell us
  /// straight away if any of these started"). Stays enabled while [busy]:
  /// the emergency path never waits on the model (E3).
  final void Function(BuildContext context, LocalizedText sign) onWarningSign;

  /// As [HomeModel.onSpoken].
  final void Function(BuildContext context, SpokenAnswer answer)? onSpoken;

  /// Back: the Back button on the screen, the app bar's back arrow, or the
  /// phone's back gesture. The flow decides where it goes (the previous
  /// question, or home). Null leaves back to the router.
  final void Function(BuildContext context)? onBack;

  /// As [HomeModel.busy]. Choices, typing and voice are disabled; the 1990
  /// button and the warning signs are not.
  final bool busy;
  final AssessmentNotice? notice;
}

/// The check screen: every answer played back before any outcome (C7).
class CheckModel {
  const CheckModel({
    required this.presentation,
    required this.answers,
    required this.onConfirm,
    required this.onFix,
    required this.onFixNotSure,
    this.asked = const {},
    this.unsure = const {},
    this.age,
    this.sex,
    this.onChangeProblem,
    this.onProfileClosed,
    this.onBack,
  });

  final Presentation presentation;

  /// Every answer held, tapped or extracted: question id to answer id. Shown
  /// in the table's question order with the question's short label and the
  /// answer's label. A pair the table doesn't have is not shown; the flow
  /// drops those before they get here (C5).
  final Map<String, String> answers;

  /// Questions that had their own screen. Answers to any other question were
  /// filled from what the patient typed or said, and are listed under "Also
  /// told us" so the patient checks them too.
  final Set<String> asked;

  /// Questions answered "I am not sure", shown as that.
  final Set<String> unsure;

  /// From the profile, for the profile line. The line shows only when both
  /// are known.
  final int? age;
  final Sex? sex;

  /// "Yes, that is right".
  final void Function(BuildContext context) onConfirm;

  /// A fixed answer: a new answer to one question, from its declared answers.
  /// The flow treats it as a new answer: red flags first, then the engine.
  final void Function(BuildContext context, String questionId, String answerId)
  onFix;

  /// A fixed answer changed to "I am not sure".
  final void Function(BuildContext context, String questionId) onFixNotSure;

  /// The "Main problem" line was tapped. Null leaves that line fixed.
  final void Function(BuildContext context)? onChangeProblem;

  /// The patient opened their profile from the profile line, and has closed
  /// it again, perhaps with a new year of birth or sex (P3). The flow reads
  /// the profile again: a new age band or sex is a new answer (R1). Null
  /// leaves the profile line fixed, so no change can be made that nothing
  /// reads.
  final void Function(BuildContext context)? onProfileClosed;

  /// As [QuestionModel.onBack]. While an answer is open for changing, back
  /// closes it first.
  final void Function(BuildContext context)? onBack;
}
