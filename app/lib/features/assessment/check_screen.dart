import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import 'assessment_layout.dart';
import 'assessment_models.dart';
import 'assessment_scope.dart';

/// The check route. Shows [CheckView] for the flow's [CheckModel]; with no
/// flow wired in (T17), the T02 placeholder.
class CheckScreen extends StatelessWidget {
  const CheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AssessmentScope.maybeOf(context)?.check;
    if (model != null) return CheckView(model: model);
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen(
      title: l10n.check_title,
      task: 'T17',
      links: {l10n.check_confirm: Routes.outcome},
    );
  }
}

/// One answer as the check screen plays it back.
class CheckLine {
  const CheckLine({required this.question, required this.answer});

  final Question question;

  /// The answer held, or null for "I am not sure".
  final AnswerOption? answer;
}

/// The lines for every answer in [model], in the table's question order:
/// questions that had their own screen, then those filled from what the
/// patient typed or said. A pair the table doesn't have gets no line.
({List<CheckLine> asked, List<CheckLine> alsoToldUs}) checkLines(
  CheckModel model,
) {
  final asked = <CheckLine>[];
  final alsoToldUs = <CheckLine>[];
  for (final question in model.presentation.questions) {
    final answerId = model.answers[question.id];
    final CheckLine line;
    if (answerId != null) {
      final answer = question.answer(answerId);
      if (answer == null) continue;
      line = CheckLine(question: question, answer: answer);
    } else if (model.unsure.contains(question.id)) {
      line = CheckLine(question: question, answer: null);
    } else {
      continue;
    }
    (model.asked.contains(question.id) ? asked : alsoToldUs).add(line);
  }
  return (asked: asked, alsoToldUs: alsoToldUs);
}

/// This is what I understood (C7): every answer, including those the model
/// filled for questions never shown, each with its question's short label and
/// the answer's label. Tapping a line opens that question's declared answers
/// to fix it; nothing reaches the outcome until the patient confirms.
class CheckView extends StatefulWidget {
  const CheckView({super.key, required this.model});

  final CheckModel model;

  @override
  State<CheckView> createState() => _CheckViewState();
}

class _CheckViewState extends State<CheckView> {
  /// After "No, I want to change something": ask which line.
  bool _choosing = false;

  /// The question whose answer is being changed.
  String? _editing;

  void _edit(String questionId) => setState(() {
    _editing = questionId;
    _choosing = false;
  });

  void _closeEditor() => setState(() => _editing = null);

  /// The saved profile, over this screen (P3). Its Done pops back here with
  /// the interview as it was: the flow holds the interview, not the route.
  /// Then the flow reads the profile again, in case the age or sex changed
  /// ([CheckModel.onProfileClosed]). The profile screen carries the 1990
  /// button too (E1).
  Future<void> _openProfile() async {
    setState(() {
      _editing = null;
      _choosing = false;
    });
    await context.push(Routes.profile);
    if (!mounted) return;
    widget.model.onProfileClosed?.call(context);
  }

  void _fix(CheckLine line, String answerId) {
    _closeEditor();
    if (line.answer?.id == answerId) return;
    widget.model.onFix(context, line.question.id, answerId);
  }

  void _fixNotSure(CheckLine line) {
    _closeEditor();
    if (line.answer == null) return;
    widget.model.onFixNotSure(context, line.question.id);
  }

