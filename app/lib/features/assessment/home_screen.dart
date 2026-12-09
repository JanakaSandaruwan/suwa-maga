import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../onboarding/profile_screen.dart';
import 'assessment_layout.dart';
import 'assessment_models.dart';
import 'assessment_scope.dart';
import 'voice_input.dart';
import 'voice_recorder.dart';

/// The home route. Shows [HomeView] for the flow's [HomeModel]; with no flow
/// wired in (T17), the T02 placeholder.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AssessmentScope.maybeOf(context)?.home;
    if (model != null) return HomeView(model: model);
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen(
      title: l10n.home_title,
      task: 'T17',
      links: {
        'Answer a question': Routes.question,
        l10n.home_health_tips: Routes.tips,
        'Emergency card': Routes.emergency,
      },
      callButton: CallButtonStyle.full,
    );
  }
}

/// How do you feel today (C1): one button per presentation, "Something else"
/// for the rest, and voice underneath. The full-width 1990 button sits above
/// it all (E1).
class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.model, this.recorder});

  final HomeModel model;

  /// Records spoken answers; tests pass one with a fake microphone.
  final VoiceClipRecorder? recorder;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with VoiceScreen {
  late final VoiceController _voice = VoiceController(
    recorder: widget.recorder ?? VoiceClipRecorder(),
    onClip: _sendClip,
  );

  @override
  VoiceController get voice => _voice;

  /// Icons for the M1 presentations (C9); any other gets a general one.
  static const _icons = {
    'fever': Icons.thermostat,
    'cough_breathing': Icons.air,
  };

  @override
  void dispose() {
    _voice.dispose();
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

  void _choose(String presentationId) {
    _voice.cancel();
    widget.model.onChoose(context, presentationId);
  }

  void _somethingElse() {
    _voice.cancel();
    widget.model.onSomethingElse(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = languageOf(context);
    final text = Theme.of(context).textTheme;
    return AppShell(
      title: l10n.common_app_name,
      callButton: CallButtonStyle.full,
      body: ListenableBuilder(
        listenable: _voice,
        builder: (context, _) {
          final model = widget.model;
          // Tapping a choice mid-recording throws the take away.
          final enabled = !model.busy;
          return AssessmentBody(
            top: [
              Text(l10n.home_title, style: text.headlineSmall),
              Text(
                l10n.home_subtitle,
                style: text.bodyMedium?.copyWith(color: AppColors.muted),
              ),
              // #161: any health problem can be brought, and the choices
              // below are shortcuts. No list of problems, here or anywhere.
              if (model.anyProblem)
                Text(
                  l10n.assessment_ai_any_problem(l10n.home_something_else),
                  style: text.bodyMedium?.copyWith(color: AppColors.ink),
                ),
              if (model.notice case final notice?)
                NoticeBox(text: noticeText(l10n, notice)),
              for (final p in model.presentations)
                _PresentationButton(
                  icon: _icons[p.id] ?? Icons.medical_services_outlined,
                  label: p.label.of(language),
                  hint: p.hint.of(language),
                  onPressed: enabled ? () => _choose(p.id) : null,
                ),
              _PresentationButton(
                icon: Icons.help_outline,
                label: l10n.home_something_else,
                hint: l10n.home_something_else_hint,
                onPressed: enabled ? _somethingElse : null,
              ),
            ],
            bottom: [
              if (_voice.problem case final problem?)
                VoiceProblemNotice(problem: problem),
              if (model.busy) const BusyLine(),
              if (_voice.active)
                VoicePanel(voice: _voice)
              else if (model.onSpoken != null)
                OutlinedButton.icon(
                  onPressed: enabled ? _voice.start : null,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.ink,
                  ),
                  icon: const Icon(Icons.mic_none),
                  label: Text(l10n.assessment_speak_instead),
                ),
              // #219: the tips and the profile, one card of rows. #217: the
              // profile is the way to "Sign out".
              GroupedCard(
                children: [
                  LinkRow(
                    icon: Icons.lightbulb_outline,
                    label: l10n.home_health_tips,
                    onTap: () => context.push(Routes.tips),
                  ),
                  LinkRow(
                    icon: Icons.person_outline,
                    label: l10n.home_profile,
                    onTap: () => context.push(
                      Routes.profile,
                      extra: ProfileScreen.fromHome,
                    ),
                  ),
                ],
              ),
              // #217: the way to the profile, and to "Sign out" on it.
              TextButton(
                onPressed: () =>
                    context.push(Routes.profile, extra: ProfileScreen.fromHome),
                style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  padding: EdgeInsets.zero,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(l10n.home_profile)),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              Text(
                l10n.common_ai_disclosure,
                style: text.bodySmall?.copyWith(color: AppColors.muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PresentationButton extends StatelessWidget {
  const _PresentationButton({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // #219: a card with the icon in a round badge and a chevron.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        boxShadow: cardShadow,
      ),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          alignment: AlignmentDirectional.centerStart,
          backgroundColor: AppColors.card,
          foregroundColor: AppColors.ink,
          minimumSize: const Size.fromHeight(72),
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cardRadius),
          ),
        ),
        child: Row(
          spacing: 14,
          children: [
            IconBadge(icon, size: 44),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    hint,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
