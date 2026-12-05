import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';

/// Expects [line], the prototype notice's text (D10), to read as body text
/// rather than small print: at least the theme's body size, in ink rather
/// than the muted grey, and scaled with the phone's text size, [textScale].
/// Then scrolls it into view and expects it whole on a [screen]-sized phone,
/// with nothing overflowing on the way.
Future<void> expectReadableNotice(
  WidgetTester tester,
  Finder line, {
  required Size screen,
  required double textScale,
  String? reason,
}) async {
  final style = tester.widget<Text>(line).style!;
  final body = Theme.of(tester.element(line)).textTheme.bodyMedium!;
  expect(style.fontSize, greaterThanOrEqualTo(body.fontSize!), reason: reason);
  expect(style.color, AppColors.ink, reason: reason);
  expect(
    tester.renderObject<RenderParagraph>(line).textScaler.scale(10),
    moreOrLessEquals(10 * textScale),
    reason: reason,
  );

  await tester.ensureVisible(line);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: reason);
  final rect = tester.getRect(line);
  expect(rect.left, greaterThanOrEqualTo(0), reason: reason);
  expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
  expect(rect.right, lessThanOrEqualTo(screen.width), reason: reason);
  expect(rect.bottom, lessThanOrEqualTo(screen.height), reason: reason);
}
