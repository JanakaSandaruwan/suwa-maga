import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/placeholder_screen.dart';
import 'package:suwa_maga/core/content/content_loader.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/outcome/prototype_notice.dart';
import 'package:suwa_maga/features/tips/tips_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import '../directory/harness.dart';
import '../outcome/notice_checks.dart';

Tip tip(
  String id,
  String topic, {
  LocalizedText? title,
  LocalizedText? summary,
  LocalizedText? body,
  LocalizedText? source,
}) => Tip(
  id: id,
  topic: topic,
  title: title ?? sample('Title $id'),
  summary: summary ?? sample('Summary $id'),
  body: body,
  source: source ?? sample('Source $id'),
  published: DateTime(2026, 12, 2),
);

/// The fixture's topic and tip, then a second topic with two tips, the
/// second with a body, and a topic with no tips.
ContentBundle twoTopics() {
  final fixture = sampleContent();
  return sampleWith(
    tipTopics: [
      ...fixture.tipTopics,
      TipTopic(id: 'second', label: sample('Second topic')),
      TipTopic(id: 'empty', label: sample('Empty topic')),
    ],
    tips: [
      tip('second_a', 'second'),
      ...fixture.tips,
      tip('second_b', 'second', body: sample('Body second_b')),
    ],
  );
}

/// The button that chooses the topic [label].
Finder topic(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(OutlinedButton));

/// Expects the topic [label] to read as [chosen] or not: to a screen reader,
/// and on screen by a tick, not by colour alone (Q8).
Future<void> expectChosen(
  WidgetTester tester,
  String label, {
  required bool chosen,
}) async {
  final semantics = tester.ensureSemantics();
  await tester.pump();
  expect(
    tester.getSemantics(topic(label)),
    isSemantics(
      isButton: true,
      isInMutuallyExclusiveGroup: true,
      isSelected: chosen,
    ),
    reason: label,
  );
  semantics.dispose();
  expect(
    find.descendant(of: topic(label), matching: find.byIcon(Icons.check)),
    chosen ? findsOneWidget : findsNothing,
    reason: label,
  );
}

