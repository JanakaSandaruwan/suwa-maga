import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';

/// The 1990 button the app shell puts on every screen (E1).
///
/// Placeholder from T02: it renders but does not dial yet. T15 owns this
/// folder: make [onPressed] call `tel:1990` with url_launcher, with no network
/// and no model call in the way (E2, E3). Keep the class name and constructor.
class Call1990Button extends StatelessWidget {
  const Call1990Button({super.key, this.compact = false});

  /// A pill for the app bar mid-flow; otherwise a full-width bar.
  final bool compact;

  void onPressed() {}

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.emergency,
      foregroundColor: Colors.white,
      minimumSize: compact
          ? const Size(minTapTarget, minTapTarget)
          : const Size.fromHeight(56),
      shape: compact ? const StadiumBorder() : null,
    );
    return FilledButton.icon(
      style: style,
      onPressed: onPressed,
      icon: const Icon(Icons.phone),
      label: Text(compact ? l10n.common_call_1990 : l10n.common_call_1990_now),
    );
  }
}
