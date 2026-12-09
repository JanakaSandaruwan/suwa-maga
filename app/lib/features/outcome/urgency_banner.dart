import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';

/// The urgency line, first on the card (D2). Each band has its own word and
/// its own shape, so it reads the same without colour (Q8).
class UrgencyBanner extends StatelessWidget {
  const UrgencyBanner(this.band, {super.key});

  final UrgencyBand band;

  /// The shape for each band: a warning triangle, a clock, a calendar, a
  /// house. No two bands share one.
  static IconData icon(UrgencyBand band) => switch (band) {
    UrgencyBand.emergency => Icons.warning_amber_rounded,
    UrgencyBand.seeDoctorToday => Icons.schedule,
    UrgencyBand.seeDoctorSoon => Icons.event,
    UrgencyBand.selfCare => Icons.home_outlined,
  };

  static (String title, String body) words(
    AppLocalizations l10n,
    UrgencyBand band,
  ) => switch (band) {
    UrgencyBand.emergency => (
      l10n.outcome_band_emergency_title,
      l10n.outcome_band_emergency_body,
    ),
    UrgencyBand.seeDoctorToday => (
      l10n.outcome_band_today_title,
      l10n.outcome_band_today_body,
    ),
    UrgencyBand.seeDoctorSoon => (
      l10n.outcome_band_soon_title,
      l10n.outcome_band_soon_body,
    ),
    UrgencyBand.selfCare => (
      l10n.outcome_band_self_care_title,
      l10n.outcome_band_self_care_body,
    ),
  };

  /// Ink, border and background for each band, from the design.
  static (Color ink, Color border, Color surface) _colours(UrgencyBand band) =>
      switch (band) {
        UrgencyBand.emergency => (
          AppColors.emergencyDark,
          AppColors.emergency,
          const Color(0xFFFDF0EC),
        ),
        UrgencyBand.seeDoctorToday => (
          const Color(0xFF6E4100),
          AppColors.today,
          AppColors.todaySurface,
        ),
        UrgencyBand.seeDoctorSoon => (
          AppColors.primary,
          AppColors.primary,
          const Color(0xFFEAF3F2),
        ),
        UrgencyBand.selfCare => (
          AppColors.primary,
          AppColors.border,
          AppColors.card,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final (title, body) = words(AppLocalizations.of(context), band);
    final (ink, border, surface) = _colours(band);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border, width: 1.5),
        borderRadius: BorderRadius.circular(cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon(band), size: 26, color: ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: text.headlineSmall?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: text.bodyMedium?.copyWith(color: ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
