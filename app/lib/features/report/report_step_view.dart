import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../report/report_crop.dart';
import '../assessment/assessment_layout.dart';
import 'report_photo_screen.dart';
import 'report_step.dart';
import 'report_values_view.dart';

/// The screen for one [ReportStep] (#163), on the question route. Each sits
/// in the app's shell, so the 1990 button is in the app bar on all three
/// (E1) and waits on nothing.
class ReportStepView extends StatelessWidget {
  const ReportStepView({super.key, required this.step});

  final ReportStep step;

  @override
  Widget build(BuildContext context) => switch (step) {
    final ReportAsk step => ReportAskView(step: step),
    final ReportReadWait step => ReportReadingView(step: step),
    final ReportCheck step => ReportValuesView(step: step),
  };
}

/// The report question: does the patient have a recent test report? Three
/// choices, each an app string, and Back.
///
/// "Yes, I will take a photo of it" opens the report photo screen over this
/// one. Its first step says, before the camera or the photo chooser opens,
/// that either covers the 1990 button until it is closed (E1), and what is
/// sent. It hands back the framed part only once the patient has seen it
/// and agreed. Any other way out of it comes back here with nothing, and the
/// three choices are still on the screen.
class ReportAskView extends StatelessWidget {
  const ReportAskView({super.key, required this.step, this.photo});

  final ReportAsk step;

  /// Opens the photo screen and waits for the crop, or for nothing. Tests
  /// pass their own; the app leaves it out and pushes [ReportPhotoScreen].
  final Future<ReportCrop?> Function(BuildContext context)? photo;

  static Future<ReportCrop?> _photoScreen(BuildContext context) =>
      Navigator.of(context).push<ReportCrop>(
        MaterialPageRoute(builder: (_) => const ReportPhotoScreen()),
      );

  Future<void> _takePhoto(BuildContext context) async {
    final crop = await (photo ?? _photoScreen)(context);
    // No photo, or the question has gone meanwhile: nothing is read.
    if (crop == null || !context.mounted) return;
    step.onPhoto(context, crop);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onBack = step.onBack;
    void back() => onBack?.call(context);
    return BackHandler(
      onBack: onBack == null ? null : back,
      child: AppShell(
        body: AssessmentBody(
          top: [
            if (onBack != null && needsBackLink(context))
              BackLink(onPressed: back),
            Text(
              l10n.assessment_report_question,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            ChoiceButton(
              label: l10n.assessment_report_photo,
              onPressed: () => _takePhoto(context),
            ),
            ChoiceButton(
              label: l10n.assessment_report_type,
              onPressed: () => step.onType(context),
            ),
            ChoiceButton(
              label: l10n.assessment_report_none,
              onPressed: () => step.onNone(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// The wait while the framed part of the photo is read. It says who reads
/// it, how long that may take and what comes next. The button, the back
/// link and the phone's back all leave; the flow then drops the reply and
/// opens the values screen for typing.
class ReportReadingView extends StatelessWidget {
  const ReportReadingView({super.key, required this.step});

  final ReportReadWait step;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    void stop() => step.onStop(context);
    return BackHandler(
      onBack: stop,
      child: AppShell(
        body: AssessmentBody(
          top: [
            if (needsBackLink(context)) BackLink(onPressed: stop),
            Text(
              l10n.report_reading_title,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.report_reading_body,
                      style: text.bodyLarge?.copyWith(color: AppColors.ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
          bottom: [
            OutlinedButton(
              onPressed: stop,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.card,
                foregroundColor: AppColors.ink,
              ),
              child: Text(l10n.report_reading_stop),
            ),
          ],
        ),
      ),
    );
  }
}
