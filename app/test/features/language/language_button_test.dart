import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/language/language_screen.dart';

import '../../fakes/fakes.dart';
import 'language_test_support.dart';

void main() {
  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageScreen), findsOneWidget);
  }

  for (final route in Routes.all.where((r) => r != Routes.language)) {
    testWidgets('on $route the button changes the language and comes back '
        '(L3)', (tester) async {
      final store = InMemoryLanguageStore(AppLanguage.en);
      await tester.pumpWidget(
        SuwaMagaApp(initialLocation: route, languageStore: store),
      );
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(LanguageButton)));
      expect(find.text('EN'), findsOneWidget);

      await openPicker(tester);

      // The current language is marked, and only that one.
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        find.descendant(
          of: option(AppLanguage.en),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(option(AppLanguage.en)),
        isSemantics(isSelected: true),
      );

      await tester.tap(option(AppLanguage.si));
      await tester.pumpAndSettle();

      expect(find.byType(LanguageScreen), findsNothing);
      expect(router.state.matchedLocation, route);
      expect(store.language, AppLanguage.si);
      expect(
        Localizations.localeOf(tester.element(find.byType(LanguageButton))),
        Locale(AppLanguage.si.code),
      );
      expect(find.text('SI'), findsOneWidget);
    });
  }

  testWidgets('a change is saved, and the next launch opens in it (L3)', (
    tester,
  ) async {
    final store = InMemoryLanguageStore(AppLanguage.en);
    await launch(tester, store);
    expect(find.byType(HomeScreen), findsOneWidget);

    await openPicker(tester);
    // Mid-flow the 1990 button is the pill, and still there (E1).
    expect(find.byType(Call1990Button), findsOneWidget);
    expect(find.text(english.common_call_1990_now), findsNothing);

    await tester.tap(option(AppLanguage.ta));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await launch(tester, store);

    expect(find.byType(LanguageScreen), findsNothing);
    expect(localeOf(tester, HomeScreen), Locale(AppLanguage.ta.code));
    expect(find.text('TA'), findsOneWidget);
  });

  testWidgets('on the language screen the button is hidden, so only one '
      'language screen opens', (tester) async {
    await launch(tester, InMemoryLanguageStore(AppLanguage.en));
    await openPicker(tester);

    expectPillHidden(tester);
    expect(find.byType(Call1990Button).hitTestable(), findsOneWidget);

    // One choice is enough to get back.
    await tester.tap(option(AppLanguage.si));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  for (final route in [Routes.home, Routes.question, Routes.tips]) {
    for (final when in ['during', 'after']) {
      testWidgets('going back while the choice saves stays on $route ($when '
          'the back animation)', (tester) async {
        final store = GatedLanguageStore(AppLanguage.en);
        await tester.pumpWidget(
          SuwaMagaApp(initialLocation: route, languageStore: store),
        );
        await tester.pumpAndSettle();
        final router = GoRouter.of(tester.element(find.byType(LanguageButton)));
        await openPicker(tester);

        await tester.tap(option(AppLanguage.ta));
        await tester.pump();
        await tester.binding.handlePopRoute();
        if (when == 'during') {
          await tester.pump(const Duration(milliseconds: 50));
        } else {
          await tester.pumpAndSettle();
        }
        store.gate.complete();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(LanguageScreen), findsNothing);
        expect(router.state.matchedLocation, route);
        // The tap applied the language before the patient went back.
        expect(store.language, AppLanguage.ta);
        expect(
          Localizations.localeOf(tester.element(find.byType(LanguageButton))),
          Locale(AppLanguage.ta.code),
        );
      });
    }
  }

  testWidgets('a second tap while the first choice is saving does nothing', (
    tester,
  ) async {
    final store = GatedLanguageStore(AppLanguage.en);
    await launch(tester, store);
    await openPicker(tester);

    await tester.tap(option(AppLanguage.si));
    await tester.pump();
    await tester.tap(option(AppLanguage.ta));
    await tester.pump();
    store.gate.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(store.saves, [AppLanguage.si]);
    expect(store.language, AppLanguage.si);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(localeOf(tester, HomeScreen), Locale(AppLanguage.si.code));
  });
}
