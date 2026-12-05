import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/contracts/contracts.dart';
import '../l10n/gen/app_localizations.dart';
import 'language_scope.dart';
import 'router.dart';
import 'routes.dart';
import 'theme.dart';

class SuwaMagaApp extends StatefulWidget {
  const SuwaMagaApp({
    super.key,
    this.initialLocation = Routes.home,
    this.initialLanguage = AppLanguage.en,
    this.languageStore,
  });

  /// Reads the saved language before the first frame. Until one has been
  /// chosen, the app opens on the language screen (L2).
  static Future<SuwaMagaApp> load({
    required LanguageStore languageStore,
  }) async {
    final saved = await languageStore.load();
    return SuwaMagaApp(
      languageStore: languageStore,
      initialLanguage: saved ?? AppLanguage.en,
      initialLocation: saved == null ? Routes.language : Routes.home,
    );
  }

  final String initialLocation;
  final AppLanguage initialLanguage;

  /// Where a language change is saved (L3); none in widget tests.
  final LanguageStore? languageStore;

  @override
  State<SuwaMagaApp> createState() => _SuwaMagaAppState();
}

class _SuwaMagaAppState extends State<SuwaMagaApp> {
  late final GoRouter _router = createRouter(
    initialLocation: widget.initialLocation,
  );
  late final AppLanguageController _language = AppLanguageController(
    initial: widget.initialLanguage,
    store: widget.languageStore,
  );

  @override
  void dispose() {
    _router.dispose();
    _language.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppLanguageScope(
      controller: _language,
      child: ValueListenableBuilder(
        valueListenable: _language,
        builder: (context, language, _) => MaterialApp.router(
          onGenerateTitle: (context) =>
              AppLocalizations.of(context).common_app_name,
          theme: buildTheme(),
          locale: Locale(language.code),
          // Not AppLocalizations.localizationsDelegates: its Material and
          // Cupertino delegates come from flutter_localizations, which
          // material_ui no longer reads, so si and ta would have none.
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: _router,
        ),
      ),
    );
  }
}
