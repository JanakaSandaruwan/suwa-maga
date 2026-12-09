import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../gemini/report_values.dart';
import '../../l10n/gen/app_localizations.dart';
import '../assessment/assessment_layout.dart' show AiNotice;
import '../emergency/card_parts.dart';
import '../report/report_values_view.dart' show reportTestName;

/// "Show this to the doctor" (D7): what the patient answered, each question's
/// short label and the answer's label. No band, service, recommended test,
/// warning sign or possible cause. The one thing besides the answers is the
/// test values the patient confirmed from a report, behind the `AI_TREE`
/// switch (#205).
///
/// After questions Gemini wrote ([aiWritten], #161), some of the labels are
/// a model's words, so the screen tells the doctor that AI wrote some of the
/// questions and no doctor has checked them.
///
/// With a test report ([report], #205), the values the patient confirmed
/// follow the answers: each test, its number and standard unit, and the
/// dengue NS1 result, under a line saying the patient checked them against
/// the paper.
class DoctorSummaryScreen extends StatelessWidget {
  const DoctorSummaryScreen({
    super.key,
    required this.summary,
    this.aiWritten = false,
    this.report,
  });

  final List<SummaryLine> summary;

  /// [OutcomeCard.aiWritten].
  final bool aiWritten;

  /// The test values the patient confirmed on the values screen, or null.
  final ReportValues? report;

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
            if (report case final report? when !report.isEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.outcome_doctor_report, style: text.bodyMedium),
              const SizedBox(height: 8),
              CardBox(
                children: [
                  for (final (i, value) in report.values.indexed) ...[
                    if (i > 0) const Divider(height: 20),
                    _Value(
                      reportTestName(l10n, value.test),
                      '${value.written} ${value.unit.symbol}',
                    ),
                  ],
                  if (report.ns1 case final ns1?) ...[
                    if (report.values.isNotEmpty) const Divider(height: 20),
                    _Value(
                      l10n.report_values_ns1,
                      ns1 == DengueNs1.positive
                          ? l10n.report_values_ns1_positive
                          : l10n.report_values_ns1_negative,
                    ),
                  ],
                ],
              ),
            ],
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

/// One confirmed test value: the test's name, then the value.
class _Value extends StatelessWidget {
  const _Value(this.name, this.value);

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: text.bodySmall?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
