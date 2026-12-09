import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../emergency/card_parts.dart';
import '../emergency/url_opener.dart';
import 'bundled_content.dart';
import 'nearest.dart';

/// The facility directory (F1–F3): every row of the bundle, in file order,
/// or nearest the phone first once its position is known (#215).
/// Each shows its clinic days, hours, services, what to bring, whether it is
/// free, when it was last checked, a label if it is made up, and its maps
/// link if it has one.
///
/// Every facility detail comes from the directory rows (D5); only the labels
/// around them are app strings. Read from the bundle in the app, so it works
/// with no network (Q3). The full-width 1990 button is above it (E1).
class DirectoryScreen extends StatelessWidget {
  const DirectoryScreen({super.key, this.content});

  /// The bundle to show; when null, the one shipped in the app.
  final ContentBundle? content;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BundledContent(
      content: content,
      builder: (context, content) => AppShell(
        callButton: CallButtonStyle.full,
        body: NearestPlaces(
          places: content.directory,
          builder: (context, places, here) => _Directory(places, here: here),
        ),
      ),
      loading: const AppShell(
        callButton: CallButtonStyle.full,
        body: SizedBox.shrink(),
      ),
      // With no bundle the screen stays on its T02 placeholder, as home
      // stays on its T17 one with no flow.
      missing: PlaceholderScreen(
        title: l10n.directory_title,
        task: 'T16',
        links: const {'Home': Routes.home},
        callButton: CallButtonStyle.full,
      ),
    );
  }
}

class _Directory extends StatelessWidget {
  const _Directory(this.facilities, {this.here});

  final List<Facility> facilities;

  /// The phone's position, if known ([Nearest]).
  final Here? here;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.directory_title,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          const NearestButton(),
          // File order, in which the content puts each service's main place
          // first, until the phone's position is known (#215).
          for (final facility in facilities) ...[
            const SizedBox(height: 12),
            _FacilityCard(
              facility,
              km: kmFrom(here, facility),
              key: ValueKey(facility.id),
            ),
          ],
        ],
      ),
    );
  }
}

/// One directory row, with every detail F1 asks for, its last-updated date
/// (F2) and, on a made-up row, a label saying so (F3).
class _FacilityCard extends StatelessWidget {
  const _FacilityCard(this.facility, {super.key, this.km});

  final Facility facility;

  /// The distance from the phone, if its position is known (#215).
  final double? km;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final f = facility;
    final maps = _mapsUri(f.mapsUrl);
    return CardBox(
      children: [
        Semantics(
          header: true,
          child: Text(
            f.name.of(language),
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (km case final km?)
          Text(
            distanceText(l10n, km),
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        if (f.synthetic) ...[
          const SizedBox(height: 8),
          _SyntheticLabel(l10n.directory_synthetic),
        ],
        _Field(l10n.directory_clinic_days, f.clinicDays.of(language)),
        _Field(l10n.directory_hours, f.hours.of(language)),
        _Field(l10n.directory_services, f.services.of(language)),
        _Field(l10n.directory_bring, f.bring.of(language)),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              f.free ? Icons.money_off : Icons.payments_outlined,
              size: 20,
              color: AppColors.ink,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                f.free ? l10n.directory_free : l10n.directory_not_free,
                style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.directory_last_updated(f.lastUpdated),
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
                failed: l10n.directory_maps_failed,
              ),
              icon: const Icon(Icons.place_outlined),
              label: Text(l10n.directory_open_in_maps),
            ),
          ),
      ],
    );
  }
}

/// A row's maps link, if it is an https link: anything else is not shown.
Uri? _mapsUri(String? url) {
  final uri = url == null ? null : Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri;
}

/// A label and its value, read out together.
class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: text.labelMedium?.copyWith(
                color: AppColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(value, style: text.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Marks a made-up row with an icon and words, not colour alone (F3, Q8).
class _SyntheticLabel extends StatelessWidget {
  const _SyntheticLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.todaySurface,
      border: Border.all(color: AppColors.today),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, size: 18, color: AppColors.today),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
