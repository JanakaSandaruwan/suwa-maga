import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/language_scope.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import 'language_button.dart';

/// The bundled font for [language]'s script, so Sinhala and Tamil text on
/// this screen renders with Noto Sans Sinhala or Tamil whatever language the
/// app is in. English keeps the theme's font.
String? scriptFont(AppLanguage language) => switch (language) {
  AppLanguage.si => 'NotoSansSinhala',
  AppLanguage.ta => 'NotoSansTamil',
  AppLanguage.en => null,
};

/// [language]'s name, written in its own script in every language (L2).
String languageName(AppLocalizations l10n, AppLanguage language) =>
    switch (language) {
      AppLanguage.si => l10n.language_sinhala,
      AppLanguage.ta => l10n.language_tamil,
      AppLanguage.en => l10n.language_english,
    };

/// Choose a language: three buttons, each written in its own script (L2).
///
/// On first open the app starts here; the choice is saved and the patient
/// goes on to sign in. From the [LanguageButton] on any other screen it opens
/// over that screen, and the choice goes back to it (L3). Either way the
/// choice is saved through the app's `LanguageStore`, so the next launch
/// opens in it.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  /// The buttons, top to bottom.
  static const order = [AppLanguage.si, AppLanguage.ta, AppLanguage.en];

  /// Where first open goes once a language is chosen: the account comes
  /// before anything else in M1 (UX principle 7).
  static const next = Routes.signIn;

  /// The heading's lines: one per language whose [title] is translated, then
  /// English. A Sinhala or Tamil title that is still an English copy is left
  /// out rather than shown twice.
  static List<(AppLanguage, String)> headings(
    String Function(AppLanguage) title,
  ) {
    final english = title(AppLanguage.en);
    return [
      for (final language in order)
        if (language == AppLanguage.en || title(language) != english)
          (language, title(language)),
    ];
  }

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  /// Set by the first tap, so a second tap while it saves does nothing.
  bool _chosen = false;

  Future<void> _choose(AppLanguage language) async {
    if (_chosen) return;
    _chosen = true;
    final router = GoRouter.of(context);
    final route = ModalRoute.of(context);
    final languages = AppLanguageScope.of(context);
    try {
      await languages.choose(language);
    } catch (error, stack) {
      // The language applies anyway. The next launch opens in the last
      // language that was saved, or asks again if none was. The patient is
      // never stuck on this screen.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'suwa_maga',
          context: ErrorDescription('while saving the chosen language'),
        ),
      );
    }
    // The patient went back while it saved: this screen is gone or going,
    // and navigating now would leave the screen underneath. The language has
    // applied already.
    if (!mounted || !(route?.isCurrent ?? true)) return;
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(LanguageScreen.next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = AppLanguageScope.of(context).value;
    // Opened from the language button, over another screen; otherwise this
    // is first open, and no language has been chosen yet.
    final changing = GoRouter.of(context).canPop();
    final heading = Theme.of(context).textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w600);
    return OnLanguageScreen(
      child: AppShell(
        title: l10n.common_app_name,
        // Full width on first open, as on home; a pill when changing.
        callButton: changing ? CallButtonStyle.pill : CallButtonStyle.full,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          children: [
            Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (language, text) in LanguageScreen.headings(
                    (l) =>
                        lookupAppLocalizations(Locale(l.code)).language_title,
                  ))
                    Text(
                      text,
                      locale: Locale(language.code),
                      style: heading?.copyWith(
                        fontFamily: scriptFont(language),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            for (final language in LanguageScreen.order)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _LanguageOption(
                  name: languageName(l10n, language),
                  language: language,
                  selected: changing && language == current,
                  onPressed: () => _choose(language),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One language's button, its name in its own script and bundled font. The
/// current language is marked when changing.
class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.name,
    required this.language,
    required this.selected,
    required this.onPressed,
  });

  final String name;
  final AppLanguage language;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        alignment: AlignmentDirectional.centerStart,
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.ink,
        side: selected
            ? const BorderSide(color: AppColors.primary, width: 2)
            : const BorderSide(color: AppColors.border),
      ),
      onPressed: onPressed,
      // Inside the button, so a screen reader hears it as the button's state.
      child: Semantics(
        selected: selected,
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                locale: Locale(language.code),
                style: TextStyle(
                  fontFamily: scriptFont(language),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (selected) const Icon(Icons.check, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
