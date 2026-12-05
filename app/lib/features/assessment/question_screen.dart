import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';

/// Placeholder from T02. T14 owns this folder: replace this widget's body, and
/// keep the class name and const constructor so the router needs no change.
class QuestionScreen extends StatelessWidget {
  const QuestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'Question',
      task: 'T14',
      links: const {'Next': Routes.check},
    );
  }
}
