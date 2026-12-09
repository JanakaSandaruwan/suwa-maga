/// Pieces the outcome and emergency cards share.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../directory/nearest.dart';
import 'url_opener.dart';

/// The language the screen is shown in, for picking a [LocalizedText].
AppLanguage cardLanguage(BuildContext context) =>
    AppLanguage.fromCode(Localizations.localeOf(context).languageCode);

/// The `extra` the current route was opened with, if it is a [T].
T? routeExtra<T extends Object>(BuildContext context) {
  if (GoRouter.maybeOf(context) == null) return null;
  return switch (GoRouterState.of(context).extra) {
    final T value => value,
    _ => null,
  };
}

/// A small upper-case heading, as in the design ("WHERE TO GO").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.muted,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    ),
  );
}

/// A white box with a thin border, holding a card's sections.
class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// One item of a list, with a bullet.
class Bullet extends StatelessWidget {
  const Bullet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('\u2022  '),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// One directory row: name, when it is open, whether it is free, when the
/// row was last checked (F2), a label on a synthetic row (F3) and its maps
/// link. Every detail comes from the row itself (D5). With [km], how far it
/// is from the phone (#215).
class FacilityDetails extends StatelessWidget {
  const FacilityDetails(this.facility, {super.key, this.km});

  final Facility facility;

  /// The distance from the phone, when its position is known ([Nearest]).
  final double? km;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final f = facility;
    final maps = _mapsUri(f.mapsUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          f.name.of(language),
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (km case final km?)
          Text(
            distanceText(l10n, km),
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        const SizedBox(height: 2),
        Text(
          [
            f.clinicDays.of(language),
            f.hours.of(language),
            f.free ? l10n.outcome_free : l10n.outcome_not_free,
          ].join(' · '),
          style: text.bodyMedium,
        ),
        if (f.synthetic) ...[
          const SizedBox(height: 6),
          _SyntheticTag(l10n.outcome_synthetic),
        ],
        const SizedBox(height: 4),
        Text(
          l10n.outcome_updated(f.lastUpdated),
          style: text.bodySmall?.copyWith(color: AppColors.muted),
        ),
        if (maps != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(minTapTarget, minTapTarget),
              ),
              onPressed: () => openOrExplain(
                context,
                maps,
                failed: l10n.outcome_maps_failed,
              ),
              icon: const Icon(Icons.place_outlined),
              label: Text(l10n.outcome_open_in_maps),
            ),
          ),
      ],
    );
  }

  /// Only web and geo links leave the app; anything else is not shown.
  static Uri? _mapsUri(String? url) {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return null;
    return const {'https', 'http', 'geo'}.contains(uri.scheme) ? uri : null;
  }
}

/// Marks a made-up directory row with an icon and words, not colour (F3, Q8).
class _SyntheticTag extends StatelessWidget {
  const _SyntheticTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.muted),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.info_outline, size: 16, color: AppColors.muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}
