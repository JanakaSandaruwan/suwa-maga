import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/outcome/doctor_summary_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../emergency/harness.dart';
import 'cards.dart';

Future<void> openSummary(
  WidgetTester tester, {
  String button = 'Show this to the doctor',
}) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows each answer under its question\'s short label (D7)', (
    tester,
  ) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard()));
    await openSummary(tester);

    expect(find.byType(DoctorSummaryScreen), findsOneWidget);
    expect(find.text('For the doctor'), findsOneWidget);
    expect(find.text('What the patient told Suwa Maga'), findsOneWidget);
    for (final t in ['How long', '3 to 5 days', 'Rash', 'No']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(
      top(tester, find.text('How long')),
      lessThan(top(tester, find.text('Rash'))),
    );
  });

  testWidgets('symptoms only: no band, place, test, warning sign or possible '
      'cause (D7, D9)', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard(possibleCauses: [causeA, causeB])),
    );
    // Even with the line open on the card.
    await tester.tap(find.text('See possible causes'));
    await tester.pumpAndSettle();
    await openSummary(tester);

    for (final t in [
      'Get seen today',
      'Outpatient department (OPD)',
      'Name opd_1',
      'A full blood count',
      'Your gums start bleeding',
      'Cause A',
      'Cause B',
      disclaimer,
    ]) {
      expect(find.text(t), findsNothing, reason: t);
    }
  });

  testWidgets('carries the AI disclosure and the 1990 button (E1)', (
    tester,
  ) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard()));
    await openSummary(tester);

    expect(
      find.text(
        'Collected by Suwa Maga, an AI assistant. These are the patient\'s own '
        'answers, not a diagnosis.',
      ),
      findsOneWidget,
    );
    expect(find.byType(Call1990Button), findsOneWidget);
  });

  testWidgets('says so when there are no answers', (tester) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard(summary: [])));
    await openSummary(tester);

    expect(find.text('No answers were recorded.'), findsOneWidget);
  });

  testWidgets('shows the answers in the chosen language', (tester) async {
    await pumpScreen(
      tester,
      OutcomeScreen(card: outcomeCard()),
      language: AppLanguage.si,
    );
    await openSummary(
      tester,
      button: lookupAppLocalizations(Locale(AppLanguage.si.code))
          .outcome_show_doctor,
    );

    expect(find.text('[si] How long'), findsOneWidget);
    expect(find.text('[si] 3 to 5 days'), findsOneWidget);
  });

  testWidgets('back returns to the card', (tester) async {
    await pumpScreen(tester, OutcomeScreen(card: outcomeCard()));
    await openSummary(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(DoctorSummaryScreen), findsNothing);
    expect(find.text('Get seen today'), findsOneWidget);
  });
}
