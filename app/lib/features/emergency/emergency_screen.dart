import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../l10n/gen/app_localizations.dart';

/// Placeholder from T02. T15 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen(
      title: l10n.emergency_title,
      task: 'T15',
      links: {l10n.emergency_back_to_app: Routes.home},
      callButton: CallButtonStyle.full,
    );
  }
}
