import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'shell.dart';
import 'theme.dart';

/// A stand-in screen: its title, the task that will build it, and links to
/// the screens that follow, so the flow can be clicked through. Not
/// patient-facing; each owning task replaces it.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.task,
    this.links = const {},
    this.callButton = CallButtonStyle.pill,
  });

  final String title;

  /// The task key that replaces this screen, e.g. `T14`.
  final String task;

  /// Button label to route.
  final Map<String, String> links;
  final CallButtonStyle callButton;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppShell(
      callButton: callButton,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(title, style: text.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Placeholder · built in $task',
            style: text.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          for (final MapEntry(key: label, value: route) in links.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton(
                onPressed: () => context.go(route),
                child: Text(label),
              ),
            ),
        ],
      ),
    );
  }
}
