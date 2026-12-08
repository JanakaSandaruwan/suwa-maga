import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../assessment/assessment_layout.dart' show AiNotice;
import '../emergency/card_parts.dart';

/// "Show this to the doctor" (D7): what the patient answered, each question's
/// short label and the answer's label. Symptoms only: no band, service, test,
/// warning sign or possible cause.
///
/// After questions Gemini wrote ([aiWritten], #161), some of the labels are
/// a model's words, so the screen tells the doctor that AI wrote some of the
/// questions and no doctor has checked them.
class DoctorSummaryScreen extends StatelessWidget {
  const DoctorSummaryScreen({
    super.key,
    required this.summary,
    this.aiWritten = false,
  });

  final List<SummaryLine> summary;

  /// [OutcomeCard.aiWritten].
  final bool aiWritten;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    return AppShell(
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.outcome_doctor_title,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(l10n.outcome_doctor_intro, style: text.bodyMedium),
            if (aiWritten) ...[
              const SizedBox(height: 12),
              AiNotice(text: l10n.outcome_ai_doctor_note),
            ],
            const SizedBox(height: 16),
            CardBox(
              children: [
                if (summary.isEmpty) Text(l10n.outcome_doctor_empty),
                for (final (i, line) in summary.indexed) ...[
                  if (i > 0) const Divider(height: 20),
                  Text(
                    line.question.of(language),
                    style: text.bodySmall?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line.answer.of(language),
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.outcome_doctor_disclosure,
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
