import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/features/report/report_frame_editor.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:suwa_maga/report/report_crop.dart';
import 'package:suwa_maga/report/report_frame.dart';

import 'report_test_support.dart';

// T75 (#165): the frame over the photo, under a finger and under the
// buttons, and how it is drawn. The photo is drawn 320 by 256, as a
// landscape photo is on a phone 360dp wide.

const box = Size(320, 256);

final english = lookupAppLocalizations(const Locale('en'));

/// The smallest frame there is, in the middle of the photo.
final smallest = ReportFrame(
  left: 0.45,
  top: 0.45,
  right: 0.45 + ReportFrame.minSide,
  bottom: 0.45 + ReportFrame.minSide,
);

final alwaysOn = ValueNotifier(true);

/// A made-up photo decoded for the screen.
Future<ui.Image> shownPhoto(WidgetTester tester, img.Image image) async {
  final shown = (await tester.runAsync(
    () => decodeReportPhoto(pngOf(image), maxSide: 1600),
  ))!;
  addTearDown(shown.dispose);
  return shown;
}

/// The editor and its buttons alone on a page, [box] large, holding the
/// frame as the screen does. Gives back where the frame is read from. The
/// editor is on while [editorOn] says so, and always when there is none.
Future<ReportFrame Function()> pumpEditor(
  WidgetTester tester, {
  ReportFrame frame = ReportFrame.initial,
  img.Image? photo,
  bool buttonsOn = true,
  ValueNotifier<bool>? editorOn,
}) async {
  final shown = await shownPhoto(tester, photo ?? grid(columns: 5, rows: 4));
  var held = frame;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            void change(ReportFrame frame) => setState(() => held = frame);
            return Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: box.width,
                child: Column(
                  children: [
                    RepaintBoundary(
                      key: const Key('drawn'),
                      child: SizedBox.fromSize(
                        size: box,
                        child: ListenableBuilder(
                          listenable: editorOn ?? alwaysOn,
                          builder: (context, _) => ReportFrameEditor(
                            photo: shown,
                            frame: held,
                            onChanged: (editorOn ?? alwaysOn).value
                                ? change
                                : null,
                          ),
                        ),
                      ),
                    ),
                    ReportFrameButtons(
                      frame: held,
                      onChanged: buttonsOn ? change : null,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
  return () => held;
}

Finder buttonFor(String tooltip) => find.ancestor(
  of: find.byTooltip(tooltip),
  matching: find.byType(IconButton),
);

bool isOn(WidgetTester tester, String tooltip) =>
    tester.widget<IconButton>(buttonFor(tooltip)).onPressed != null;

/// The editor as it is drawn, pixel by pixel.
Future<Pixels> drawn(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('drawn')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    return Pixels.of(png.buffer.asUint8List());
  }))!;
}

