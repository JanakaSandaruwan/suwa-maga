import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../report/report_step_view.dart';
import 'assessment_layout.dart';
import 'assessment_models.dart';
import 'assessment_scope.dart';
import 'preparing_view.dart';
import 'voice_input.dart';
import 'voice_recorder.dart';

/// The question route. Shows [QuestionView] for the flow's [QuestionModel];
/// with no flow wired in (T17), the T02 placeholder.
class QuestionScreen extends StatelessWidget {
  const QuestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AssessmentScope.maybeOf(context)?.question;
    if (model == null) {
      return const PlaceholderScreen(
        title: 'Question',
        task: 'T17',
        links: {'Next': Routes.check},
      );
    }
    // #161: Gemini is writing the questions. Nothing to answer yet.
    if (model.preparing) return PreparingView(model: model);
    // #163: a screen of the test report. A new step is a fresh screen, so
    // the values screen starts from what its own step holds.
    if (model.report case final report?) {
      return ReportStepView(key: ObjectKey(report), step: report);
    }
    // A new question or a re-ask is a fresh screen: typed text is cleared and
    // any recording in progress is thrown away.
    return QuestionView(
      key: ValueKey((model.question?.id, model.number)),
      model: model,
    );
  }
}

/// One question (C8): its declared answers as buttons, "I am not sure", its
/// warning signs, and typing and voice underneath (C2, C3). The buttons come
/// from the question in the content bundle, never from the model.
///
/// Above a reviewed screening question asked before Gemini's
/// ([QuestionModel.safetyQuestion]), one line says that these are safety
/// questions asked before the questions about the patient's problem (#200).
///
/// The one exception (#161) is a question Gemini wrote
/// ([QuestionModel.aiWritten]): the question and its buttons are the model's
/// words, the screen says so under the question, and there is no typing and
/// no voice, so it is answered by tapping only.
class QuestionView extends StatefulWidget {
  const QuestionView({super.key, required this.model, this.recorder});

  final QuestionModel model;

  /// Records spoken answers; tests pass one with a fake microphone.
  final VoiceClipRecorder? recorder;

