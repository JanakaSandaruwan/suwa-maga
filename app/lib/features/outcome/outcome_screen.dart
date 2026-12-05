import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

/// Placeholder from T02. T15 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class OutcomeScreen extends StatelessWidget {
  const OutcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'What to do next',
      task: 'T15',
      links: const {'Directory': Routes.directory, 'Home': Routes.home},
    );
  }
}
