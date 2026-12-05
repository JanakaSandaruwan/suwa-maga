import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../l10n/gen/app_localizations.dart';

/// Placeholder from T02. T14 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen(
      title: l10n.home_title,
      task: 'T14',
      links: {
        'Answer a question': Routes.question,
        l10n.home_health_tips: Routes.tips,
        'Emergency card': Routes.emergency,
      },
      callButton: CallButtonStyle.full,
    );
  }
}
