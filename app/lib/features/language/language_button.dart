import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/language_scope.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';

/// The language button the app shell puts on every screen (L3): a pill with
/// the current language's code, as in the design.
///
/// A tap opens the language screen over the current screen; choosing there
/// comes back to it in the new language. The language screen is a full screen
/// in the shell rather than a sheet, so the 1990 button is never covered (E1).
///
/// On the language screen itself the pill is hidden: the screen is the
/// language control, and a greyed "EN" before any choice would read as if
/// English were already chosen. It keeps its place in the app bar, so the
/// shell's every-screen check (router_test) still finds it.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  static const _text = Color(0xFF4A4440);

  @override
  Widget build(BuildContext context) {
    final language = AppLanguageScope.of(context).value;
    final hidden = OnLanguageScreen.isAbove(context);
    final button = Padding(
      // Clear of the screen edge and of the 1990 pill beside it.
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Tooltip(
        message: AppLocalizations.of(context).common_change_language,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            // As tall as the 1990 pill: 48dp to tap (Q7).
            minimumSize: const Size(minTapTarget, minTapTarget),
            visualDensity: VisualDensity.standard,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: const StadiumBorder(),
            side: const BorderSide(color: AppColors.border),
            backgroundColor: AppColors.card,
            foregroundColor: _text,
            // From the theme, so it keeps the script-font fallback (L1).
            textStyle: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w500),
          ),
          // On the language screen itself there is nothing to open.
          onPressed: hidden ? null : () => context.push(Routes.language),
          child: Text(language.code.toUpperCase()),
        ),
      ),
    );
    // Not drawn, not tappable and not read out; only its size is kept.
    return Visibility(
      visible: !hidden,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: button,
    );
  }
}

/// Wraps the language screen, so the [LanguageButton] in its app bar is
/// hidden and cannot stack a second language screen.
class OnLanguageScreen extends InheritedWidget {
  const OnLanguageScreen({super.key, required super.child});

  static bool isAbove(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OnLanguageScreen>() != null;

  @override
  bool updateShouldNotify(OnLanguageScreen oldWidget) => false;
}
