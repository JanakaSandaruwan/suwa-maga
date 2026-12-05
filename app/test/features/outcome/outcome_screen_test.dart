import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/outcome/urgency_banner.dart';

import '../emergency/harness.dart';
import 'cards.dart';

void main() {
  testWidgets('reads in order: urgency, where to go, what to bring, the '
      'likely test, warning signs (D2), then the notes: the prototype notice '
      '(D10) and the AI disclosure', (tester) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard()));

    final inOrder = [
      'Get seen today',
      'WHERE TO GO',
      'Name opd_1',
      'BRING',
      'Bring opd_1',
      'THE DOCTOR WILL LIKELY ASK FOR',
      'A full blood count',
      'Go to the emergency unit now if',
      'Your gums start bleeding',
      'You feel drowsy',
      'Show this to the doctor',
      'Back to the first screen',
      prototypeNotice,
      disclosure,
    ];
    final tops = [for (final t in inOrder) top(tester, find.text(t))];
    expect(tops, [...tops]..sort(), reason: inOrder.join(' < '));
  });

  testWidgets('the outcome and not-covered cards end with a way home (D1)', (
    tester,
  ) async {
    for (final card in [outcomeCard(), outcomeCard(notCovered: true)]) {
      await pumpScreen(tester, OutcomeScreen(card: card));

      await tester.tap(find.text('Back to the first screen'));
      await tester.pumpAndSettle();

      expect(find.byType(OutcomeScreen), findsNothing);
      expect(find.text('stub ${Routes.home}'), findsOneWidget);
    }
  });

  testWidgets('an emergency-band card has the full-width 1990 bar; other '
      'bands have the pill (E1)', (tester) async {
    for (final band in UrgencyBand.values) {
      final opener = FakeUrlOpener();
      await pumpScreen(
        tester,
        OutcomeScreen(card: outcomeCard(band: band)),
        opener: opener,
      );

      final full = band == UrgencyBand.emergency;
      expect(find.byType(Call1990Button), findsOneWidget, reason: band.name);
      expect(
        tester.widget<Call1990Button>(find.byType(Call1990Button)).compact,
        !full,
        reason: band.name,
      );
      expect(
        find.text('Call 1990 now'),
        full ? findsOneWidget : findsNothing,
        reason: band.name,
      );

      await tester.tap(find.byType(Call1990Button));
      expect(opener.opened, [Uri.parse('tel:1990')], reason: band.name);
    }
  });

  testWidgets('each band has its own word and its own shape (Q8)', (
    tester,
  ) async {
    final words = <String>{};
    final shapes = <IconData>{};
    for (final band in UrgencyBand.values) {
      await pumpScreen(tester, OutcomeScreen(card: outcomeCard(band: band)));

      final banner = find.byType(UrgencyBanner);
      final title = tester
          .widgetList<Text>(
            find.descendant(of: banner, matching: find.byType(Text)),
          )
          .first
          .data!;
      final icon = tester
          .widget<Icon>(
            find.descendant(of: banner, matching: find.byType(Icon)),
          )
          .icon!;
      expect(icon, UrgencyBanner.icon(band), reason: band.name);
      words.add(title);
      shapes.add(icon);
    }

    expect(words, {
      'Go to the emergency unit now',
      'Get seen today',
      'See a doctor soon',
      'Watch it at home for now',
    });
    expect(shapes, hasLength(UrgencyBand.values.length));
  });

  testWidgets('the self-care line is cautious, never absolute (#44)', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(band: UrgencyBand.selfCare)),
    );

    expect(
      find.text(
        'You can watch this at home for now. See a doctor if it gets worse, '
        'does not get better, or you are worried.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(RegExp('not need a doctor', caseSensitive: false)),
      findsNothing,
    );
  });

  testWidgets('names the service and shows the first directory row with its '
      'date and synthetic label (D4, D5, F2, F3)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(
        card: outcomeCard(
          facilities: [
            facility(
              'opd_1',
              synthetic: true,
              mapsUrl: 'https://maps.example.invalid/opd_1',
            ),
            facility('opd_2'),
          ],
        ),
      ),
    );

    expect(find.text('Outpatient department (OPD)'), findsOneWidget);
    expect(find.text('Name opd_1'), findsOneWidget);
    expect(find.text('Every day · 8am to 4pm · Free'), findsOneWidget);
    expect(
      find.text('Example listing: these details are not real'),
      findsOneWidget,
    );
    expect(find.text('Updated Dec 1, 2026'), findsOneWidget);
    expect(find.text('Open in maps'), findsOneWidget);
    expect(find.text('Name opd_2'), findsNothing);

    await tester.tap(find.text('See other places'));
    await tester.pumpAndSettle();
    expect(find.text('stub ${Routes.directory}'), findsOneWidget);
  });

  testWidgets('a real row has no synthetic label; a paid one says so', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      OutcomeScreen(
        card: outcomeCard(facilities: [facility('p', free: false)]),
      ),
    );

    expect(
      find.text('Example listing: these details are not real'),
      findsNothing,
    );
    expect(
      find.text('Every day · 8am to 4pm · You may have to pay'),
      findsOneWidget,
    );
    expect(find.text('Open in maps'), findsNothing);
    expect(find.text('See other places'), findsNothing);
  });

  testWidgets('with no directory row it still says where to go (D1)', (
    tester,
  ) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard(facilities: [])));

    expect(find.text('Outpatient department (OPD)'), findsOneWidget);
    expect(find.text('BRING'), findsNothing);
    expect(find.text('Go to the emergency unit now if'), findsOneWidget);
  });

  testWidgets('names the emergency unit, and any other service generically', (
    tester,
  ) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard(service: 'etu')));
    expect(find.text('Emergency treatment unit (ETU)'), findsOneWidget);

    await pumpScreen(tester, OutcomeScreen(card: outcomeCard(service: 'xyz')));
    expect(find.text('A hospital or clinic near you'), findsOneWidget);
    expect(find.textContaining('xyz'), findsNothing);
  });

  testWidgets('leaves out the likely test when the card has none', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(noLikelyTest: true)),
    );

    expect(find.text('THE DOCTOR WILL LIKELY ASK FOR'), findsNothing);
  });

  testWidgets('Open in maps opens the row\'s own link (D5)', (tester) async {
    final opener = FakeUrlOpener();
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard()),
      opener: opener,
    );

    await tester.tap(find.text('Open in maps'));
    await tester.pumpAndSettle();

    expect(opener.opened, [Uri.parse('https://maps.example.invalid/opd_1')]);
    expect(find.text('Could not open the map on this phone.'), findsNothing);
  });

  testWidgets('says so when no app opens the map', (tester) async {
    for (final opener in [
      FakeUrlOpener(result: false),
      FakeUrlOpener(error: PlatformException(code: 'ACTIVITY_NOT_FOUND')),
    ]) {
      await pumpScreen(
        tester,
        OutcomeScreen(card: outcomeCard()),
        opener: opener,
      );

      await tester.tap(find.text('Open in maps'));
      await tester.pump();

      expect(opener.opened, [Uri.parse('https://maps.example.invalid/opd_1')]);
      expect(
        find.text('Could not open the map on this phone.'),
        findsOneWidget,
      );
    }
  });

  testWidgets('shows the reviewed text in the chosen language', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard()),
      language: AppLanguage.ta,
    );

    expect(find.text('[ta] Name opd_1'), findsOneWidget);
    expect(find.text('[ta] Bring opd_1'), findsOneWidget);
    expect(find.text('[ta] A full blood count'), findsOneWidget);
    expect(find.text('[ta] Your gums start bleeding'), findsOneWidget);
  });

  testWidgets('the not-covered card says so plainly (C10)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(notCovered: true)),
    );

    expect(
      find.text(
        'I cannot check this kind of problem yet. A doctor can: here is where '
        'to go.',
      ),
      findsOneWidget,
    );
    expect(find.text('Go to the emergency unit now if'), findsOneWidget);
    expect(find.text(prototypeNotice), findsOneWidget);
    expect(find.text(disclosure), findsOneWidget);
  });

  testWidgets('has the 1990 pill (E1)', (tester) async {
    final opener = FakeUrlOpener();
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard()),
      opener: opener,
    );

    expect(find.byType(Call1990Button), findsOneWidget);
    await tester.tap(find.byType(Call1990Button));
    expect(opener.opened, [Uri.parse('tel:1990')]);
  });

  testWidgets('without a card it offers to start again (D1)', (tester) async {
    await pumpScreen(tester, const OutcomeScreen());

    expect(find.byType(Call1990Button), findsOneWidget);
    await tester.tap(find.text('Start again'));
    await tester.pumpAndSettle();

    expect(find.text('stub ${Routes.home}'), findsOneWidget);
  });

  testWidgets('open() shows the card through the app router', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SuwaMagaApp());
    await tester.pumpAndSettle();

    OutcomeScreen.open(tester.element(find.byType(HomeScreen)), outcomeCard());
    await tester.pumpAndSettle();

    expect(find.byType(OutcomeScreen), findsOneWidget);
    expect(find.text('Get seen today'), findsOneWidget);
    expect(find.text('Name opd_1'), findsOneWidget);
  });
}