void main() {
  group('what a finger takes hold of', () {
    // The frame of a new photo: from 32 to 288 across, 64 to 192 down.
    FrameGrip? grip(double x, double y, [ReportFrame? frame]) =>
        ReportFrameEditor.gripAt(
          Offset(x, y),
          box,
          frame ?? ReportFrame.initial,
        );

    test('the middle of the frame is the whole frame', () {
      expect(grip(160, 128), FrameGrip.inside);
      // Just past where an edge reaches in.
      expect(grip(32 + 25, 128), FrameGrip.inside);
      expect(grip(160, 192 - 25), FrameGrip.inside);
    });

    test('on an edge, and a little either side of it, is that edge', () {
      expect(grip(32, 128), FrameGrip.left);
      expect(grip(32 - 23, 128), FrameGrip.left);
      expect(grip(32 + 23, 128), FrameGrip.left);
      expect(grip(288, 128), FrameGrip.right);
      expect(grip(160, 64), FrameGrip.top);
      expect(grip(160, 64 - 23), FrameGrip.top);
      expect(grip(160, 192), FrameGrip.bottom);
      expect(grip(160, 192 + 23), FrameGrip.bottom);
    });

    test('each corner is 48dp to aim at (Q7)', () {
      for (final (corner, expected) in [
        (const Offset(32, 64), FrameGrip.topLeft),
        (const Offset(288, 64), FrameGrip.topRight),
        (const Offset(32, 192), FrameGrip.bottomLeft),
        (const Offset(288, 192), FrameGrip.bottomRight),
      ]) {
        for (final dx in [-23.0, 0.0, 23.0]) {
          for (final dy in [-23.0, 0.0, 23.0]) {
            expect(
              grip(corner.dx + dx, corner.dy + dy),
              expected,
              reason: '$expected, ($dx, $dy) from the corner',
            );
          }
        }
      }
      expect(ReportFrameEditor.reach * 2, minTapTarget);
    });

    test('away from the frame is nothing, so the page can scroll', () {
      expect(grip(32 - 25, 128), isNull);
      expect(grip(160, 64 - 25), isNull);
      expect(grip(160, 192 + 25), isNull);
      expect(grip(5, 5), isNull);
      expect(grip(160, 250), isNull);
    });

    test('the smallest frame still has a middle to move it by, and four '
        'corners', () {
      final rect = ReportFrameEditor.frameRect(box, smallest);
      expect(rect.width, closeTo(32, 1e-6));
      expect(rect.height, closeTo(25.6, 1e-6));

      expect(grip(rect.center.dx, rect.center.dy, smallest), FrameGrip.inside);
      expect(grip(rect.left - 10, rect.top - 10, smallest), FrameGrip.topLeft);
      expect(
        grip(rect.right + 10, rect.top - 10, smallest),
        FrameGrip.topRight,
      );
      expect(
        grip(rect.left - 10, rect.bottom + 10, smallest),
        FrameGrip.bottomLeft,
      );
      expect(
        grip(rect.right + 10, rect.bottom + 10, smallest),
        FrameGrip.bottomRight,
      );
    });

    test('a frame against the photo\'s edge is still held from inside it', () {
      final whole = ReportFrame(left: 0, top: 0, right: 1, bottom: 1);
      expect(grip(2, 2, whole), FrameGrip.topLeft);
      expect(grip(318, 254, whole), FrameGrip.bottomRight);
      expect(grip(2, 128, whole), FrameGrip.left);
      expect(grip(160, 128, whole), FrameGrip.inside);
    });
  });

  group('under fingers', () {
    testWidgets('the frame follows one finger: a second does not take it', (
      tester,
    ) async {
      final frame = await pumpEditor(tester);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      final first = await tester.startGesture(
        origin + const Offset(160, 128),
        pointer: 1,
      );
      final second = await tester.startGesture(
        origin + const Offset(288, 192),
        pointer: 2,
      );
      await second.moveBy(const Offset(-64, -64));
      await tester.pump();
      expect(frame(), ReportFrame.initial, reason: 'the second finger');

      await first.moveBy(const Offset(16, 0));
      await tester.pump();
      expect(frame(), frameNear(0.15, 0.25, 0.95, 0.75));

      await second.up();
      await first.moveBy(const Offset(16, 0));
      await tester.pump();
      expect(frame(), frameNear(0.2, 0.25, 1, 0.75), reason: 'still held');
      await first.up();
    });

    testWidgets('an edge stopped by the photo\'s edge follows the finger '
        'back at once', (tester) async {
      final frame = await pumpEditor(tester);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      final finger = await tester.startGesture(origin + const Offset(288, 128));
      // 64dp past the photo's right edge, which is 32dp away.
      await finger.moveBy(const Offset(96, 0));
      await tester.pump();
      expect(frame().right, 1);
      // Back by 64dp: the finger is on the photo's edge again, and so is
      // the frame's.
      await finger.moveBy(const Offset(-64, 0));
      await tester.pump();
      expect(frame().right, 1);
      await finger.moveBy(const Offset(-32, 0));
      await tester.pump();
      expect(frame(), frameNear(0.1, 0.25, 0.9, 0.75));
      await finger.up();
    });

    testWidgets('a touch the phone cancels lets go of the frame', (
      tester,
    ) async {
      final frame = await pumpEditor(tester);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      final cancelled = await tester.startGesture(
        origin + const Offset(160, 128),
      );
      await cancelled.cancel();

      await tester.dragFrom(
        origin + const Offset(32, 128),
        const Offset(32, 0),
      );
      await tester.pump();
      expect(frame(), frameNear(0.2, 0.25, 0.9, 0.75));
    });

    // From the review of PR #170 (finding 6): the screen turns the editor
    // off while the crop is made. Shutting out new touches was not enough.
    testWidgets('turned off, a finger already on the frame lets go of it, '
        'and does not take hold again when it is turned back on', (
      tester,
    ) async {
      final on = ValueNotifier(true);
      addTearDown(on.dispose);
      final frame = await pumpEditor(tester, editorOn: on);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      final finger = await tester.startGesture(origin + const Offset(160, 128));
      await finger.moveBy(const Offset(16, 0));
      await tester.pump();
      expect(frame(), frameNear(0.15, 0.25, 0.95, 0.75));

      on.value = false;
      await tester.pump();
      await finger.moveBy(const Offset(16, 32));
      await tester.pump();
      expect(frame(), frameNear(0.15, 0.25, 0.95, 0.75), reason: 'off');

      on.value = true;
      await tester.pump();
      await finger.moveBy(const Offset(-32, 32));
      await tester.pump();
      expect(frame(), frameNear(0.15, 0.25, 0.95, 0.75), reason: 'let go');
      await finger.up();

      // A new touch takes hold as before.
      await tester.dragFrom(
        origin + const Offset(160, 128),
        const Offset(-16, 0),
      );
      await tester.pump();
      expect(frame(), frameNear(0.1, 0.25, 0.9, 0.75));
    });

    testWidgets('turned off, no finger takes hold of the frame, and it is '
        'drawn as before', (tester) async {
      final on = ValueNotifier(false);
      addTearDown(on.dispose);
      final frame = await pumpEditor(tester, editorOn: on);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      await tester.dragFrom(
        origin + const Offset(160, 128),
        const Offset(32, 16),
      );
      await tester.dragFrom(
        origin + const Offset(288, 192),
        const Offset(-32, -32),
      );
      await tester.pump();

      expect(frame(), ReportFrame.initial);
      // Still the photo with the frame on it: dark outside, clear inside.
      final pixels = await drawn(tester);
      expect(pixels.at(160, 100), near(cellColour(2, 1)));
      expect(pixels.at(160, 20), isNot(near(cellColour(2, 0))));
    });

    testWidgets('a finger away from the frame changes nothing', (tester) async {
      final frame = await pumpEditor(tester);
      final origin = tester.getTopLeft(find.byType(ReportFrameEditor));

      await tester.dragFrom(
        origin + const Offset(160, 10),
        const Offset(40, 0),
      );
      await tester.pump();

      expect(frame(), ReportFrame.initial);
    });
  });

  group('how the frame is drawn (Q8)', () {
    testWidgets('outside it the photo is darkened and hatched; inside it is '
        'the photo', (tester) async {
      // A flat mid-grey photo, so every difference is the frame's drawing.
      final grey = img.Image(width: 320, height: 256);
      img.fill(grey, color: img.ColorRgb8(128, 128, 128));
      await pumpEditor(tester, photo: grey);

      final pixels = await drawn(tester);
      expect((pixels.width, pixels.height), (320, 256));

      // Inside the frame, clear of its line: the photo as it is.
      expect(pixels.at(160, 128), near((128, 128, 128), by: 3));
      expect(pixels.at(60, 90), near((128, 128, 128), by: 3));

      // Outside it, a row across the top: every pixel darker than the
      // photo, and not all alike, because of the hatching.
      final row = [for (var x = 4; x < 316; x++) pixels.at(x, 20).$1];
      expect(row.every((value) => value < 124), isTrue, reason: 'darkened');
      expect(row.where((value) => value < 70), isNotEmpty, reason: 'shade');
      expect(row.where((value) => value > 90), isNotEmpty, reason: 'hatch');
    });

    testWidgets('its line is light with a dark edge, so it shows on a white '
        'page and on a dark table', (tester) async {
      for (final shade in [250, 10]) {
        final flat = img.Image(width: 320, height: 256);
        img.fill(flat, color: img.ColorRgb8(shade, shade, shade));
        await pumpEditor(tester, photo: flat);
        final pixels = await drawn(tester);

        // Down through the top line, a quarter of the way along it, clear
        // of the corner brackets and the bar in the middle.
        final column = [for (var y = 58; y <= 70; y++) pixels.at(100, y).$1];
        expect(
          column.where((value) => value > 240),
          isNotEmpty,
          reason: 'a light line on a photo of shade $shade',
        );
        expect(
          column.where((value) => value < 60),
          isNotEmpty,
          reason: 'a dark edge on a photo of shade $shade',
        );
      }
    });

    testWidgets('each corner has a bracket, heavier than the line', (
      tester,
    ) async {
      final grey = img.Image(width: 320, height: 256);
      img.fill(grey, color: img.ColorRgb8(128, 128, 128));
      await pumpEditor(tester, photo: grey);
      final pixels = await drawn(tester);

      int light(int x, {required int around}) => [
        for (var y = around - 8; y <= around + 8; y++)
          if (pixels.at(x, y).$1 > 240) y,
      ].length;

      // Across the top line: 10dp from the corner the bracket is on it,
      // and it is thicker there than the plain line further along.
      expect(light(42, around: 64), greaterThan(light(100, around: 64)));
      expect(light(278, around: 64), greaterThan(light(100, around: 64)));
      expect(light(42, around: 192), greaterThan(light(100, around: 192)));
      expect(light(278, around: 192), greaterThan(light(100, around: 192)));
    });
  });

  group('the buttons (Q7)', () {
    testWidgets('each one moves the frame or an edge one step', (tester) async {
      for (final (tooltip, expected) in [
        (english.report_frame_left, frameNear(0.05, 0.25, 0.85, 0.75)),
        (english.report_frame_right, frameNear(0.15, 0.25, 0.95, 0.75)),
        (english.report_frame_up, frameNear(0.1, 0.2, 0.9, 0.7)),
        (english.report_frame_down, frameNear(0.1, 0.3, 0.9, 0.8)),
        (english.report_frame_wider, frameNear(0.1, 0.25, 0.95, 0.75)),
        (english.report_frame_narrower, frameNear(0.1, 0.25, 0.85, 0.75)),
        (english.report_frame_taller, frameNear(0.1, 0.25, 0.9, 0.8)),
        (english.report_frame_shorter, frameNear(0.1, 0.25, 0.9, 0.7)),
      ]) {
        final frame = await pumpEditor(tester);
        await tester.tap(find.byTooltip(tooltip));
        await tester.pump();
        expect(frame(), expected, reason: tooltip);
        // Take the tooltip's timer with the page.
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('each says what it does, to a screen reader too', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpEditor(tester);

      for (final tooltip in [
        english.report_frame_left,
        english.report_frame_right,
        english.report_frame_up,
        english.report_frame_down,
        english.report_frame_wider,
        english.report_frame_narrower,
        english.report_frame_taller,
        english.report_frame_shorter,
      ]) {
        expect(buttonFor(tooltip), findsOneWidget, reason: tooltip);
        final node = tester.getSemantics(find.byTooltip(tooltip));
        expect('${node.label}${node.tooltip}', tooltip);
      }
      expect(find.text(english.report_frame_move), findsOneWidget);
      expect(find.text(english.report_frame_size), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('each is at least 48dp each way on a phone 360dp wide', (
      tester,
    ) async {
      await pumpEditor(tester);

      final buttons = find.byType(IconButton);
      expect(buttons, findsNWidgets(8));
      for (final element in buttons.evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.width, greaterThanOrEqualTo(minTapTarget));
        expect(size.height, greaterThanOrEqualTo(minTapTarget));
      }
    });

    testWidgets('a button that would change nothing is off', (tester) async {
      // Against the top left corner, and as small as a frame gets.
      await pumpEditor(
        tester,
        frame: ReportFrame(
          left: 0,
          top: 0,
          right: ReportFrame.minSide,
          bottom: ReportFrame.minSide,
        ),
      );
      expect(isOn(tester, english.report_frame_left), isFalse);
      expect(isOn(tester, english.report_frame_up), isFalse);
      expect(isOn(tester, english.report_frame_narrower), isFalse);
      expect(isOn(tester, english.report_frame_shorter), isFalse);
      expect(isOn(tester, english.report_frame_right), isTrue);
      expect(isOn(tester, english.report_frame_down), isTrue);
      expect(isOn(tester, english.report_frame_wider), isTrue);
      expect(isOn(tester, english.report_frame_taller), isTrue);

      // The whole photo.
      await pumpEditor(
        tester,
        frame: ReportFrame(left: 0, top: 0, right: 1, bottom: 1),
      );
      for (final off in [
        english.report_frame_left,
        english.report_frame_right,
        english.report_frame_up,
        english.report_frame_down,
        english.report_frame_wider,
        english.report_frame_taller,
      ]) {
        expect(isOn(tester, off), isFalse, reason: off);
      }
      expect(isOn(tester, english.report_frame_narrower), isTrue);
      expect(isOn(tester, english.report_frame_shorter), isTrue);
    });

    testWidgets('wider and taller use the other side when one is against '
        'the photo\'s edge', (tester) async {
      final frame = await pumpEditor(
        tester,
        frame: ReportFrame(left: 0.5, top: 0.5, right: 1, bottom: 1),
      );

      await tester.tap(find.byTooltip(english.report_frame_wider));
      await tester.pump();
      await tester.tap(find.byTooltip(english.report_frame_taller));
      await tester.pump();

      expect(frame(), frameNear(0.45, 0.45, 1, 1));
    });

    testWidgets('all are off while the crop is being made', (tester) async {
      await pumpEditor(tester, buttonsOn: false);

      for (final element in find.byType(IconButton).evaluate()) {
        expect((element.widget as IconButton).onPressed, isNull);
      }
    });
  });
}
