import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';

import 'harness.dart';

final tel1990 = Uri.parse('tel:1990');

Widget onScreen(Widget button) => Scaffold(
  body: Center(
    child: Padding(padding: const EdgeInsets.all(16), child: button),
  ),
);

void main() {
  for (final compact in [true, false]) {
    final name = compact ? 'pill' : 'full bar';

    testWidgets('the $name opens the dialler on 1990 (E1)', (tester) async {
      final opener = FakeUrlOpener();
      await pumpScreen(
        tester,
        onScreen(Call1990Button(compact: compact)),
        opener: opener,
      );

      await tester.tap(find.byType(Call1990Button));
      await tester.pumpAndSettle();

      expect(opener.opened, [tel1990]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the $name is at least 48dp (Q7)', (tester) async {
      await pumpScreen(tester, onScreen(Call1990Button(compact: compact)));

      final size = tester.getSize(find.byType(Call1990Button));
      expect(size.width, greaterThanOrEqualTo(minTapTarget));
      expect(size.height, greaterThanOrEqualTo(minTapTarget));
    });
  }

  testWidgets('dials on the tap itself, with nothing awaited first (E3)', (
    tester,
  ) async {
    final opener = FakeUrlOpener();
    await pumpScreen(tester, onScreen(const Call1990Button()), opener: opener);

    // No pump after the tap: no frame, timer or future has run yet.
    await tester.tap(find.byType(Call1990Button));

    expect(opener.opened, [tel1990]);
  });

  testWidgets('if the dialler does not open, asks to dial 1990 by hand', (
    tester,
  ) async {
    for (final opener in [
      FakeUrlOpener(result: false),
      FakeUrlOpener(error: PlatformException(code: 'ACTIVITY_NOT_FOUND')),
    ]) {
      await pumpScreen(
        tester,
        onScreen(const Call1990Button(compact: true)),
        opener: opener,
      );

      await tester.tap(find.byType(Call1990Button));
      await tester.pump();

      expect(opener.opened, [tel1990]);
      expect(
        find.text('Could not open the phone app. Dial 1990 yourself.'),
        findsOneWidget,
      );
    }
  });

  testWidgets('the pill is read out as "Call 1990"', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, onScreen(const Call1990Button(compact: true)));

    expect(find.text('1990'), findsOneWidget);
    expect(find.bySemanticsLabel('Call 1990'), findsOneWidget);
    semantics.dispose();
  });
}
