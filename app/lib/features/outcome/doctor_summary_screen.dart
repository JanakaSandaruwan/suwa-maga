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
/// warning sign or possible cause. Besides the answers, [notes]: above them
/// the main problem and the patient's age and sex, worded as the check screen
/// shows them (#208); after them, behind the `AI_TREE` switch, the test
/// values the patient confirmed from a report (#205).
///
/// After questions Gemini wrote ([aiWritten], #161), some of the labels are
/// a model's words, so the screen tells the doctor that AI wrote some of the
/// questions and no doctor has checked them.
///
/// With a test report ([DoctorNotes.report], #205), the values the patient
/// confirmed follow the answers: each test, its number and standard unit,
/// and the dengue NS1 result, under a line saying the patient checked them
/// against the paper.
class DoctorSummaryScreen extends StatelessWidget {
  const DoctorSummaryScreen({
    super.key,
    required this.summary,
    this.aiWritten = false,
    this.notes = const DoctorNotes(),
  });

  final List<SummaryLine> summary;

  /// [OutcomeCard.aiWritten].
  final bool aiWritten;

  /// What the summary shows besides [summary].
  final DoctorNotes notes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final report = notes.report;
    // #208: who the patient is and what the check was about, before what
    // they answered. As on the check screen, the age and sex only with an
    // age from the profile.
    final head = [
      if (notes.problem case final problem?)
        (l10n.outcome_doctor_problem, problem.of(language)),
      if ((notes.age, notes.sex) case (final age?, final sex?))
        (l10n.outcome_doctor_patient, l10n.check_profile_line(age, sex.json)),
    ];
    final lines = [
      ...head,
      for (final line in summary)
        (line.question.of(language), line.answer.of(language)),
    ];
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
                for (final (i, (name, value)) in lines.indexed) ...[
                  if (i > 0) const Divider(height: 20),
                  _Value(name, value),
                ],
                if (summary.isEmpty) ...[
                  if (head.isNotEmpty) const Divider(height: 20),
                  Text(l10n.outcome_doctor_empty),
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

/// What the summary shows besides the card's answers (D7). All of it stays
/// on the phone: no request carries any of it (X1, X2, P4).
class DoctorNotes {
  const DoctorNotes({this.problem, this.age, this.sex, this.report});

  /// The label of the problem the check was about, as the check screen's
  /// "Main problem" line shows it: the home-screen problem's, or for a
  /// problem the patient typed, the words that stand for it (#208). Null on
  /// the not-covered card the open prompt goes to, which follows no problem.
  final LocalizedText? problem;

  /// The patient's age this year and sex, from the profile (#208). Null
  /// without one; [sex] is shown only with [age], as on the check screen.
  final int? age;
  final Sex? sex;

  /// The test values the patient confirmed on the values screen (#205), or
  /// null.
  final ReportValues? report;
}

/// One line: what it is, then the value. A question and its answer, a
/// confirmed test value, the main problem or the patient's age and sex.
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