void main() {
  testWidgets('shows the topics, and the first topic\'s tips (H1)', (
    tester,
  ) async {
    await pumpScreen(tester, TipsScreen(content: twoTopics()));

    expect(find.text('Health tips'), findsOneWidget);
    expect(topic('Sample topic'), findsOneWidget);
    expect(topic('Second topic'), findsOneWidget);
    await expectChosen(tester, 'Sample topic', chosen: true);
    await expectChosen(tester, 'Second topic', chosen: false);

    expect(find.text('Sample tip'), findsOneWidget);
    expect(find.text('Sample summary'), findsOneWidget);
    expect(find.text('Title second_a'), findsNothing);
  });

  testWidgets('a topic with no tips is not offered', (tester) async {
    await pumpScreen(tester, TipsScreen(content: twoTopics()));

    expect(find.text('Empty topic'), findsNothing);
  });

  testWidgets('choosing a topic shows its tips, in file order (H1)', (
    tester,
  ) async {
    await pumpScreen(tester, TipsScreen(content: twoTopics()));

    await tester.tap(topic('Second topic'));
    await tester.pumpAndSettle();

    await expectChosen(tester, 'Second topic', chosen: true);
    await expectChosen(tester, 'Sample topic', chosen: false);
    expect(find.text('Sample tip'), findsNothing);
    final a = find.text('Title second_a');
    final b = find.text('Title second_b');
    expect(a, findsOneWidget);
    expect(b, findsOneWidget);
    expect(tester.getTopLeft(a).dy, lessThan(tester.getTopLeft(b).dy));
  });

  testWidgets('every tip shows its source and published date (H2)', (
    tester,
  ) async {
    await pumpScreen(tester, TipsScreen(content: sampleContent()));

    expect(
      find.text('Source: Sample source · Published Nov 14, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('a tip with a body opens to show it', (tester) async {
    await pumpScreen(tester, TipsScreen(content: twoTopics()));
    await tester.tap(topic('Second topic'));
    await tester.pumpAndSettle();

    expect(find.text('Body second_b'), findsNothing);
    // Only the tip with a body opens.
    expect(find.byType(ExpansionTile), findsOneWidget);

    await tester.tap(find.text('Title second_b'));
    await tester.pumpAndSettle();

    expect(find.text('Body second_b'), findsOneWidget);
    expect(
      find.text('Source: Source second_b · Published Dec 2, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('a tip without a body has nothing to open', (tester) async {
    await pumpScreen(tester, TipsScreen(content: sampleContent()));

    expect(find.byType(ExpansionTile), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('sample_tip')),
        matching: find.byType(InkWell),
      ),
      findsNothing,
      reason: 'nothing to tap',
    );
  });

  testWidgets('every tip word is the bundle\'s, in the chosen language (H3)', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      TipsScreen(content: sampleContent()),
      language: AppLanguage.ta,
    );

    expect(find.text('[ta] Sample topic'), findsOneWidget);
    expect(find.text('[ta] Sample tip'), findsOneWidget);
    expect(find.text('[ta] Sample summary'), findsOneWidget);
    expect(find.textContaining('[ta] Sample source'), findsOneWidget);
    expect(find.text('Sample tip'), findsNothing);
  });

  testWidgets('the full-width 1990 button is on the screen and dials (E1)', (
    tester,
  ) async {
    final opener = FakeUrlOpener();
    await pumpScreen(
      tester,
      TipsScreen(content: sampleContent()),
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
      const TipsScreen(),
      assets: FakeAssets({ContentLoader.assetPath: sampleContentJson()}),
    );

    expect(find.text('Sample tip'), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget);
  });

  testWidgets('with no bundle in the app, the placeholder, the 1990 button '
      'and the way home show', (tester) async {
    await pumpScreen(tester, const TipsScreen(), assets: FakeAssets({}));

    expect(tester.takeException(), isNull);
    expect(find.byType(PlaceholderScreen), findsOneWidget);
    expect(find.text('Call 1990 now'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('stub /'), findsOneWidget);
  });

  testWidgets('while the bundle is read, the screen is up with the 1990 '
      'button (E1)', (tester) async {
    final gate = Completer<void>();
    await pumpScreen(
      tester,
      const TipsScreen(),
      assets: FakeAssets({
        ContentLoader.assetPath: sampleContentJson(),
      }, gate: gate),
    );

    expect(find.text('Call 1990 now'), findsOneWidget);
    expect(find.text('Sample tip'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Sample tip'), findsOneWidget);
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpScreen(tester, TipsScreen(content: twoTopics()));
    await tester.tap(topic('Second topic'));
    await tester.pumpAndSettle();

    expectTapTargets(tester);
  });

  group('the prototype notice (D10)', () {
    for (final language in AppLanguage.values) {
      final strings = lookupAppLocalizations(Locale(language.code));
      for (final textScale in [1.0, 2.0]) {
        testWidgets('${language.name} at 360x640, text at ${textScale}x: at '
            'the foot of the screen, readable and whole', (tester) async {
          await pumpScreen(
            tester,
            TipsScreen(content: twoTopics()),
            language: language,
            size: phone,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);

          final notice = find.byType(PrototypeNotice);
          expect(notice, findsOneWidget);
          final line = find.descendant(
            of: notice,
            matching: find.text(strings.tips_prototype_notice),
          );
          expect(line, findsOneWidget);
          // After the whole of the last tip, with the source note.
          final lastTip = find.byKey(const ValueKey('sample_tip'));
          expect(
            tester.getTopLeft(notice).dy,
            greaterThan(tester.getBottomLeft(lastTip).dy),
          );
          expect(
            tester.getTopLeft(notice).dy,
            lessThan(tester.getTopLeft(find.text(strings.tips_source_note)).dy),
          );

          await expectReadableNotice(
            tester,
            line,
            screen: phone,
            textScale: textScale,
          );
          await scrollToEnd(tester);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('layout (Q5)', () {
    /// Long topics, titles, summaries, bodies and sources in si and ta.
    ContentBundle longTips() => sampleWith(
      tipTopics: [
        for (final id in ['one', 'two', 'three'])
          TipTopic(id: id, label: long('Topic $id', times: 3)),
      ],
      tips: [
        for (final id in ['one', 'two', 'three'])
          for (final n in [1, 2])
            tip(
              '${id}_$n',
              id,
              title: long('Title ${id}_$n', times: 4),
              summary: long('Summary ${id}_$n'),
              body: n == 2 ? long('Body ${id}_$n', times: 20) : null,
              source: long('Source ${id}_$n', times: 2),
            ),
      ],
    );

    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets('${language.name} at 360x640, text at ${textScale}x, '
            'wraps and scrolls rather than overflows', (tester) async {
          await pumpScreen(
            tester,
            TipsScreen(content: longTips()),
            language: language,
            size: phone,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);

          // The app's own strings, in the language under test.
          final strings = lookupAppLocalizations(Locale(language.code));
          final prefix = '[${language.code}]';
          expect(find.textContaining('$prefix Title one_1'), findsOneWidget);

          // A long topic wraps onto more lines rather than being cut off.
          final third = find.textContaining('$prefix Topic three');
          // The height of the 1990 button's label in this language, in the
          // same style as the topics. It is one line or more: a long label
          // wraps (the Tamil one, in the test font), which only asks more
          // of the topic.
          final line = tester
              .getSize(find.text(strings.common_call_1990_now))
              .height;
          expect(tester.getSize(third).height, greaterThan(line * 1.5));
          await tester.ensureVisible(third);
          await tester.pumpAndSettle();
          await tester.tap(third);
          await tester.pumpAndSettle();
          expect(find.textContaining('$prefix Title three_1'), findsOneWidget);
          expect(find.textContaining('$prefix Title one_1'), findsNothing);

          final opens = find.textContaining('$prefix Title three_2');
          await tester.ensureVisible(opens);
          await tester.pumpAndSettle();
          await tester.tap(opens);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('$prefix Body three_2'), findsOneWidget);

          await scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          expect(find.text(strings.tips_source_note), findsOneWidget);
          expect(find.text(strings.common_call_1990_now), findsOneWidget);
        });
      }
    }
  });
}
