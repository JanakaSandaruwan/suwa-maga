// The possible-causes line (D9) as a phone draws it: the button that opens
// and closes it, and the open line with the widest names the content
// defines, in Sinhala and Tamil, in the bundled fonts, on a phone 360x640,
// at normal and at double text size (L1, Q5).
//
// The other layout tests draw text in Flutter's test font, where every
// character is a square one em wide, so a line there does not break where a
// phone breaks it. This one loads the real fonts.
//
// The names are read from `content/pathways/*.yaml` themselves, not from a
// built bundle, so the test runs wherever the repo is checked out. For each
// pathway it draws every name: every cause's label and every other common
// cause, a cause in the emergency band among them, though no card shows
// that one. A card shows three names at most, each from one pathway, so the
// three widest are drawn together first, and no card's line is longer than
// that one. The rest follow, two or three to a card, so that every name is
// drawn and a long word in a short name is seen too.
//
// The button's label is written to wrap (#148). In Tamil it is wider than
// the button at normal text size, and in any language at double size; the
// label takes a second line and the button grows. Nothing is cut.
//
// At double size a word can be wider than a line of this phone. The line
// then breaks inside the word; every glyph is still drawn. The texts where
// that happens today are listed in [breaksInsideAWordAtDoubleSize], and the
// test fails on any other.
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/outcome/outcome_screen.dart';
import 'package:suwa_maga/features/outcome/possible_causes_line.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:yaml/yaml.dart';

import '../directory/harness.dart' show phone, pumpScreen;
import '../language/bundled_fonts.dart';
import 'cards.dart';

/// One pathway's names, as its file gives them.
typedef PathwayNames = ({String id, List<LocalizedText> names});

LocalizedText _name(Object? node) {
  final map = node as Map;
  return LocalizedText(
    en: map['en'] as String,
    si: map['si'] as String,
    ta: map['ta'] as String,
  );
}

/// Every name each pathway in `content/pathways/` defines: its causes'
/// labels, one of each, and its other common causes. The folder is found
/// from `app/`, where `flutter test` runs.
List<PathwayNames> readPathwayNames() {
  final folder = Directory('../content/pathways');
  final files = [
    for (final file in folder.listSync().whereType<File>())
      if (file.path.endsWith('.yaml')) file,
  ]..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      if (loadYaml(file.readAsStringSync()) case final Map pathway)
        (
          id: pathway['presentation'] as String,
          names: {
            for (final cause in pathway['differentials'] as List)
              _name((cause as Map)['label']),
            for (final other
                in (pathway['other_common_causes'] as List?) ?? const [])
              _name(other),
          }.toList(),
        ),
  ];
}

/// The size [_width] measures at, in dp. Only the order of the widths and
/// their ratio to this size are used.
const _em = 100.0;

/// The width of [text] on one line, as the theme's text draws it at [_em].
double _width(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: buildTheme().textTheme.bodyMedium!.copyWith(fontSize: _em),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

/// Every name of [pathway] in cardfuls, two or three names in each as a card
/// carries them: the three widest in [language] first, then the rest,
/// widest first. A name left over alone goes with the one before it, since
/// a card never shows one name.
List<List<LocalizedText>> inCardfuls(
  PathwayNames pathway,
  AppLanguage language,
) {
  final names = [...pathway.names]
    ..sort((a, b) => _width(b.of(language)).compareTo(_width(a.of(language))));
  final cardfuls = [
    for (var i = 0; i < names.length; i += 3)
      names.sublist(i, i + 3 < names.length ? i + 3 : names.length),
  ];
  if (cardfuls.length > 1 && cardfuls.last.length == 1) {
    cardfuls.last.insert(0, cardfuls[cardfuls.length - 2].last);
  }
  return cardfuls;
}

/// The texts in which, at double text size on a phone 360dp wide, a word is
/// wider than a line, so the line breaks inside the word. Each is an ARB key
/// or a name as its pathway file writes it in that language. Every glyph of
/// them is still drawn, which the test checks; the break is not where a
/// reader would put it.
///
/// The test fails on a text that breaks inside a word and is not listed, and
/// on one listed that no longer does. So a new name with a word this long
/// is seen when it is written, and a shorter wording from a native speaker
/// (#50) takes its text off this list.
const breaksInsideAWordAtDoubleSize = <AppLanguage, Set<String>>{
  // Leptospirosis (rat fever), in fever.yaml.
  AppLanguage.si: {'මී උණ (ලෙප්ටොස්පයිරෝසිස්)'},
  AppLanguage.ta: {
    'outcome_possible_causes_disclaimer',
    // Leptospirosis (rat fever), in fever.yaml.
    'எலிக்காய்ச்சல் (லெப்டோஸ்பைரோசிஸ்)',
    // A viral fever, such as flu: fever.yaml's other common cause.
    'இன்ஃபுளுவென்சா (flu) போன்ற வைரஸ் காய்ச்சல்',
    // A cold or flu, in cough_breathing.yaml.
    'சளி அல்லது இன்ஃபுளுவென்சா (flu)',
  },
};

/// The lines [paragraph] is drawn on, each as the box around its glyphs.
/// The space a line breaks at is left out: it hangs past the end of the
/// line and draws nothing.
List<Rect> linesOf(RenderParagraph paragraph) {
  final boxes = [
    for (final word in RegExp(r'\S+').allMatches(paragraph.text.toPlainText()))
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      ))
        box.toRect(),
  ]..sort((a, b) => a.top.compareTo(b.top));
  final lines = <Rect>[];
  for (final box in boxes) {
    // A box that starts above the middle of the last line is on that line:
    // glyphs from two fonts sit at slightly different heights.
    if (lines.isNotEmpty && box.top < lines.last.center.dy) {
      lines.last = lines.last.expandToInclude(box);
    } else {
      lines.add(box);
    }
  }
  return lines;
}