  /// Back closes an open answer, or the "which line" prompt, before it
  /// leaves the screen.
  void _back() {
    if (_editing != null || _choosing) {
      setState(() {
        _editing = null;
        _choosing = false;
      });
      return;
    }
    widget.model.onBack?.call(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = languageOf(context);
    final text = Theme.of(context).textTheme;
    final model = widget.model;
    final lines = checkLines(model);
    final age = model.age;
    final sex = model.sex;
    final onChangeProblem = model.onChangeProblem;
    final canOpenProfile = model.onProfileClosed != null;
    final open = _editing != null || _choosing;

    Widget lineFor(CheckLine line) => line.question.id == _editing
        ? _Editor(
            line: line,
            onAnswer: (answerId) => _fix(line, answerId),
            onNotSure: () => _fixNotSure(line),
            onCancel: _closeEditor,
          )
        : _Line(
            caption: line.question.label.of(language),
            value: line.answer?.label.of(language) ?? l10n.question_not_sure,
            highlight: _choosing,
            onTap: () => _edit(line.question.id),
          );

    return BackHandler(
      onBack: model.onBack != null || open ? _back : null,
      child: AppShell(
        body: AssessmentBody(
          top: [
            if (model.onBack != null && needsBackLink(context))
              BackLink(onPressed: _back),
            Text(
              l10n.check_title,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              l10n.check_subtitle,
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            // #161: some of the questions below are Gemini's words, or all of them
            // for a problem with no reviewed table (#203).
            if (model.presentation.aiWritten)
              AiNotice(text: l10n.assessment_ai_check_notice),
            // #163: the confirmed test values were not used, and no question
            // came after that to say it on.
            if (model.reportNotUsed)
              NoticeBox(text: l10n.assessment_notice_report_not_used),
            if (_choosing) NoticeBox(text: l10n.assessment_change_prompt),
            Material(
              color: AppColors.card,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppColors.border),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _divided([
                  _Line(
                    caption: l10n.check_main_problem,
                    value: model.presentation.label.of(language),
                    highlight: _choosing && onChangeProblem != null,
                    onTap: onChangeProblem == null
                        ? null
                        : () => onChangeProblem(context),
                  ),
                  ...lines.asked.map(lineFor),
                  if (lines.alsoToldUs.isNotEmpty) ...[
                    _SectionLabel(l10n.check_also_told_us),
                    ...lines.alsoToldUs.map(lineFor),
                  ],
                  if (age != null && sex != null)
                    _Line(
                      caption: l10n.check_from_profile,
                      value: l10n.check_profile_line(age, sex.json),
                      highlight: _choosing && canOpenProfile,
                      onTap: canOpenProfile ? _openProfile : null,
                    ),
                ]),
              ),
            ),
          ],
          bottom: [
            if (_editing == null) ...[
              FilledButton(
                onPressed: () => model.onConfirm(context),
                child: Text(l10n.check_confirm),
              ),
              OutlinedButton(
                onPressed: () => setState(() => _choosing = true),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.card,
                  foregroundColor: AppColors.ink,
                ),
                child: Text(l10n.check_change),
              ),
            ],
            // With the possible-causes line on (D9), the card may list causes
            // a doctor may check for, so "I will not name an illness" would be
            // untrue; that presentation gets its own promise.
            Text(
              model.presentation.showPossibleCauses
                  ? l10n.assessment_no_diagnosis_possible_causes
                  : l10n.check_no_diagnosis,
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  static List<Widget> _divided(List<Widget> rows) => [
    for (var i = 0; i < rows.length; i++) ...[
      if (i > 0)
        const Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: Color(0xFFEFEBE6),
        ),
      rows[i],
    ],
  ];
}

/// "Also told us": answers the patient gave without being asked.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.muted,
        ),
      ),
    ),
  );
}

/// One played-back line: a caption and a value; tapping it changes it.
class _Line extends StatelessWidget {
  const _Line({
    required this.caption,
    required this.value,
    this.highlight = false,
    this.onTap,
  });

  final String caption;
  final String value;

  /// After "No, I want to change something", lines that can change say so.
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  caption,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              highlight ? Icons.edit : Icons.chevron_right,
              color: highlight ? AppColors.primary : AppColors.muted,
            ),
        ],
      ),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Align(alignment: AlignmentDirectional.centerStart, child: content),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// A line opened for changing: the question as asked and its declared
/// answers, the one held marked, plus "I am not sure" and cancel.
class _Editor extends StatelessWidget {
  const _Editor({
    required this.line,
    required this.onAnswer,
    required this.onNotSure,
    required this.onCancel,
  });

  final CheckLine line;
  final void Function(String answerId) onAnswer;
  final VoidCallback onNotSure;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = languageOf(context);
    final question = line.question;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            question.text.of(language),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          for (final answer in question.answers)
            ChoiceButton(
              label: answer.label.of(language),
              selected: answer.id == line.answer?.id,
              onPressed: () => onAnswer(answer.id),
            ),
          ChoiceButton(
            label: l10n.question_not_sure,
            muted: true,
            selected: line.answer == null,
            onPressed: onNotSure,
          ),
          TextButton(onPressed: onCancel, child: Text(l10n.assessment_cancel)),
        ],
      ),
    );
  }
}
