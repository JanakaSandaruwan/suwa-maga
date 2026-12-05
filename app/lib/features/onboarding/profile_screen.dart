import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

/// Placeholder from T02. T12 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'Your profile',
      task: 'T12',
      links: const {'Continue': Routes.home},
    );
  }
}
