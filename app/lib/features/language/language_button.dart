import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/language_scope.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';

/// The language button the app shell puts on every screen (L3).
///
/// Placeholder from T02: shows the current language and opens the language
/// screen. T13 owns this folder; keep the class name and constructor.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final language = AppLanguageScope.of(context).value;
    return Tooltip(
      message: AppLocalizations.of(context).common_change_language,
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(minTapTarget, minTapTarget),
        ),
        onPressed: () => context.push(Routes.language),
        child: Text(language.code.toUpperCase()),
      ),
    );
  }
}
