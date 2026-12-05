import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import 'language_scope.dart';
import 'router.dart';
import 'routes.dart';
import 'theme.dart';

class SuwaMagaApp extends StatefulWidget {
  const SuwaMagaApp({
    super.key,
    this.initialLocation = Routes.home,
    this.languageController,
  });

  final String initialLocation;

  /// Injected by tests; the app makes its own otherwise.
  final AppLanguageController? languageController;

  @override
  State<SuwaMagaApp> createState() => _SuwaMagaAppState();
}

class _SuwaMagaAppState extends State<SuwaMagaApp> {
  late final GoRouter _router = createRouter(
    initialLocation: widget.initialLocation,
  );
  late final AppLanguageController _language =
      widget.languageController ?? AppLanguageController();

  @override
  void dispose() {
    _router.dispose();
    if (widget.languageController == null) _language.dispose();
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
