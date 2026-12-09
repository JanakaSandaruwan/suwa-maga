import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../directory/nearest.dart';
import 'card_parts.dart';

/// The emergency card, "Go to hospital now" (R2): the 1990 button, why, the
/// emergency units from the directory and what to do while waiting.
///
/// Built from the [EmergencyCard] alone, synchronously: no network, no model
/// call and no content load stands between the red flag and this screen
/// (E2, E3). It never shows possible causes (D9).
class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key, this.card});

  /// The card to show. When null, the card the route was opened with (see
  /// [open]); with neither, the card still shows, without a reason or units.
  final EmergencyCard? card;

  /// Ends the interview and shows [card], from [CardBuilder.emergency] (R2).
  static void open(BuildContext context, EmergencyCard card) =>
      context.go(Routes.emergency, extra: card);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final shown =
        card ??
        routeExtra<EmergencyCard>(context) ??
        const EmergencyCard(facilities: []);
    final reason = shown.reason;

    return AppShell(
      callButton: CallButtonStyle.full,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.emergency_call_1990_hint,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            const _EmergencyBanner(),
            if (reason != null) ...[
              const SizedBox(height: 16),
              Text(
                l10n.emergency_reason(reason.of(language)),
                style: text.bodyLarge,
              ),
            ],
            if (shown.facilities.isNotEmpty) ...[
              const SizedBox(height: 16),
              // #215: the nearest first once the phone's position is known,
              // and then only the three nearest. The list shows at once and
              // nothing here waits for a position. No "Show the nearest
              // first" here: the phone's location prompt would cover this
              // card and its 1990 button (E1). The position is read only if
              // the phone allowed it before.
              NearestPlaces(
                places: shown.facilities,
                builder: (context, places, here) => CardBox(
                  children: [
                    SectionLabel(l10n.emergency_or_go_to),
                    const SizedBox(height: 4),
                    for (final (i, facility)
                        in (here == null ? places : places.take(3))
                            .indexed) ...[
                      if (i > 0) const Divider(height: 24),
                      FacilityDetails(facility, km: kmFrom(here, facility)),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.emergency_while_you_wait,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 4),
            // No medicine advice here (D3): "Do not take any new medicine"
            // was left out and its string removed (#45).
            for (final item in [
              l10n.emergency_wait_bring_book,
              l10n.emergency_wait_company,
            ])
              Bullet(item),
            const SizedBox(height: 24),
            Row(
              children: [
                const Icon(Icons.wifi_off, size: 18, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.emergency_works_offline,
                    style: text.bodySmall?.copyWith(color: AppColors.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go(Routes.home),
              child: Text(l10n.emergency_back_to_app),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Go to hospital now" with a warning triangle: a word and a shape, not
/// colour alone (Q8).
class _EmergencyBanner extends StatelessWidget {
  const _EmergencyBanner();

  static const _surface = Color(0xFFFDF0EC);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: AppColors.emergency, width: 2),
        borderRadius: BorderRadius.circular(cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 28,
            color: AppColors.emergencyDark,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.emergency_title,
                    style: text.headlineSmall?.copyWith(
                      color: AppColors.emergencyDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.emergency_subtitle,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.emergencyDark,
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
