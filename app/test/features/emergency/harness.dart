import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

/// Records what a screen hands to another app. It never dials or opens
/// anything: every test of the cards and the 1990 button goes through one.
class FakeUrlOpener implements UrlOpener {
  FakeUrlOpener({this.result = true, this.error});

  /// What [open] answers: whether another app took the URL.
  final bool result;

  /// Thrown by [open] when set, as a missing dialler would.
  final Object? error;

  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    if (error case final error?) throw error;
    return result;
  }
}

/// Sample reviewed text: English, with the language marked in si and ta.
LocalizedText text(String en) =>
    LocalizedText(en: en, si: '[si] $en', ta: '[ta] $en');

Facility facility(
  String id, {
  List<String> services = const ['opd'],
  bool synthetic = false,
  bool free = true,
  String? mapsUrl,
}) => Facility(
  id: id,
  district: 'anuradhapura',
  name: text('Name $id'),
  serviceTypes: services,
  clinicDays: text('Every day'),
  hours: text('8am to 4pm'),
  services: text('Services $id'),
  bring: text('Bring $id'),
  free: free,
  mapsUrl: mapsUrl,
  lastUpdated: DateTime(2026, 12, 1),
  synthetic: synthetic,
);

/// Shows [screen] with the app's theme and strings in [language], a fake
/// opener, and stand-ins for the screens the cards link to. The surface is
/// tall enough for a whole card to lay out on screen.
Future<GoRouter> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  AppLanguage language = AppLanguage.en,
  UrlOpener? opener,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (_, _) => screen),
      for (final route in [Routes.home, Routes.directory, Routes.language])
        GoRoute(
          path: route,
          builder: (_, _) => Scaffold(body: Text('stub $route')),
        ),
    ],
  );
  addTearDown(router.dispose);
  final languages = AppLanguageController(initial: language);
  addTearDown(languages.dispose);

  await tester.pumpWidget(
    AppLanguageScope(
      controller: languages,
      child: UrlOpenerScope(
        opener: opener ?? FakeUrlOpener(),
        child: MaterialApp.router(
          theme: buildTheme(),
          locale: Locale(language.code),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return router;
}

/// The top of [finder] on screen, to check reading order.
double top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;