/// A text as [expectDrawnWhole] found it: how many lines it takes, and
/// whether a word in it is wider than a line, so that the line breaks inside
/// the word.
typedef Drawn = ({int lines, bool breaksInsideAWord});

void _expectInside(Rect inner, Rect around, String reason) {
  final where = '$reason: $inner in $around';
  expect(inner.left, greaterThanOrEqualTo(around.left), reason: where);
  expect(inner.top, greaterThanOrEqualTo(around.top), reason: where);
  expect(inner.right, lessThanOrEqualTo(around.right), reason: where);
  expect(inner.bottom, lessThanOrEqualTo(around.bottom), reason: where);
}

/// Scrolls to the text at [finder] and expects it drawn whole:
///
/// - it has no line limit and no ellipsis, and wraps;
/// - the text is no larger than the room it was given, which is when
///   Flutter clips a text;
/// - every line of glyphs is inside [within], the button or panel that
///   holds the text, which is no wider than the phone;
/// - the text is on the phone's screen.
Future<Drawn> expectDrawnWhole(
  WidgetTester tester,
  Finder finder, {
  required Finder within,
  required String reason,
}) async {
  expect(finder, findsOneWidget, reason: reason);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: reason);

  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(paragraph.maxLines, isNull, reason: reason);
  expect(paragraph.softWrap, isTrue, reason: reason);
  expect(paragraph.overflow, TextOverflow.clip, reason: reason);
  expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
  expect(
    paragraph.textSize.width,
    lessThanOrEqualTo(paragraph.size.width),
    reason: '$reason: wider than its room, so clipped',
  );
  expect(
    paragraph.textSize.height,
    lessThanOrEqualTo(paragraph.size.height),
    reason: '$reason: taller than its room, so clipped',
  );

  final box = tester.getRect(finder);
  final outer = tester.getRect(within);
  // What holds the text is no wider than the phone. It may be taller than
  // the screen, and then the screen scrolls.
  expect(outer.left, greaterThanOrEqualTo(0), reason: '$reason: $outer');
  expect(
    outer.right,
    lessThanOrEqualTo(phone.width),
    reason: '$reason: $outer',
  );
  final lines = linesOf(paragraph);
  expect(lines, isNotEmpty, reason: reason);
  for (final (i, line) in lines.indexed) {
    _expectInside(
      line.shift(box.topLeft),
      outer,
      '$reason, line ${i + 1} of ${lines.length}, inside what holds it',
    );
  }
  _expectInside(box, Offset.zero & phone, '$reason, on screen');
  return (
    lines: lines.length,
    breaksInsideAWord:
        paragraph.getMinIntrinsicWidth(double.infinity) > paragraph.size.width,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  final pathways = readPathwayNames();

  // The names are drawn whether or not a pathway has the line switched on:
  // switching it off must not need a change here.
  test('each pathway defines at least three names to draw', () {
    expect(pathways.map((p) => p.id), ['cough_breathing', 'fever']);
    for (final pathway in pathways) {
      expect(pathway.names.length, greaterThanOrEqualTo(3), reason: pathway.id);
    }
  });

  // Without this, a font that failed to load would draw every character as
  // a square one em wide, and the lines below would break in other places.
  test('text is drawn in the bundled fonts, not the test font', () {
    for (final sample in ['සිංහල', 'தமிழ்']) {
      expect(
        _width(sample),
        lessThan(sample.runes.length * _em * 0.8),
        reason: '"$sample" is as wide as the test font draws it',
      );
    }
  });

  // A name that was reworded, or taken out of its pathway, must come off the
  // list: an entry nothing draws would excuse nothing and hide that.
  test('every text listed as breaking inside a word at double size is one '
      'this test draws', () {
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      final texts = {
        'outcome_possible_causes_show',
        'outcome_possible_causes_hide',
        'outcome_possible_causes_disclaimer',
        for (final pathway in pathways)
          for (final name in pathway.names) name.of(language),
      };
      expect(
        breaksInsideAWordAtDoubleSize[language]!.difference(texts),
        isEmpty,
        reason: language.name,
      );
    }
  });

  for (final language in [AppLanguage.si, AppLanguage.ta]) {
    final strings = lookupAppLocalizations(Locale(language.code));
    for (final textScale in [1.0, 2.0]) {
      for (final pathway in pathways) {
        final setting =
            '${pathway.id}, ${language.name} at 360x640, text at '
            '${textScale}x';

        testWidgets('the button and the open line are drawn whole with every '
            'name the pathway defines, the three widest together first '
            '($setting)', (tester) async {
          // Every text drawn, by ARB key or by the name itself.
          final drawn = <String, Drawn>{};

          for (final names in inCardfuls(pathway, language)) {
            final where = '$setting, with ${names.map((n) => n.en).toList()}';
            // A card of its own each time: the line starts closed.
            await tester.pumpWidget(const SizedBox.shrink());
            await pumpScreen(
              tester,
              OutcomeScreen(card: outcomeCard(possibleCauses: names)),
              language: language,
              size: phone,
              textScale: textScale,
            );
            expect(tester.takeException(), isNull, reason: where);

            final line = find.byType(PossibleCausesLine);
            expect(line, findsOneWidget, reason: where);
            final button = find.descendant(
              of: line,
              matching: find.byWidgetPredicate((w) => w is OutlinedButton),
            );

            // Closed: the tap alone, and no name.
            final show = find.text(strings.outcome_possible_causes_show);
            drawn['outcome_possible_causes_show'] = await expectDrawnWhole(
              tester,
              show,
              within: button,
              reason: '$where, the closed button',
            );
            for (final name in names) {
              expect(find.text(name.of(language)), findsNothing);
            }

            await tester.tap(show);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: where);

            // Open: the button's other label, every name, and the
            // disclaimer with them.
            drawn['outcome_possible_causes_hide'] = await expectDrawnWhole(
              tester,
              find.text(strings.outcome_possible_causes_hide),
              within: button,
              reason: '$where, the open button',
            );
            final panel = find
                .ancestor(
                  of: find.text(strings.outcome_possible_causes_disclaimer),
                  matching: find.byType(Container),
                )
                .first;
            for (final name in names) {
              drawn[name.of(language)] = await expectDrawnWhole(
                tester,
                find.text(name.of(language)),
                within: panel,
                reason: '$where, "${name.en}"',
              );
            }
            drawn['outcome_possible_causes_disclaimer'] =
                await expectDrawnWhole(
                  tester,
                  find.text(strings.outcome_possible_causes_disclaimer),
                  within: panel,
                  reason: '$where, the disclaimer',
                );
            // The whole line is no wider than the phone.
            final whole = tester.getRect(line);
            expect(whole.left, greaterThanOrEqualTo(0), reason: where);
            expect(whole.right, lessThanOrEqualTo(phone.width), reason: where);
          }

          // Every name of the pathway was drawn.
          for (final name in pathway.names) {
            expect(drawn, contains(name.of(language)), reason: setting);
          }

          final brokenInsideAWord = {
            for (final MapEntry(key: what, value: text) in drawn.entries)
              if (text.breaksInsideAWord) what,
          };
          if (textScale == 1.0) {
            // At normal text size every line breaks between words.
            expect(brokenInsideAWord, isEmpty, reason: setting);

            // What "written to wrap" means today (#148): the Sinhala labels
            // take one line and the Tamil ones two. If a shorter Tamil
            // wording fits on one line, this fails: then put the two keys
            // back in `labels` in
            // test/features/language/real_font_fit_test.dart, which holds
            // every one-line label to its place.
            final expected = language == AppLanguage.ta ? 2 : 1;
            expect(
              drawn['outcome_possible_causes_show']!.lines,
              expected,
              reason: setting,
            );
            expect(
              drawn['outcome_possible_causes_hide']!.lines,
              expected,
              reason: setting,
            );
          } else {
            // At double size: exactly the texts listed, of those drawn
            // here. A new one fails, and so does one listed that now breaks
            // between words.
            expect(
              brokenInsideAWord,
              {
                for (final text in breaksInsideAWordAtDoubleSize[language]!)
                  if (drawn.containsKey(text)) text,
              },
              reason:
                  '$setting: the texts where a word is wider than a line and '
                  'the line breaks inside it',
            );
          }
        });
      }
    }
  }
}
