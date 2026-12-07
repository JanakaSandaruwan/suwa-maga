import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/outcome/possible_causes_line.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../emergency/harness.dart';
import 'cards.dart';

const show = 'See possible causes';
const hide = 'Hide possible causes';

void main() {
  group('possibleCausesToShow (D3, D9)', () {
    test('none, one, or the same label twice: no line', () {
      expect(possibleCausesToShow(outcomeCard()), isEmpty);
      expect(
        possibleCausesToShow(outcomeCard(possibleCauses: [causeA])),
        isEmpty,
      );
      expect(
        possibleCausesToShow(
          outcomeCard(possibleCauses: [causeA, text('Cause A')]),
        ),
        isEmpty,
      );
    });

    test('two or three, in the order given', () {
      expect(
        possibleCausesToShow(outcomeCard(possibleCauses: [causeB, causeA])),
        [causeB, causeA],
      );
      expect(
        possibleCausesToShow(
          outcomeCard(possibleCauses: [causeA, causeB, causeC, causeD]),
        ),
        [causeA, causeB, causeC],
      );
    });

    test('never on the not-covered card or an emergency-band card', () {
      final causes = [causeA, causeB];
      expect(
        possibleCausesToShow(
          outcomeCard(possibleCauses: causes, notCovered: true),
        ),
        isEmpty,
      );
      expect(
        possibleCausesToShow(
          outcomeCard(possibleCauses: causes, band: UrgencyBand.emergency),
        ),
        isEmpty,
      );
    });
  });

  testWidgets('hidden when the card carries no possible causes', (
    tester,
  ) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard()));

    expect(find.text(show), findsNothing);
    expect(find.text(disclaimer), findsNothing);
    expect(find.text(disclosure), findsOneWidget);
  });

  testWidgets('never shown with a single cause (D9)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(possibleCauses: [causeA])),
    );

    expect(find.text(show), findsNothing);
    expect(find.textContaining('Cause A'), findsNothing);
    expect(find.text(disclosure), findsOneWidget);
  });

  testWidgets('two causes wait behind the tap, and show with the disclaimer '
      '(D9)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(possibleCauses: [causeA, causeB])),
    );

    // Closed: only the tap, because phones are shared.
    expect(find.text(show), findsOneWidget);
    expect(find.text('Cause A'), findsNothing);
    expect(find.text('Cause B'), findsNothing);
    expect(find.text(disclaimer), findsNothing);
    // The card no longer says no illness was named.
    expect(find.text(disclosureWithCauses), findsOneWidget);
    expect(find.text(disclosure), findsNothing);

    await tester.tap(find.text(show));
    await tester.pumpAndSettle();

    expect(find.text('Cause A'), findsOneWidget);
    expect(find.text('Cause B'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);

    await tester.tap(find.text(hide));
    await tester.pumpAndSettle();

    expect(find.text('Cause A'), findsNothing);
    expect(find.text(disclaimer), findsNothing);
  });

  testWidgets('at most three causes', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(
        card: outcomeCard(possibleCauses: [causeA, causeB, causeC, causeD]),
      ),
    );
    await tester.tap(find.text(show));
    await tester.pumpAndSettle();

    for (final cause in ['Cause A', 'Cause B', 'Cause C']) {
      expect(find.text(cause), findsOneWidget);
    }
    expect(find.text('Cause D'), findsNothing);
  });

  testWidgets('sits below the warning signs (D2, D9)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(possibleCauses: [causeA, causeB])),
    );

    expect(
      top(tester, find.text('You feel drowsy')),
      lessThan(top(tester, find.text(show))),
    );
    expect(
      top(tester, find.text(show)),
      lessThan(top(tester, find.text('Show this to the doctor'))),
    );
  });

  testWidgets('never on the not-covered card or an emergency-band card', (
    tester,
  ) async {
    for (final card in [
      outcomeCard(possibleCauses: [causeA, causeB], notCovered: true),
      outcomeCard(
        possibleCauses: [causeA, causeB],
        band: UrgencyBand.emergency,
      ),
    ]) {
      await pumpScreen(tester, OutcomeScreen(card: card));

      expect(find.text(show), findsNothing);
      expect(find.textContaining('Cause A'), findsNothing);
      expect(find.text(disclosure), findsOneWidget);
    }
  });

  testWidgets('shows the clinician labels in the chosen language', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(possibleCauses: [causeA, causeB])),
      language: AppLanguage.si,
    );
    await tester.tap(
      find.text(
        lookupAppLocalizations(Locale(AppLanguage.si.code))
            .outcome_possible_causes_show,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('[si] Cause A'), findsOneWidget);
    expect(find.text('[si] Cause B'), findsOneWidget);
  });
}
