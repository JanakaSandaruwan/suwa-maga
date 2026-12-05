import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/language/language_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';

final english = lookupAppLocalizations(const Locale('en'));

/// [language]'s name as its button shows it.
String nameOf(AppLanguage language) => languageName(english, language);

/// [language]'s button on the language screen.
Finder option(AppLanguage language) => find.ancestor(
  of: find.text(nameOf(language)),
  matching: find.byType(OutlinedButton),
);

/// The app language as [screen] sees it.
Locale localeOf(WidgetTester tester, Type screen) =>
    Localizations.localeOf(tester.element(find.byType(screen)));

/// On the language screen, the app bar's language pill is there (the shell
/// puts it on every screen) but not drawn, not tappable and opens nothing.
void expectPillHidden(WidgetTester tester) {
  final pill = find.byType(LanguageButton);
  expect(pill, findsOneWidget);
  final visibility = find.descendant(
    of: pill,
    matching: find.byType(Visibility),
  );
  expect(tester.widget<Visibility>(visibility.first).visible, isFalse);
  expect(pill.hitTestable(), findsNothing);
  final button = find.descendant(
    of: pill,
    matching: find.byType(OutlinedButton),
  );
  expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
}

/// Starts the app as `main.dart` does, reading the language from [store]
/// first. Whatever was pumped before is thrown away, as on a relaunch.
Future<void> launch(WidgetTester tester, LanguageStore store) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(await SuwaMagaApp.load(languageStore: store));
  await tester.pumpAndSettle();
}

/// A store whose saves wait for [gate], and which records each one.
class GatedLanguageStore extends InMemoryLanguageStore {
  GatedLanguageStore([super.language]);

  final gate = Completer<void>();
  final List<AppLanguage> saves = [];

  @override
  Future<void> save(AppLanguage language) async {
    saves.add(language);
    await gate.future;
    await super.save(language);
  }
}

/// A store that cannot save, as a full or broken disk would.
class BrokenLanguageStore implements LanguageStore {
  @override
  Future<AppLanguage?> load() async => null;

  @override
  Future<void> save(AppLanguage language) async =>
      throw StateError('cannot save');
}
