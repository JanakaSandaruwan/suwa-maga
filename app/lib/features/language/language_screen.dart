import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

/// Placeholder from T02. T13 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'Choose a language',
      task: 'T13',
      links: const {'Continue': Routes.signIn},
    );
  }
}
