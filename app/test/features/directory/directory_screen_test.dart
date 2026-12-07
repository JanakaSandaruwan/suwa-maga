import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/placeholder_screen.dart';
import 'package:suwa_maga/core/content/content_loader.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/directory/directory_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/tips/tips_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import 'harness.dart';

Facility facility(
  String id, {
  bool synthetic = false,
  bool free = true,
  String? mapsUrl,
  LocalizedText Function(String en) text = sample,
}) => Facility(
  id: id,
  district: 'anuradhapura',
  name: text('Name $id'),
  serviceTypes: const ['opd'],
  clinicDays: text('Days $id'),
  hours: text('Hours $id'),
  services: text('Services $id'),
  bring: text('Bring $id'),
  free: free,
  mapsUrl: mapsUrl,
  lastUpdated: DateTime(2026, 11, 20),
  synthetic: synthetic,
);

/// The card of the row [id].
Finder row(String id) => find.byKey(ValueKey(id));

Finder inRow(String id, Finder finder) =>
    find.descendant(of: row(id), matching: finder);

const syntheticLabel = 'Example listing: these details are not real';

void main() {
  testWidgets('each row shows its clinic days, hours, services, what to '
      'bring and whether it is free (F1)', (tester) async {
    await pumpScreen(
      tester,
      DirectoryScreen(
        content: sampleWith(
          directory: [facility('a'), facility('b', free: false)],
        ),
      ),
    );

    expect(find.text('Hospitals and clinics'), findsOneWidget);
    for (final id in ['a', 'b']) {
      for (final (label, value) in [
        ('Clinic days', 'Days $id'),
        ('Hours', 'Hours $id'),
        ('Services', 'Services $id'),
        ('What to bring', 'Bring $id'),
      ]) {
        expect(inRow(id, find.text(label)), findsOneWidget, reason: id);
        expect(inRow(id, find.text(value)), findsOneWidget, reason: id);
      }
      expect(inRow(id, find.text('Name $id')), findsOneWidget);
    }
    expect(inRow('a', find.text('Free')), findsOneWidget);
    expect(inRow('a', find.text('You may have to pay')), findsNothing);
    expect(inRow('b', find.text('You may have to pay')), findsOneWidget);
    expect(inRow('b', find.text('Free')), findsNothing);
  });

  testWidgets('the fixture rows show, with their details from the bundle '
      '(D5)', (tester) async {
    await pumpScreen(tester, DirectoryScreen(content: sampleContent()));

    expect(find.text('Sample Hospital OPD'), findsOneWidget);
    expect(find.text('Sample Hospital ETU'), findsOneWidget);
    expect(inRow('sample_opd', find.text('8am to 4pm')), findsOneWidget);
    expect(inRow('sample_etu', find.text('24 hours')), findsOneWidget);
    expect(find.text('Sample things to bring'), findsNWidgets(2));
  });

  testWidgets('every row shows its last-updated date (F2)', (tester) async {
    await pumpScreen(tester, DirectoryScreen(content: sampleContent()));

    for (final id in ['sample_opd', 'sample_etu']) {
      expect(
        inRow(id, find.text('Last updated Dec 1, 2026')),
        findsOneWidget,
        reason: id,
      );
    }
  });

  testWidgets('a synthetic row carries a visible label; a real one does not '
      '(F3)', (tester) async {
    await pumpScreen(
      tester,
      DirectoryScreen(
        content: sampleWith(
          directory: [facility('made_up', synthetic: true), facility('real')],
        ),
      ),
    );

    expect(inRow('made_up', find.text(syntheticLabel)), findsOneWidget);
    expect(inRow('real', find.text(syntheticLabel)), findsNothing);
    // With an icon, not colour alone (Q8), right under the name.
    expect(inRow('made_up', find.byIcon(Icons.info_outline)), findsOneWidget);
    final label = tester.getTopLeft(find.text(syntheticLabel)).dy;
    expect(label, greaterThan(tester.getTopLeft(find.text('Name made_up')).dy));
    expect(label, lessThan(tester.getTopLeft(find.text('Days made_up')).dy));
  });

  testWidgets('the fixture\'s synthetic rows are both labelled (F3)', (
    tester,
  ) async {
    await pumpScreen(tester, DirectoryScreen(content: sampleContent()));

    expect(inRow('sample_opd', find.text(syntheticLabel)), findsOneWidget);
    expect(inRow('sample_etu', find.text(syntheticLabel)), findsOneWidget);
  });

  testWidgets('a row with a maps_url opens it in a maps app', (tester) async {
    final opener = FakeUrlOpener();
    await pumpScreen(
      tester,
      DirectoryScreen(content: sampleContent()),
      opener: opener,
    );

    final link = inRow('sample_opd', find.text('Open in maps'));
    expect(link, findsOneWidget);
    await tester.tap(link);
    await tester.pump();

    expect(opener.opened, [Uri.parse('https://maps.example.invalid/sample')]);
    expect(find.text('Could not open the map on this phone.'), findsNothing);
  });

  testWidgets('a row without a maps_url shows no link', (tester) async {
    await pumpScreen(tester, DirectoryScreen(content: sampleContent()));

    expect(inRow('sample_etu', find.text('Open in maps')), findsNothing);
    expect(inRow('sample_etu', find.byType(TextButton)), findsNothing);
  });

  testWidgets('a maps_url that is not an https link shows no link', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      DirectoryScreen(
        content: sampleWith(
          directory: [
            facility('plain', mapsUrl: 'http://maps.example.invalid/a'),
            facility('script', mapsUrl: 'javascript:alert(1)'),
            facility('phone', mapsUrl: 'tel:1990'),
            facility('blank', mapsUrl: 'https://'),
          ],
        ),
      ),
    );

    expect(find.text('Open in maps'), findsNothing);
  });

  testWidgets('when no app opens the map, the patient is told', (tester) async {
    final opener = FakeUrlOpener(result: false);
    await pumpScreen(
      tester,
      DirectoryScreen(content: sampleContent()),
      opener: opener,
    );

    await tester.tap(find.text('Open in maps'));
    await tester.pumpAndSettle();

    expect(opener.opened, hasLength(1));
    expect(find.text('Could not open the map on this phone.'), findsOneWidget);
  });

  testWidgets('rows stay in file order', (tester) async {
    final ids = ['zeta', 'alpha', 'mid', 'beta'];
    await pumpScreen(
      tester,
      DirectoryScreen(
        content: sampleWith(directory: [for (final id in ids) facility(id)]),
      ),
      size: const Size(390, 3000),
    );

    final tops = [for (final id in ids) tester.getTopLeft(row(id)).dy];
    expect(tops, [...tops]..sort());
    expect(tops.toSet(), hasLength(ids.length));
  });

  testWidgets('every row word is the bundle\'s, in the chosen language', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      DirectoryScreen(content: sampleContent()),
      language: AppLanguage.si,
    );

    expect(find.text('[si] Sample Hospital OPD'), findsOneWidget);
    expect(find.text('[si] 8am to 4pm'), findsOneWidget);
    expect(find.text('Sample Hospital OPD'), findsNothing);
  });

  testWidgets('the full-width 1990 button is on the screen and dials (E1)', (
    tester,
  ) async {
    final opener = FakeUrlOpener();
    await pumpScreen(
      tester,
      DirectoryScreen(content: sampleContent()),
      opener: opener,
    );

    expect(find.byType(Call1990Button), findsOneWidget);
    expect(find.text('Call 1990 now'), findsOneWidget);
    expect(tester.getSize(find.byType(Call1990Button)).width, 390 - 32);

    await tester.tap(find.text('Call 1990 now'));
    await tester.pump();

    expect(opener.opened, [Call1990Button.number]);
  });

  testWidgets('reads the bundle shipped in the app, with no network (Q3)', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const DirectoryScreen(),
      assets: FakeAssets({ContentLoader.assetPath: sampleContentJson()}),
    );

    expect(find.text('Sample Hospital OPD'), findsOneWidget);
    expect(find.text('Sample Hospital ETU'), findsOneWidget);
  });

  testWidgets('with no bundle in the app, the placeholder, the 1990 button '
      'and the way home show', (tester) async {
    await pumpScreen(tester, const DirectoryScreen(), assets: FakeAssets({}));

    expect(tester.takeException(), isNull);
    expect(find.byType(PlaceholderScreen), findsOneWidget);
    expect(find.text('Call 1990 now'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('stub /'), findsOneWidget);
  });

  testWidgets('the bundle in the app is read once, then kept for both '
      'screens', (tester) async {
    final assets = FakeAssets({ContentLoader.assetPath: sampleContentJson()});
    await pumpScreen(tester, const DirectoryScreen(), assets: assets);
    expect(find.text('Sample Hospital OPD'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, const TipsScreen(), assets: assets);
    expect(find.text('Sample tip'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, const DirectoryScreen(), assets: assets);
    expect(find.text('Sample Hospital OPD'), findsOneWidget);

    expect(assets.reads, 1);
  });

  testWidgets('a missing bundle is not read again', (tester) async {
    final assets = FakeAssets({});
    await pumpScreen(tester, const DirectoryScreen(), assets: assets);
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, const DirectoryScreen(), assets: assets);

    expect(find.byType(PlaceholderScreen), findsOneWidget);
    expect(assets.reads, 1);
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpScreen(tester, DirectoryScreen(content: sampleContent()));

    expectTapTargets(tester);
  });

  group('layout (Q5)', () {
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets('${language.name} at 360x640, text at ${textScale}x, '
            'wraps and scrolls rather than overflows', (tester) async {
          await pumpScreen(
            tester,
            DirectoryScreen(
              content: sampleWith(
                directory: [
                  facility(
                    'first',
                    synthetic: true,
                    mapsUrl: 'https://maps.example.invalid/first',
                    text: long,
                  ),
                  facility('last', free: false, text: long),
                ],
              ),
            ),
            language: language,
            size: phone,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);

          // The app's own strings, in the language under test.
          final strings = lookupAppLocalizations(Locale(language.code));
          final prefix = '[${language.code}]';
          expect(find.textContaining('$prefix Name first'), findsOneWidget);
          expect(find.text(strings.directory_synthetic), findsOneWidget);

          await scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('$prefix Bring last'), findsOneWidget);
          expect(find.text(strings.directory_not_free), findsOneWidget);
          // The date is written the local way, as the lookup writes it.
          expect(
            find.textContaining(
              strings.directory_last_updated(DateTime(2026, 11, 20)),
            ),
            findsNWidgets(2),
          );
          expect(find.text(strings.common_call_1990_now), findsOneWidget);
          expectTapTargets(tester);
        });
      }
    }
  });
}
