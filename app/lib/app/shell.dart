import 'package:material_ui/material_ui.dart';

import '../features/emergency/call_1990_button.dart';
import '../features/language/language_button.dart';

/// How the 1990 button shows on a screen (E1): full width on the home and
/// emergency screens, a pill in the app bar once the patient is mid-flow.
enum CallButtonStyle { full, pill }

/// The frame every screen sits in: app bar with the language button (L3) and
/// a slot for the 1990 button, which is on every screen (E1).
///
/// The slot shows [Call1990Button] and the bar shows [LanguageButton]; T15 and
/// T13 build those inside their own folders, so this file need not change.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.body,
    this.title,
    this.callButton = CallButtonStyle.pill,
  });

  final Widget body;
  final String? title;
  final CallButtonStyle callButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: title == null ? null : Text(title!),
        actions: [
          const LanguageButton(),
          if (callButton == CallButtonStyle.pill)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: 8),
              child: Call1990Button(compact: true),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (callButton == CallButtonStyle.full)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Call1990Button(),
              ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
