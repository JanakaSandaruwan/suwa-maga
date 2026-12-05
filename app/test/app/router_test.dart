import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/placeholder_screen.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/language/language_button.dart';

void main() {
  for (final route in Routes.all) {
    testWidgets('$route shows a screen with the 1990 and language buttons', (
      tester,
    ) async {
      await tester.pumpWidget(SuwaMagaApp(initialLocation: route));
      await tester.pumpAndSettle();

      expect(find.byType(PlaceholderScreen), findsOneWidget);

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

    expect(find.text('Placeholder · built in T16'), findsOneWidget);
  });

  testWidgets('setting the language relocalises the app (L3)', (tester) async {
    final language = AppLanguageController();
    addTearDown(language.dispose);
    await tester.pumpWidget(SuwaMagaApp(languageController: language));
    await tester.pumpAndSettle();

    Locale locale() =>
        Localizations.localeOf(tester.element(find.byType(PlaceholderScreen)));
    expect(locale(), const Locale('en'));
    expect(find.text('EN'), findsOneWidget);

    for (final lang in [AppLanguage.si, AppLanguage.ta]) {
      language.value = lang;
      await tester.pumpAndSettle();

      expect(locale(), Locale(lang.code));
      expect(find.text(lang.code.toUpperCase()), findsOneWidget);
    }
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
