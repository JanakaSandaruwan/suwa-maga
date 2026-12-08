/// What each screen of the test report shows and where its taps go (#163).
/// The flow builds these; the screens only render them and report back, as
/// with the assessment's own models (`assessment_models.dart`). They sit on
/// the question route, where the waiting screen for a Gemini-written tree
/// sits too.
///
/// Three screens, each with the 1990 button in the app bar (E1):
///
/// 1. [ReportAsk]: does the patient have a recent test report? Photograph
///    it, type the values, or no.
/// 2. [ReportReadWait]: the framed part of the photo is being read. Nothing
///    to answer, and a way to leave.
/// 3. [ReportCheck]: every value, as it is on the paper and as the app will
///    use it, for the patient to confirm, change or remove (C7). The same
///    screen takes typed values, opened empty.
///
/// Every word on them is an app string. Nothing Gemini wrote is shown but
/// numbers and the units it chose from a fixed list.
library;

import 'package:flutter/widgets.dart';

import '../../gemini/report_values.dart';
import '../../report/report_crop.dart';

/// One screen of the test report. A [QuestionModel] carries it to the
/// question route.
sealed class ReportStep {
  const ReportStep();
}

/// The report question, in the app's own words: asked once in a check, when
/// the danger check has found no emergency and before any question Gemini
/// wrote.
final class ReportAsk extends ReportStep {
  const ReportAsk({
    required this.onPhoto,
    required this.onType,
    required this.onNone,
    this.onBack,
  });

  /// "Yes, I will take a photo of it", once the patient has taken or chosen
  /// a photo, put the frame around the results, seen what would be sent and
  /// agreed to it: [crop] is what the report photo screen handed back. The
  /// screen opens that one itself and calls this only with a crop; a patient
  /// who comes back without one is still on the question.
  ///
  /// The screen keeps no reference to [crop], and the flow passes it to the
  /// reader and nowhere else.
  final void Function(BuildContext context, ReportCrop crop) onPhoto;

  /// "Yes, I will type the values": the values screen, empty.
  final void Function(BuildContext context) onType;

  /// "No": the check goes on, and nothing about a report is sent.
  final void Function(BuildContext context) onNone;

  /// As `QuestionModel.onBack`.
  final void Function(BuildContext context)? onBack;
}

/// The wait while the framed part of the photo is read. The 1990 button
/// never waits on it (E1, E3).
///
/// Not named `ReportReading`: that is what the reader's reply is called in
/// `lib/gemini/report_reading.dart`.
final class ReportReadWait extends ReportStep {
  const ReportReadWait({required this.onStop});

  /// The button, the back link and the phone's back: all leave the wait.
  /// The flow drops the reply when it comes and opens the values screen for
  /// typing, which says the photo was not read.
  final void Function(BuildContext context) onStop;
}

/// The values screen (C7 for the report): what was read from the photo, or
/// nothing yet when the patient types the values.
///
/// Nothing counts until the patient taps "Use these values". It is the only
/// guard against a number read with the wrong unit or under the wrong test,
/// so it is shown after every reading, whatever was read.
final class ReportCheck extends ReportStep {
  const ReportCheck({
    required this.onUse,
    required this.onSkip,
    this.values,
    this.fromPhoto = false,
    this.notRead = false,
    this.onBack,
  });

  /// What the screen opens with: the results read from the photo, or what
  /// was on the screen when the patient confirmed, before going back to it.
  /// Null for typing, and after a photo that could not be read, until the
  /// patient has confirmed something.
  ///
  /// Its `refused` tests are named on the screen as not read.
  final ReportValues? values;

  /// True when the screen opened with what was read from a photo: its title
  /// then says to check the values. False when the patient types them, also
  /// after a photo that was not read: the title says to type them. It stays
  /// as it was when the patient comes back to the screen.
  final bool fromPhoto;

  /// True when a photo was taken and nothing came of it: the read failed,
  /// was late, found nothing to use, or the patient left the wait. The
  /// screen says so in plain words; the patient types the values or goes on
  /// without them.
  final bool notRead;

  /// "Use these values", with what is on the screen now: each result made
  /// by `standardValue`, so in its standard unit and inside its bounds, and
  /// the dengue NS1 result. Never without a result: with nothing on the
  /// screen the button is off. Its `refused` holds the tests the screen
  /// still names as not read, so that the screen can open with them again;
  /// they are never sent.
  final void Function(BuildContext context, ReportValues values) onUse;

  /// "Go on without a report": the check goes on as if the patient had
  /// answered no.
  final void Function(BuildContext context) onSkip;

  /// As `QuestionModel.onBack`.
  final void Function(BuildContext context)? onBack;
}
