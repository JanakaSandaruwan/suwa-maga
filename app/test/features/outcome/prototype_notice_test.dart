import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/emergency_screen.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/outcome/prototype_notice.dart';
import 'package:suwa_maga/features/outcome/urgency_banner.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../directory/harness.dart';
import '../emergency/harness.dart' show facility, text, top;
import 'cards.dart';
import 'notice_checks.dart';

/// Scrolls to the end of the screen and expects no overflow and no
/// prototype notice on it, in either wording.
Future<void> expectNoNotice(
  WidgetTester tester,
  AppLocalizations strings,
) async {
  await scrollToEnd(tester);
  expect(tester.takeException(), isNull);
  expect(find.byType(PrototypeNotice), findsNothing);
  for (final notice in [
    strings.outcome_prototype_notice,
    strings.tips_prototype_notice,
  ]) {
    expect(find.textContaining(notice), findsNothing);
  }
}

/// D10: the outcome card in every band but the emergency band, and the
/// not-covered card, say this is a test version a doctor has not checked.
/// The emergency card and an emergency-band outcome card never do, so
/// nothing casts doubt on "go now". In every language, on a small phone
/// (Q5), at normal and at double text size.
void main() {
  for (final language in AppLanguage.values) {
    final strings = lookupAppLocalizations(Locale(language.code));
    for (final textScale in [1.0, 2.0]) {
      final setting = '${language.name} at 360x640, text at ${textScale}x';

      testWidgets('the outcome card in every other band and the not-covered '
          'card carry the notice, after the urgency, readable and whole '
          '($setting)', (tester) async {
        for (final card in [
          for (final band in UrgencyBand.values)
            if (band != UrgencyBand.emergency) outcomeCard(band: band),
          outcomeCard(notCovered: true),
        ]) {
          final name = card.notCovered ? 'not covered' : card.band.name;
          await pumpScreen(
            tester,
            OutcomeScreen(card: card),
            language: language,
            size: phone,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull, reason: name);

          final notice = find.byType(PrototypeNotice);
          expect(notice, findsOneWidget, reason: name);
          final line = find.descendant(
            of: notice,
            matching: find.text(strings.outcome_prototype_notice),
          );
          expect(line, findsOneWidget, reason: name);
          // Never above the urgency line, which leads the card (D2).
          expect(
            top(tester, notice),
            greaterThan(top(tester, find.byType(UrgencyBanner))),
            reason: name,
          );

          await expectReadableNotice(
            tester,
            line,
            screen: phone,
            textScale: textScale,
            reason: name,
          );
        }
      });

      testWidgets('an emergency-band outcome card does not carry it '
          '($setting)', (tester) async {
        await pumpScreen(
          tester,
          OutcomeScreen(card: outcomeCard(band: UrgencyBand.emergency)),
          language: language,
          size: phone,
          textScale: textScale,
        );
        expect(find.text(strings.outcome_band_emergency_title), findsOneWidget);
        // The card's other note is still there.
        expect(find.text(strings.outcome_ai_disclosure), findsOneWidget);

        await expectNoNotice(tester, strings);
      });

      testWidgets('the emergency card does not carry it ($setting)', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          EmergencyScreen(
            card: EmergencyCard(
              reason: text('a stiff neck'),
              facilities: [
                facility('etu_1', services: ['etu']),
              ],
            ),
          ),
          language: language,
          size: phone,
          textScale: textScale,
        );
        expect(find.text(strings.emergency_title), findsOneWidget);

        await expectNoNotice(tester, strings);
      });
    }
  }
}