  @override
  State<QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<QuestionView> with VoiceScreen {
  final _text = TextEditingController();
  late final VoiceController _voice = VoiceController(
    recorder: widget.recorder ?? VoiceClipRecorder(),
    onClip: _sendClip,
  );

  @override
  VoiceController get voice => _voice;

  @override
  void dispose() {
    _voice.dispose();
    _text.dispose();
    super.dispose();
  }

  void _sendClip(SpokenAnswer clip) {
    final onSpoken = widget.model.onSpoken;
    if (!mounted || onSpoken == null) {
      clip.audio.fillRange(0, clip.audio.length, 0);
      return;
    }
    onSpoken(context, clip);
  }

  void _sendText() {
    final text = _text.text.trim();
    if (text.isEmpty || widget.model.busy) return;
    widget.model.onTyped(context, text);
  }

  void _answer(String questionId, String answerId) {
    _voice.cancel();
    widget.model.onAnswer(context, questionId, answerId);
  }

  void _notSure(String questionId) {
    _voice.cancel();
    widget.model.onNotSure(context, questionId);
  }

  void _warningSign(LocalizedText sign) {
    _voice.cancel();
    widget.model.onWarningSign(context, sign);
  }

  void _back() {
    _voice.cancel();
    widget.model.onBack?.call(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = languageOf(context);
    final text = Theme.of(context).textTheme;
    final backLink = widget.model.onBack != null && needsBackLink(context);
    return BackHandler(
      onBack: widget.model.onBack == null ? null : _back,
      child: AppShell(
        body: ListenableBuilder(
          listenable: Listenable.merge([_voice, _text]),
          builder: (context, _) {
            final model = widget.model;
            final question = model.question;
            // Tapping an answer mid-recording throws the take away.
            final enabled = !model.busy;
            return AssessmentBody(
              top: [
                if (backLink) BackLink(onPressed: _back),
                if (question != null) _Progress(number: model.number),
                // #200: the reviewed screening questions before Gemini's
                // are the same whatever the problem is. Say what they are.
                if (model.safetyQuestion)
                  Text(
                    l10n.assessment_safety_first,
                    style: text.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                Text(
                  question?.text.of(language) ?? l10n.assessment_describe_title,
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (model.aiWritten)
                  AiNotice(text: l10n.assessment_ai_question_notice),
                if (model.notice case final notice?)
                  NoticeBox(
                    text: noticeText(
                      l10n,
                      notice,
                      openPrompt: question == null,
                    ),
                  ),
                if (question != null) ...[
                  for (final answer in question.answers)
                    ChoiceButton(
                      label: answer.label.of(language),
                      onPressed: enabled
                          ? () => _answer(question.id, answer.id)
                          : null,
                    ),
                  ChoiceButton(
                    label: l10n.question_not_sure,
                    muted: true,
                    onPressed: enabled ? () => _notSure(question.id) : null,
                  ),
                  if (question.watchFor.isNotEmpty)
                    _WarningSigns(
                      signs: question.watchFor,
                      onPressed: _warningSign,
                    ),
                ],
              ],
              bottom: [
                if (_voice.problem case final problem?)
                  VoiceProblemNotice(
                    problem: problem,
                    openPrompt: question == null,
                  ),
                if (model.busy) const BusyLine(),
                if (_voice.active)
                  VoicePanel(voice: _voice)
                // A question Gemini wrote is answered by tapping only.
                else if (!model.aiWritten)
                  _AnswerField(
                    controller: _text,
                    enabled: enabled,
                    onSend: _sendText,
                    onSpeak: model.onSpoken == null ? null : _voice.start,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The "Question 2" line (`question_progress`), with a bar per screen so far.
class _Progress extends StatelessWidget {
  const _Progress({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < number; i++)
                const _Bar(width: 24, color: AppColors.primary),
              const _Bar(width: 5, color: AppColors.border),
            ],
          ),
        ),
        Text(
          AppLocalizations.of(context).question_progress(number),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.color});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 5,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

/// The question's `watch_for` list. Each sign is a button with an icon and
/// a word, not colour alone (Q8), and stays enabled while the flow waits on
/// the model (E3).
class _WarningSigns extends StatelessWidget {
  const _WarningSigns({required this.signs, required this.onPressed});

  final List<LocalizedText> signs;
  final void Function(LocalizedText sign) onPressed;

  static const _surface = Color(0xFFFDF3F0);

  @override
  Widget build(BuildContext context) {
    final language = languageOf(context);
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            AppLocalizations.of(context).question_watch_for,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          for (final sign in signs)
            OutlinedButton(
              onPressed: () => onPressed(sign),
              style: OutlinedButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                backgroundColor: _surface,
                foregroundColor: AppColors.emergencyDark,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                side: const BorderSide(color: AppColors.emergency, width: 1.5),
              ),
              child: Row(
                spacing: 12,
                children: [
                  const Icon(Icons.warning_amber_rounded),
                  // Styled here, not with the button's textStyle, which would
                  // drop the theme's Sinhala and Tamil fonts.
                  Expanded(
                    child: Text(
                      sign.of(language),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Typing, and the speak button that becomes send once there is text (C3).
class _AnswerField extends StatelessWidget {
  const _AnswerField({
    required this.controller,
    required this.enabled,
    required this.onSend,
    required this.onSpeak,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  /// Null when the flow takes no voice.
  final VoidCallback? onSpeak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasText = controller.text.trim().isNotEmpty;
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size(minTapTarget, minTapTarget),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final speak = onSpeak;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 10,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            enabled: enabled,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            decoration: InputDecoration(
              hintText: l10n.question_type_answer,
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        if (hasText || speak == null)
          IconButton.filled(
            onPressed: enabled && hasText ? onSend : null,
            tooltip: l10n.assessment_send,
            style: buttonStyle,
            icon: const Icon(Icons.send),
          )
        else
          IconButton.filled(
            onPressed: enabled ? speak : null,
            tooltip: l10n.assessment_speak,
            style: buttonStyle,
            icon: const Icon(Icons.mic),
          ),
      ],
    );
  }
}
