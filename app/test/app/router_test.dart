import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/placeholder_screen.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/shell.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/features/tips/tips_screen.dart';

import '../fakes/fakes.dart';

void main() {
  for (final route in Routes.all) {
    testWidgets('$route shows a screen with the 1990 and language buttons', (
      tester,
    ) async {
      await tester.pumpWidget(SuwaMagaApp(initialLocation: route));
      await tester.pumpAndSettle();

      // Placeholders and built screens alike sit in the shell.
      expect(find.byType(AppShell), findsOneWidget);

      // E1: 1990 on every screen; Q7: at least 48dp.
      final call = find.byType(Call1990Button);
      expect(call, findsOneWidget);
      final callSize = tester.getSize(call);
      expect(callSize.width, greaterThanOrEqualTo(minTapTarget));
      expect(callSize.height, greaterThanOrEqualTo(minTapTarget));

      // L3: the language can be changed from any screen.
      final language = find.byType(LanguageButton);
      expect(language, findsOneWidget);
      expect(
        tester.getSize(language).height,
        greaterThanOrEqualTo(minTapTarget),
      );
    });
  }

  testWidgets('home and emergency show the full-width 1990 button', (
    tester,
  ) async {
    for (final route in [Routes.home, Routes.emergency]) {
      await tester.pumpWidget(
        SuwaMagaApp(key: ValueKey(route), initialLocation: route),
      );
      await tester.pumpAndSettle();

      expect(find.text('Call 1990 now'), findsOneWidget, reason: route);
    }
  });

  testWidgets('placeholder links navigate', (tester) async {
    await tester.pumpWidget(const SuwaMagaApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Health tips'));
    await tester.pumpAndSettle();

    expect(find.byType(TipsScreen), findsOneWidget);
  });

  testWidgets('choosing a language relocalises the app and saves it (L3)', (
    tester,
  ) async {
    final store = InMemoryLanguageStore(AppLanguage.en);
    await tester.pumpWidget(await SuwaMagaApp.load(languageStore: store));
    await tester.pumpAndSettle();

    Element screen() => tester.element(find.byType(PlaceholderScreen));
    expect(Localizations.localeOf(screen()), const Locale('en'));
    expect(find.text('EN'), findsOneWidget);

    for (final lang in [AppLanguage.si, AppLanguage.ta]) {
      await AppLanguageScope.of(screen()).choose(lang);
      await tester.pumpAndSettle();

      expect(Localizations.localeOf(screen()), Locale(lang.code));
      expect(find.text(lang.code.toUpperCase()), findsOneWidget);
      expect(store.language, lang);
    }
  });

  testWidgets('first open goes to the language screen (L2)', (tester) async {
    await tester.pumpWidget(
      await SuwaMagaApp.load(languageStore: InMemoryLanguageStore()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LanguageScreen), findsOneWidget);
  });

  testWidgets('a saved language opens home in that language', (tester) async {
    final store = InMemoryLanguageStore(AppLanguage.ta);
    await tester.pumpWidget(await SuwaMagaApp.load(languageStore: store));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      Localizations.localeOf(tester.element(find.byType(HomeScreen))),
      const Locale('ta'),
    );
  });

  testWidgets('the theme falls back to the bundled script fonts', (
    tester,
  ) async {
    await tester.pumpWidget(const SuwaMagaApp());
    await tester.pumpAndSettle();

    final theme = Theme.of(tester.element(find.byType(PlaceholderScreen)));
    expect(
      theme.textTheme.bodyMedium!.fontFamilyFallback,
      containsAll(scriptFonts),
    );
  });
}
