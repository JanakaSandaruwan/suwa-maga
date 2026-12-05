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
class AssessmentBody extends StatelessWidget {
  const AssessmentBody({super.key, required this.top, this.bottom = const []});

  final List<Widget> top;
  final List<Widget> bottom;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [...top, const Spacer(), ...bottom],
            ),
          ),
        ),
      ],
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

/// The text for an [AssessmentNotice].
String noticeText(AppLocalizations l10n, AssessmentNotice notice) =>
    switch (notice) {
      AssessmentNotice.askAgain => l10n.assessment_notice_ask_again,
      AssessmentNotice.tapOrType => l10n.assessment_notice_tap_or_type,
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
