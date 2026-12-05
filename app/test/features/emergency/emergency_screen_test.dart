import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/card_parts.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';

import '../../fakes/fakes.dart';
import 'harness.dart';

const syntheticLabel = 'Example listing: these details are not real';

EmergencyCard card({LocalizedText? reason, List<Facility>? facilities}) =>
    EmergencyCard(
      reason: reason,
      facilities:
          facilities ??
          [
            facility(
              'etu_1',
              services: ['etu'],
              synthetic: true,
              mapsUrl: 'https://maps.example.invalid/etu_1',
            ),
            facility('etu_2', services: ['etu']),
          ],
    );

/// Fails any attempt to reach the network, as in airplane mode.
class _Offline extends HttpOverrides {
  int attempts = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw const SocketException('No network in this test');
  }
}

void main() {
  testWidgets('says why, gives 1990 and lists the emergency units (R2, D5)', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      EmergencyScreen(card: card(reason: text('bleeding gums with a fever'))),
    );

    expect(find.text('Go to hospital now'), findsOneWidget);
    expect(
      find.text('Do not wait. Do not finish the questions.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'You told us about bleeding gums with a fever. That needs to be seen '
        'straight away, tonight if it is night.',
      ),
      findsOneWidget,
    );
    expect(find.text('Call 1990 now'), findsOneWidget);
    expect(find.text('Free ambulance, any time'), findsOneWidget);
    expect(find.text('OR GO STRAIGHT TO'), findsOneWidget);
    expect(find.text('Name etu_1'), findsOneWidget);
    expect(find.text('Name etu_2'), findsOneWidget);
    expect(find.text('Updated Dec 1, 2026'), findsNWidgets(2));
    // F3: only the synthetic row is labelled.
    expect(find.text(syntheticLabel), findsOneWidget);
    expect(find.text('While you wait'), findsOneWidget);
    // D3, #45: the list is exactly these two. It gives no medicine advice:
    // "Do not take any new medicine" was left out and its string removed.
    expect(tester.widgetList<Bullet>(find.byType(Bullet)).map((b) => b.text), [
      'Take your clinic book and NIC',
      'Ask someone to go with you',
    ]);
    expect(
      find.textContaining(RegExp('medicine', caseSensitive: false)),
      findsNothing,
    );
    expect(find.text('This screen works without internet'), findsOneWidget);
    // D9: never on the emergency card.
    expect(find.text('See possible causes'), findsNothing);
  });

  testWidgets('shows the reason and the units in the chosen language', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      EmergencyScreen(card: card(reason: text('bleeding gums'))),
      language: AppLanguage.si,
    );

    expect(find.textContaining('[si] bleeding gums'), findsOneWidget);
    expect(find.text('[si] Name etu_1'), findsOneWidget);
    expect(find.textContaining('[si] 8am to 4pm'), findsNWidgets(2));
  });

  testWidgets('with no reason and no unit it still gives 1990 and what to do', (
    tester,
  ) async {
    await pumpScreen(tester, const EmergencyScreen());

    expect(find.text('Go to hospital now'), findsOneWidget);
    expect(find.text('Call 1990 now'), findsOneWidget);
    expect(find.textContaining('You told us about'), findsNothing);
    expect(find.text('OR GO STRAIGHT TO'), findsNothing);
    expect(find.text('While you wait'), findsOneWidget);
  });

  testWidgets('shows on its first frame with no network (E2, E3)', (
    tester,
  ) async {
    final offline = _Offline();
    await HttpOverrides.runZoned(() async {
      // The card the app builds from the bundled content, opened by the
      // patient rather than a red flag.
      final fromContent = ContentCardBuilder(sampleContent()).emergency(null);
      await pumpScreen(
        tester,
        EmergencyScreen(card: fromContent),
        settle: false,
      );

      // One frame, nothing awaited: the card and 1990 are already there.
      expect(find.text('Go to hospital now'), findsOneWidget);
      expect(find.byType(Call1990Button), findsOneWidget);
      expect(find.text('Sample Hospital ETU'), findsOneWidget);
      expect(find.text(syntheticLabel), findsOneWidget);

      await tester.pumpAndSettle();
    }, createHttpClient: offline.createHttpClient);

    expect(offline.attempts, 0);
  });

  testWidgets('its 1990 button dials', (tester) async {
    final opener = FakeUrlOpener();
    await pumpScreen(tester, EmergencyScreen(card: card()), opener: opener);

    await tester.tap(find.text('Call 1990 now'));
    await tester.pumpAndSettle();

    expect(opener.opened, [Uri.parse('tel:1990')]);
  });

  testWidgets('Open in maps opens the unit\'s own link (D5)', (tester) async {
    final opener = FakeUrlOpener();
    await pumpScreen(tester, EmergencyScreen(card: card()), opener: opener);

    // Only etu_1 has a link.
    expect(find.text('Open in maps'), findsOneWidget);
    await tester.tap(find.text('Open in maps'));
    await tester.pumpAndSettle();

    expect(opener.opened, [Uri.parse('https://maps.example.invalid/etu_1')]);
  });

  testWidgets('Back to the app goes home', (tester) async {
    await pumpScreen(tester, EmergencyScreen(card: card()));

    await tester.tap(find.text('Back to the app'));
    await tester.pumpAndSettle();

    expect(find.text('stub ${Routes.home}'), findsOneWidget);
  });

  testWidgets('open() shows the card through the app router', (tester) async {
    await tester.pumpWidget(const SuwaMagaApp());
    await tester.pumpAndSettle();

    EmergencyScreen.open(
      tester.element(find.byType(HomeScreen)),
      card(reason: text('a stiff neck')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EmergencyScreen), findsOneWidget);
    expect(find.textContaining('a stiff neck'), findsOneWidget);
    expect(find.text('Call 1990 now'), findsOneWidget);
  });
}
