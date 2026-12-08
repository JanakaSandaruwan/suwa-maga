import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import 'assessment_models.dart';

/// The app language, from the locale the app is showing (L3).
AppLanguage languageOf(BuildContext context) =>
    AppLanguage.fromCode(Localizations.localeOf(context).languageCode);

/// A screen body that scrolls when Sinhala or Tamil text runs long, with
/// [bottom] at the foot of the screen when everything fits (Q5).
///
/// Laid out without intrinsic heights: a child that reports less than it
/// takes, such as an answer box whose hidden hint wraps (#59), scrolls with
/// the rest rather than overflowing.
class AssessmentBody extends StatelessWidget {
  const AssessmentBody({super.key, required this.top, this.bottom = const []});

  final List<Widget> top;
  final List<Widget> bottom;

  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) {
    Widget group(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: children,
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              // Never closer than a gap either side of a spacer would be.
              spacing: _gap * 2,
              children: [group(top), if (bottom.isNotEmpty) group(bottom)],
            ),
          ),
        ),
      ),
    );
  }
}

/// A short message above the inputs, with an icon so it isn't carried by
/// colour alone (Q8).
class NoticeBox extends StatelessWidget {
  const NoticeBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.todaySurface,
          border: Border.all(color: AppColors.today),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const Icon(Icons.info_outline, color: AppColors.today),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

/// Says that AI wrote what the screen shows and no doctor has checked it
/// (#161): on a question Gemini wrote, on the check screen after such
/// questions, on the card they end in and on the summary for the doctor. In
/// ink beside an icon, in its own box, so it does not rely on colour (Q8);
/// it wraps at any text size.
class AiNotice extends StatelessWidget {
  const AiNotice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        const Icon(Icons.info_outline, size: 22, color: AppColors.ink),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}

/// What the check screen's "Main problem" line says after questions Gemini
/// wrote (#161), where a reviewed presentation shows its label: app text in
/// all three languages, never the model's words and never the patient's.
LocalizedText aiProblemLabel() => LocalizedText(
  en: lookupAppLocalizations(const Locale('en')).assessment_ai_problem,
  si: lookupAppLocalizations(const Locale('si')).assessment_ai_problem,
  ta: lookupAppLocalizations(const Locale('ta')).assessment_ai_problem,
);

/// The text for an [AssessmentNotice]. With [openPrompt], the wording for
/// the open prompt after "Something else", which has nothing to tap (C3, C6).
String noticeText(
  AppLocalizations l10n,
  AssessmentNotice notice, {
  bool openPrompt = false,
}) => switch ((notice, openPrompt)) {
  (AssessmentNotice.askAgain, false) => l10n.assessment_notice_ask_again,
  (AssessmentNotice.askAgain, true) => l10n.assessment_notice_open_ask_again,
  (AssessmentNotice.tapOrType, false) => l10n.assessment_notice_tap_or_type,
  (AssessmentNotice.tapOrType, true) => l10n.assessment_notice_open_tap_or_type,
  // The same words with or without buttons: it asks the patient for nothing
  // on this screen.
  (AssessmentNotice.reportNotUsed, _) => l10n.assessment_notice_report_not_used,
};

/// Shown while the flow waits on the model. Nothing else waits with it: the
/// 1990 button stays live (E3).
class BusyLine extends StatelessWidget {
  const BusyLine({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        spacing: 12,
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context).assessment_reading,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// A full-width answer button whose text wraps (C2, Q7).
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.muted = false,
    this.selected = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// For "I am not sure": the same button, quieter text.
  final bool muted;

  /// The answer currently held, when changing it on the check screen.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          alignment: AlignmentDirectional.centerStart,
          backgroundColor: AppColors.card,
          foregroundColor: muted ? AppColors.muted : AppColors.ink,
          minimumSize: const Size.fromHeight(58),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          spacing: 10,
          children: [
            // Styled here, not with the button's textStyle, which would drop
            // the theme's Sinhala and Tamil fonts.
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (selected) const Icon(Icons.check, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

/// Sends back, the app bar's arrow or the phone's back gesture, to [onBack]
/// instead of the router. With [onBack] null, back is the router's.
class BackHandler extends StatelessWidget {
  const BackHandler({super.key, required this.onBack, required this.child});

  final VoidCallback? onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    return PopScope<Object?>(
      canPop: onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack?.call();
      },
      child: child,
    );
  }
}

/// True when the app bar shows no back arrow: the flow opened the screen with
/// `go`, so there is no screen below it. The screen then shows [BackLink].
bool needsBackLink(BuildContext context) =>
    !(ModalRoute.of(context)?.impliesAppBarDismissal ?? false);

/// The screen's own Back button, for when the app bar has none.
class BackLink extends StatelessWidget {
  const BackLink({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_back),
        label: Text(AppLocalizations.of(context).common_back),
      ),
    );
  }
}
