import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder from T02. T14 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class CheckScreen extends StatelessWidget {
  const CheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen(
      title: l10n.check_title,
      task: 'T14',
      links: {l10n.check_confirm: Routes.outcome},
    );
  }
}
