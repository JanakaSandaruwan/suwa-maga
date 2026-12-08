import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'assessment_layout.dart';
import 'assessment_models.dart';

/// The waiting screen: Gemini is writing questions, for a problem no
/// reviewed table covers (#161) or after the danger check of the reviewed
/// table a problem has (#176), and the patient has nothing to answer yet.
///
/// It says in plain words what the app is doing, who is writing the
/// questions, and how long that may take. The 1990 button is on it, in the
/// app bar as on every question screen, and never waits on the call (E1).
/// Back, the phone's back gesture and "Stop and go back" all leave; the flow
/// then drops the reply when it comes. Every word is an app string: nothing
/// Gemini wrote is on this screen.
class PreparingView extends StatelessWidget {
  /// [model] is a [QuestionModel.preparing].
  const PreparingView({super.key, required this.model});

  final QuestionModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    void back() => model.onBack?.call(context);
    return BackHandler(
      onBack: model.onBack == null ? null : back,
      child: AppShell(
        body: AssessmentBody(
          top: [
            if (model.onBack != null && needsBackLink(context))
              BackLink(onPressed: back),
            Text(
              l10n.assessment_ai_preparing_title,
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
                      l10n.assessment_ai_preparing_body,
                      style: text.bodyLarge?.copyWith(color: AppColors.ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
          bottom: [
            OutlinedButton(
              onPressed: model.onBack == null ? null : back,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.card,
                foregroundColor: AppColors.ink,
              ),
              child: Text(l10n.assessment_ai_preparing_stop),
            ),
          ],
        ),
      ),
    );
  }
}
