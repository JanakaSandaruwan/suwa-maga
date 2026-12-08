import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/features/report/report_crop_view.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:suwa_maga/report/report_crop.dart';

import 'report_test_support.dart';

// T75 (#165), from the review of PR #170 (finding 3): the picture of what
// will be sent can be made bigger, to read whether a name is in it, by two
// fingers and by buttons, and dragged about when it is bigger.
//
// The picture here is made up: four cells by four, each its own colour and
// 80dp square in a box 320dp each way, so which cell is drawn at a point of
// the box says how large the picture is and which part of it shows.

const box = Size(320, 320);
const cells = 4;

/// How far down the page the picture's box starts.
const above = 120.0;

final english = lookupAppLocalizations(const Locale('en'));

/// The view and its buttons on a page that scrolls, as on the check step.
Future<ReportCropZoom> pumpView(WidgetTester tester) async {
  final picture = (await tester.runAsync(
    () => decodeReportPhoto(
      pngOf(grid(columns: cells, rows: cells, cell: 80)),
      maxSide: 1600,
    ),
  ))!;
  addTearDown(picture.dispose);
  final zoom = ReportCropZoom();
  addTearDown(zoom.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: box.width,
              child: Column(
                children: [
                  const SizedBox(height: above),
                  SizedBox.fromSize(
                    size: box,
                    child: ReportCropView(
                      zoom: zoom,
                      child: RawImage(image: picture, fit: BoxFit.fill),
                    ),
                  ),
                  ReportCropZoomButtons(zoom: zoom),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return zoom;
}

/// The colour of the cell that should be at [x] and [y] of the box, with
/// the picture [scale] times its box and [centre] in the middle.
Rgb cellAt(double x, double y, {required double scale, Offset? centre}) {
  final middle = centre ?? const Offset(0.5, 0.5);
  final across = middle.dx + (x - box.width / 2) / (box.width * scale);
  final down = middle.dy + (y - box.height / 2) / (box.height * scale);
  return cellColour((across * cells).floor(), (down * cells).floor());
}

/// Expects the box to show the picture [scale] times its box with [centre]
/// in the middle: at a point near each corner, and in the middle of each
/// quarter, the cell drawn is the one that belongs there.
Future<void> expectShows(
  WidgetTester tester, {
  required double scale,
  Offset? centre,
}) async {
  await tester.pump();
  final pixels = await checkPictureAsDrawn(tester);
  expect((pixels.width, pixels.height), (320, 320));
  for (final (x, y) in [
    (10, 10),
    (310, 10),
    (10, 310),
    (310, 310),
    (90, 90),
    (230, 90),
    (90, 230),
    (230, 230),
  ]) {
    expect(
      pixels.at(x, y),
      near(cellAt(x.toDouble(), y.toDouble(), scale: scale, centre: centre)),
      reason: 'at $x, $y',
    );
  }
}

/// A point of the box, on the screen.
Offset inBox(WidgetTester tester, double x, double y) =>
    tester.getTopLeft(find.byType(ReportCropView)) + Offset(x, y);

ScrollPosition page(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

bool isOn(WidgetTester tester, String tooltip) =>
    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

/// Two fingers land on the box, [from] either side of the middle of its
/// width and [y] down it, and move to [to] either side: apart to enlarge.
/// With [upAndDown] they are one above the other instead, [from] and then
/// [to] above and below the box's middle: the way a page scrolls.
Future<void> pinch(
  WidgetTester tester, {
  required double from,
  required double to,
  double y = 160,
  bool upAndDown = false,
}) async {
  Offset place(double off) =>
      upAndDown ? inBox(tester, 160, 160 + off) : inBox(tester, 160 + off, y);
  final left = await tester.startGesture(place(-from), pointer: 7);
  final right = await tester.startGesture(place(from), pointer: 8);
  await tester.pump();
  // In small steps, one finger and then the other, as a test must. What
  // the fingers hold is taken at the first movement, when one finger has
  // moved and the other has not, so the point between them is out by half
  // of one step: the steps are small to keep that under 3dp.
  const steps = 8;
  for (var step = 1; step <= steps; step++) {
    final now = from + (to - from) * step / steps;
    await left.moveTo(place(-now));
    await right.moveTo(place(now));
    await tester.pump();
  }
  await left.up();
  await right.up();
  await tester.pump();
}

void main() {
  group('the size the picture is drawn', () {
    test('is never smaller than its box nor more than four times it', () {
      final zoom = ReportCropZoom();
      addTearDown(zoom.dispose);
      expect((zoom.scale, zoom.centre), (1, const Offset(0.5, 0.5)));

      zoom.show(scale: 0.2, centre: const Offset(0.5, 0.5));
      expect(zoom.scale, 1);
      zoom.show(scale: 40, centre: const Offset(0.5, 0.5));
      expect(zoom.scale, ReportCropZoom.most);
      expect(ReportCropZoom.most, 4);
    });

    test('never shows past an edge of the picture', () {
      final zoom = ReportCropZoom();
      addTearDown(zoom.dispose);

      // At twice the size half the picture shows, so its middle can be
      // from a quarter to three quarters of the way across and down.
      zoom.show(scale: 2, centre: Offset.zero);
      expect(zoom.centre, const Offset(0.25, 0.25));
      zoom.show(scale: 2, centre: const Offset(1, 1));
      expect(zoom.centre, const Offset(0.75, 0.75));
      // And made smaller again, it is all there is to show.
      zoom.show(scale: 1, centre: const Offset(0.9, 0.1));
      expect(zoom.centre, const Offset(0.5, 0.5));
    });

    test('tells whoever draws by it when it changes, and only then', () {
      final zoom = ReportCropZoom();
      addTearDown(zoom.dispose);
      var told = 0;
      zoom.addListener(() => told++);

      zoom.bigger();
      expect((zoom.scale, told), (2, 1));
      zoom.bigger();
      expect((zoom.scale, told), (4, 2));
      zoom.bigger();
      expect((zoom.scale, told), (4, 2), reason: 'already the largest');
      zoom.reset();
      expect((zoom.scale, zoom.centre, told), (1, const Offset(0.5, 0.5), 3));
      zoom.smaller();
      expect(told, 3, reason: 'already whole');
    });
  });

  group('by the buttons', () {
    testWidgets('the whole picture is in its box to begin with, and only '
        '"bigger" is on', (tester) async {
      final zoom = await pumpView(tester);

      expect(zoom.scale, 1);
      await expectShows(tester, scale: 1);
      expect(isOn(tester, english.report_check_bigger), isTrue);
      expect(isOn(tester, english.report_check_smaller), isFalse);
    });

    testWidgets('"bigger" draws it twice as big about its middle, then four '
        'times, then is off', (tester) async {
      final zoom = await pumpView(tester);

      await tester.tap(find.byTooltip(english.report_check_bigger));
      expect(zoom.scale, 2);
      await expectShows(tester, scale: 2);
      expect(isOn(tester, english.report_check_smaller), isTrue);

      await tester.tap(find.byTooltip(english.report_check_bigger));
      expect(zoom.scale, 4);
      await expectShows(tester, scale: 4);
      expect(isOn(tester, english.report_check_bigger), isFalse);
    });

    testWidgets('"smaller" halves it, back to the whole picture, then is '
        'off', (tester) async {
      final zoom = await pumpView(tester);
      await tester.tap(find.byTooltip(english.report_check_bigger));
      await tester.tap(find.byTooltip(english.report_check_bigger));
      await tester.pump();

      await tester.tap(find.byTooltip(english.report_check_smaller));
      expect(zoom.scale, 2);
      await expectShows(tester, scale: 2);

      await tester.tap(find.byTooltip(english.report_check_smaller));
      expect(zoom.scale, 1);
      await expectShows(tester, scale: 1);
      expect(isOn(tester, english.report_check_smaller), isFalse);
    });

    testWidgets('each button is at least 48dp each way and says what it '
        'does to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpView(tester);

      for (final tooltip in [
        english.report_check_bigger,
        english.report_check_smaller,
      ]) {
        final size = tester.getSize(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(IconButton),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: tooltip);
        expect(size.height, greaterThanOrEqualTo(48), reason: tooltip);
        final node = tester.getSemantics(find.byTooltip(tooltip));
        expect('${node.label}${node.tooltip}', contains(tooltip));
      }
      handle.dispose();
    });
  });

  group('under fingers', () {
    testWidgets('two fingers pulled apart make it bigger, about the point '
        'between them', (tester) async {
      final zoom = await pumpView(tester);

      // From 80dp apart to 160dp apart, about the middle of the box.
      await pinch(tester, from: 40, to: 80);

      expect(zoom.scale, closeTo(2, 0.01));
      expect(zoom.centre.dx, closeTo(0.5, 0.01));
      expect(zoom.centre.dy, closeTo(0.5, 0.01));
      await expectShows(tester, scale: 2);
      expect(page(tester).pixels, 0, reason: 'the page stayed where it was');
    });

    testWidgets('two fingers pulled apart up and down the page make it '
        'bigger too, and the page stays where it is', (tester) async {
      final zoom = await pumpView(tester);

      await pinch(tester, from: 40, to: 80, upAndDown: true);

      expect(zoom.scale, closeTo(2, 0.01));
      await expectShows(tester, scale: 2);
      expect(page(tester).pixels, 0, reason: 'the page stayed where it was');
    });

    testWidgets('two fingers pulled apart away from the middle keep what '
        'was between them between them', (tester) async {
      final zoom = await pumpView(tester);

      // Between the fingers: 160 across and 80 down, which is the middle
      // of the picture's width and a quarter of the way down it.
      await pinch(tester, from: 40, to: 80, y: 80);

      expect(zoom.scale, closeTo(2, 0.01));
      // At twice the size that point is still 80dp down the box, so the
      // middle of the box is 80dp, an eighth of the picture, below it.
      expect(zoom.centre.dx, closeTo(0.5, 0.01));
      expect(zoom.centre.dy, closeTo(0.375, 0.01));
      await expectShows(tester, scale: 2, centre: const Offset(0.5, 0.375));
    });

    testWidgets('two fingers pushed together make it smaller again, and no '
        'smaller than its box', (tester) async {
      final zoom = await pumpView(tester);
      zoom.show(scale: 4, centre: const Offset(0.5, 0.5));
      await tester.pump();

      await pinch(tester, from: 120, to: 60);
      expect(zoom.scale, closeTo(2, 0.01));

      await pinch(tester, from: 120, to: 12);
      expect(zoom.scale, 1);
      await expectShows(tester, scale: 1);
    });

    testWidgets('one finger drags a bigger picture about, and the page '
        'stays where it is', (tester) async {
      final zoom = await pumpView(tester);
      await tester.tap(find.byTooltip(english.report_check_bigger));
      await tester.pump();

      // Up and to the left by 80dp: at twice the size that is an eighth of
      // the picture each way, so what was below and right comes into view.
      await tester.dragFrom(inBox(tester, 200, 200), const Offset(-80, -80));
      await tester.pump();

      expect(zoom.scale, 2);
      expect(zoom.centre.dx, closeTo(0.625, 0.01));
      expect(zoom.centre.dy, closeTo(0.625, 0.01));
      await expectShows(tester, scale: 2, centre: const Offset(0.625, 0.625));
      expect(page(tester).pixels, 0, reason: 'the page stayed where it was');
    });

    testWidgets('a bigger picture stops at its own edge', (tester) async {
      final zoom = await pumpView(tester);
      await tester.tap(find.byTooltip(english.report_check_bigger));
      await tester.pump();

      await tester.dragFrom(inBox(tester, 200, 200), const Offset(-150, 0));
      await tester.dragFrom(inBox(tester, 200, 200), const Offset(-150, 0));
      await tester.pump();

      expect(zoom.centre, const Offset(0.75, 0.5));
      await expectShows(tester, scale: 2, centre: const Offset(0.75, 0.5));
    });

    testWidgets('one finger on the picture at its own size moves the page, '
        'not the picture', (tester) async {
      final zoom = await pumpView(tester);

      await tester.dragFrom(inBox(tester, 160, 200), const Offset(0, -80));
      await tester.pump();

      expect(page(tester).pixels, greaterThan(0), reason: 'the page moved');
      expect((zoom.scale, zoom.centre), (1, const Offset(0.5, 0.5)));
    });

    testWidgets('the page still scrolls from outside a bigger picture', (
      tester,
    ) async {
      final zoom = await pumpView(tester);
      await tester.tap(find.byTooltip(english.report_check_bigger));
      await tester.pump();
      final centre = zoom.centre;

      // On the page above the picture's box.
      await tester.dragFrom(const Offset(160, 100), const Offset(0, -80));
      await tester.pump();

      expect(page(tester).pixels, greaterThan(0));
      expect((zoom.scale, zoom.centre), (2, centre));
    });
  });
}
