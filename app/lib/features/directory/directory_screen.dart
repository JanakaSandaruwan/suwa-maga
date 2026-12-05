import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

/// Placeholder from T02. T16 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class DirectoryScreen extends StatelessWidget {
  const DirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'Directory',
      task: 'T16',
      links: const {'Home': Routes.home},
    );
  }
}
