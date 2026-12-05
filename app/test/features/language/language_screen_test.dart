import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/features/onboarding/sign_in_screen.dart';

import '../../fakes/fakes.dart';
import 'language_test_support.dart';

void main() {
  const si = AppLanguage.si, ta = AppLanguage.ta, en = AppLanguage.en;

  /// The style [language]'s name is drawn with.
  TextStyle nameStyle(WidgetTester tester, AppLanguage language) => tester
      .widget<RichText>(
        find.descendant(
          of: find.text(nameOf(language)),
          matching: find.byType(RichText),
        ),
      )
      .text
      .style!;

  testWidgets('first open shows three buttons, each written in its own '
      'script (L2)', (tester) async {
    await launch(tester, InMemoryLanguageStore());

    expect(find.byType(LanguageScreen), findsOneWidget);
    // Sinhala, Tamil and Latin letters only, not one language for all three.
    expect(nameOf(si).runes, everyElement(inInclusiveRange(0x0D80, 0x0DFF)));
    expect(nameOf(ta).runes, everyElement(inInclusiveRange(0x0B80, 0x0BFF)));
    expect(nameOf(en), matches(RegExp(r'^[A-Za-z]+$')));

    for (final language in AppLanguage.values) {
      expect(option(language), findsOneWidget, reason: language.name);
      expect(
        tester.getSize(option(language)).height,
        greaterThanOrEqualTo(minTapTarget),
        reason: 'Q7',
      );
    }
    final tops = [
      for (final language in LanguageScreen.order)
        tester.getTopLeft(option(language)).dy,
    ];
    expect(LanguageScreen.order, [si, ta, en]);
    expect(tops, [...tops]..sort(), reason: 'top to bottom in that order');

    // Nothing has been chosen yet, so nothing is marked.
    expect(find.byIcon(Icons.check), findsNothing);
    // E1: the full-width 1990 button comes before any choice.
    expect(find.text(english.common_call_1990_now), findsOneWidget);
    expect(find.text(english.language_title), findsOneWidget);
  });

  testWidgets('the Sinhala and Tamil names render in the bundled Noto fonts, '
      'whatever the app language', (tester) async {
    await launch(tester, InMemoryLanguageStore());

    expect(Localizations.localeOf(tester.element(option(si))), Locale(en.code));
    expect(nameStyle(tester, si).fontFamily, 'NotoSansSinhala');
    expect(nameStyle(tester, ta).fontFamily, 'NotoSansTamil');
    for (final language in AppLanguage.values) {
      expect(
        nameStyle(tester, language).fontFamilyFallback,
        containsAll(scriptFonts),
        reason: language.name,
      );
    }
    expect(scriptFonts, containsAll([scriptFont(si), scriptFont(ta)]));
    expect(scriptFont(en), isNull);
  });

  for (final language in AppLanguage.values) {
    testWidgets('choosing ${language.name} on first open saves it and goes on '
        'to sign in; the next launch opens home in it (L2, L3)', (
      tester,
    ) async {
      final store = InMemoryLanguageStore();
      await launch(tester, store);

      await tester.tap(option(language));
      await tester.pumpAndSettle();

      expect(store.language, language);
      expect(find.byType(LanguageScreen), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(localeOf(tester, SignInScreen), Locale(language.code));

      await launch(tester, store);

      expect(find.byType(LanguageScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(localeOf(tester, HomeScreen), Locale(language.code));
      expect(find.text(language.code.toUpperCase()), findsOneWidget);
    });
  }

  testWidgets('if the choice cannot be saved, it still applies and the '
      'patient moves on', (tester) async {
    await launch(tester, BrokenLanguageStore());

    await tester.tap(option(ta));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isA<StateError>(), reason: 'reported');
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(localeOf(tester, SignInScreen), Locale(ta.code));
  });

  testWidgets('its own language button is disabled, so it cannot open a '
      'second language screen', (tester) async {
    await launch(tester, InMemoryLanguageStore());

    final button = find.descendant(
      of: find.byType(LanguageButton),
      matching: find.byType(OutlinedButton),
    );
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
  });

  group('the heading', () {
    List<(AppLanguage, String)> headings(Map<AppLanguage, String> titles) =>
        LanguageScreen.headings((language) => titles[language]!);

    test('is shown once while Sinhala and Tamil are English copies', () {
      expect(headings({si: 'Choose', ta: 'Choose', en: 'Choose'}), [
        (en, 'Choose'),
      ]);
    });

    test('adds each translation, in the buttons\' order', () {
      expect(headings({si: 'S', ta: 'Choose', en: 'Choose'}), [
        (si, 'S'),
        (en, 'Choose'),
      ]);
      expect(headings({si: 'S', ta: 'T', en: 'Choose'}), [
        (si, 'S'),
        (ta, 'T'),
        (en, 'Choose'),
      ]);
    });
  });
}
