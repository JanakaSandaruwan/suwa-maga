import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/language/language_button.dart';
import 'package:suwa_maga/features/report/report_frame_editor.dart';
import 'package:suwa_maga/features/report/report_photo_screen.dart';
import 'package:suwa_maga/features/report/report_photo_source.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:suwa_maga/report/report_frame.dart';

import 'report_test_support.dart';

// T75 (#165): the screen takes a photo, lets the patient frame the results,
// shows the crop function's own output, and hands back that crop or nothing.
// Every photo is made up (made_up_photo.dart) and every camera is a fake
// that writes real files, so a test can see that none is left.

final english = lookupAppLocalizations(const Locale('en'));

/// A made-up photo five cells by four, 100 pixels each, as a PNG.
Uint8List photo() => pngOf(grid(columns: 5, rows: 4));

/// Opens the screen and takes the photo of [source]'s camera, as far as the
/// frame step.
Future<Opened> takePhotoFrom(
  WidgetTester tester,
  ReportPhotoSource source, {
  Size size = const Size(390, 844),
}) async {
  final opened = await pumpHost(tester, source, size: size);
  await scrollToAndTap(tester, find.text(english.report_take_photo));
  await pumpUntil(tester, find.byType(ReportFrameEditor));
  return opened;
}

Future<Opened> takePhoto(WidgetTester tester, FakePhotoPicker picker) =>
    takePhotoFrom(tester, sourceFor(picker));

/// From the frame step to the check step.
Future<void> showCrop(WidgetTester tester) async {
  await scrollToAndTap(tester, find.text(english.report_show_crop));
  await pumpUntil(tester, find.text(english.report_check_title));
}

/// The phone's own back: the gesture, or the button under the screen.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// The box the photo is drawn in.
Rect photoBox(WidgetTester tester) =>
    tester.getRect(find.byType(ReportFrameEditor));

bool wiped(Uint8List bytes) => bytes.every((byte) => byte == 0);

void main() {
  late FakePhone storage;

  setUp(() => storage = FakePhone());

  group('the photo, the frame and the crop', () {
    testWidgets('a photo is taken, framed, shown as it will be sent, and '
        'handed back as the crop', (tester) async {
      final picker = FakePhotoPicker(storage, photo: photo());
      final opened = await takePhoto(tester, picker);

      // The camera was opened, and the file it wrote is gone already.
      expect(picker.picks, [PhotoFrom.camera]);
      expect(storage.left, isEmpty);
      // The frame starts over the middle, with the words to keep the name
      // out of it.
      expect(frameOnScreen(tester), ReportFrame.initial);
      expect(find.text(english.report_frame_title), findsOneWidget);
      expect(find.text(english.report_frame_keep_out), findsOneWidget);

      await scrollToAndTap(tester, find.text(english.report_show_crop));
      // The crop is being made: the patient is told, and cannot ask twice.
      expect(find.text(english.report_working), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, english.report_show_crop),
            )
            .onPressed,
        isNull,
      );
      await pumpUntil(tester, find.text(english.report_check_title));

      // What is drawn is the crop's own bytes, not the photo.
      final drawn = tester.widget<Image>(find.byType(Image)).image;
      expect(drawn, isA<MemoryImage>());
      final shown = (drawn as MemoryImage).bytes;
      expect(find.byType(ReportFrameEditor), findsNothing);
      expect(find.byType(RawImage), findsOneWidget, reason: 'the crop only');
      expect(find.text(english.report_check_note), findsOneWidget);
      expect(opened.results, isEmpty, reason: 'nothing handed back yet');

      await scrollToAndTap(tester, find.text(english.report_use));
      await tester.pumpAndSettle();

      expect(find.byType(ReportPhotoScreen), findsNothing);
      final crop = opened.results.single!;
      expect(identical(crop.bytes, shown), isTrue);
      // And it is the framed part of the photo: four fifths of its width
      // and half its height, from the middle.
      expect((crop.width, crop.height), (400, 200));
      final pixels = (await tester.runAsync(() => Pixels.of(crop.bytes)))!;
      expect((pixels.width, pixels.height), (400, 200));
      expect(pixels.at(20, 50), near(cellColour(0, 1)));
      expect(pixels.at(380, 150), near(cellColour(4, 2)));
      expect(storage.left, isEmpty);
    });

    testWidgets('a photo is chosen from the phone\'s photos instead', (
      tester,
    ) async {
      final picker = FakePhotoPicker(storage, photo: photo());
      await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.text(english.report_choose_photo));
      await pumpUntil(tester, find.byType(ReportFrameEditor));

      expect(picker.picks, [PhotoFrom.library]);
      // The copy the picker made, and the folder it made for it, are gone.
      expect(storage.left, isEmpty);
    });

    testWidgets('the crop is of the frame as the patient left it', (
      tester,
    ) async {
      final picker = FakePhotoPicker(storage, photo: photo());
      final opened = await takePhoto(tester, picker);

      // Two steps left, to the photo's edge, and one step taller.
      for (final button in [
        english.report_frame_left,
        english.report_frame_left,
        english.report_frame_taller,
      ]) {
        await scrollToAndTap(tester, find.byTooltip(button));
      }
      expect(frameOnScreen(tester), frameNear(0, 0.25, 0.8, 0.8));

      await showCrop(tester);
      await scrollToAndTap(tester, find.text(english.report_use));
      await tester.pumpAndSettle();

      final crop = opened.results.single!;
      expect((crop.width, crop.height), (400, 220));
      final pixels = (await tester.runAsync(() => Pixels.of(crop.bytes)))!;
      expect(pixels.at(20, 50), near(cellColour(0, 1)));
      expect(pixels.at(380, 210), near(cellColour(3, 3)));
    });
  });

  group('the frame under a finger', () {
    testWidgets('a finger inside the frame moves it whole', (tester) async {
      await takePhoto(tester, FakePhotoPicker(storage, photo: photo()));
      final box = photoBox(tester);

      await tester.dragFrom(
        pointIn(box, 0.5, 0.5),
        Offset(box.width * 0.1, box.height * 0.1),
      );
      await tester.pump();

      expect(frameOnScreen(tester), frameNear(0.2, 0.35, 1, 0.85));
    });

    testWidgets('a finger on a corner moves that corner only', (tester) async {
      await takePhoto(tester, FakePhotoPicker(storage, photo: photo()));
      final box = photoBox(tester);

      await tester.dragFrom(
        pointIn(box, 0.9, 0.75),
        Offset(-box.width * 0.2, -box.height * 0.1),
      );
      await tester.pump();

      expect(frameOnScreen(tester), frameNear(0.1, 0.25, 0.7, 0.65));
    });

    testWidgets('a finger on an edge moves that edge only', (tester) async {
      await takePhoto(tester, FakePhotoPicker(storage, photo: photo()));
      final box = photoBox(tester);

      await tester.dragFrom(
        pointIn(box, 0.1, 0.5),
        Offset(box.width * 0.05, box.height * 0.2),
      );
      await tester.pump();

      expect(frameOnScreen(tester), frameNear(0.15, 0.25, 0.9, 0.75));
    });

    testWidgets('the frame stops at its smallest and at the photo\'s edge', (
      tester,
    ) async {
      await takePhoto(tester, FakePhotoPicker(storage, photo: photo()));
      final box = photoBox(tester);

      // The right edge dragged past the left one.
      await tester.dragFrom(
        pointIn(box, 0.9, 0.5),
        Offset(-box.width * 0.95, 0),
      );
      await tester.pump();
      expect(
        frameOnScreen(tester),
        frameNear(0.1, 0.25, 0.1 + ReportFrame.minSide, 0.75),
      );

      // The whole frame dragged off the photo's bottom right corner.
      await tester.dragFrom(pointIn(box, 0.15, 0.5), Offset(box.width, 900));
      await tester.pump();
      expect(
        frameOnScreen(tester),
        frameNear(1 - ReportFrame.minSide, 0.5, 1, 1),
      );
    });

    testWidgets('on a small phone, a finger on the frame moves the frame and '
        'not the page; a finger on the rest of the photo moves the page', (
      tester,
    ) async {
      await takePhotoFrom(
        tester,
        sourceFor(FakePhotoPicker(storage, photo: photo())),
        size: phone,
      );
      await tester.ensureVisible(find.byType(ReportFrameEditor));
      await tester.pump();
      final position = pagePosition(tester);
      expect(position.maxScrollExtent, greaterThan(0), reason: 'it scrolls');
      // Whichever way the page has room to go.
      final up = position.pixels < position.maxScrollExtent - 40;
      final drag = Offset(0, up ? -40 : 40);
      final box = photoBox(tester);
      final before = position.pixels;

      // On the frame: the frame goes with the finger, the page stays.
      await tester.dragFrom(pointIn(box, 0.5, 0.5), drag);
      await tester.pump();
      expect(position.pixels, before);
      expect(frameOnScreen(tester), isNot(ReportFrame.initial));
      final moved = frameOnScreen(tester);

      // On the shaded part, well away from the frame: the other way round.
      final shaded = pointIn(box, 0.5, up ? 0.97 : 0.03);
      expect(
        ReportFrameEditor.gripAt(shaded - box.topLeft, box.size, moved),
        isNull,
      );
      await tester.dragFrom(shaded, drag);
      await tester.pump();
      expect(position.pixels, isNot(before));
      expect(frameOnScreen(tester), moved);
    });
  });

  group('leaving hands back nothing', () {
    testWidgets('back from the first step closes the screen with nothing', (
      tester,
    ) async {
      final picker = FakePhotoPicker(storage, photo: photo());
      final opened = await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(ReportPhotoScreen), findsNothing);
      expect(opened.results, [null]);
      expect(picker.picks, isEmpty);
    });

    testWidgets('the phone\'s back goes one step back each time, then closes '
        'the screen with nothing, the photo wiped', (tester) async {
      final source = RememberingSource(
        FakePhotoPicker(storage, photo: photo()),
      );
      final opened = await takePhotoFrom(tester, source);
      await showCrop(tester);
      expect(wiped(source.handed.single), isFalse);

      // From the check to the frame, which is where it was left.
      await systemBack(tester);
      expect(find.text(english.report_check_title), findsNothing);
      expect(frameOnScreen(tester), ReportFrame.initial);
      expect(wiped(source.handed.single), isFalse, reason: 'still framing');

      // From the frame to the first step: the photo is let go of.
      await systemBack(tester);
      expect(find.byType(ReportFrameEditor), findsNothing);
      expect(find.text(english.report_take_photo), findsOneWidget);
      expect(wiped(source.handed.single), isTrue);
      expect(opened.results, isEmpty, reason: 'the screen is still open');

      // From the first step, out.
      await systemBack(tester);
      expect(find.byType(ReportPhotoScreen), findsNothing);
      expect(opened.results, [null]);
      expect(storage.left, isEmpty);
    });

    testWidgets('the arrow in the app bar goes one step back too', (
      tester,
    ) async {
      final opened = await takePhoto(
        tester,
        FakePhotoPicker(storage, photo: photo()),
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(ReportPhotoScreen), findsOneWidget);
      expect(find.text(english.report_take_photo), findsOneWidget);
      expect(opened.results, isEmpty);
    });

    testWidgets('"Change the frame" goes back to the frame as it was, and '
        'the crop is made again from it', (tester) async {
      final opened = await takePhoto(
        tester,
        FakePhotoPicker(storage, photo: photo()),
      );
      await scrollToAndTap(tester, find.byTooltip(english.report_frame_right));
      final framed = frameOnScreen(tester);
      await showCrop(tester);

      await scrollToAndTap(tester, find.text(english.report_change_frame));
      await tester.pumpAndSettle();

      expect(frameOnScreen(tester), framed);
      expect(opened.results, isEmpty);

      // Narrower now, and the next crop is the narrower one.
      await scrollToAndTap(
        tester,
        find.byTooltip(english.report_frame_narrower),
      );
      await showCrop(tester);
      await scrollToAndTap(tester, find.text(english.report_use));
      await tester.pumpAndSettle();
      expect(opened.results.single!.width, 375);
    });

    testWidgets('"Use another photo" lets go of this one and starts the '
        'frame afresh on the next', (tester) async {
      final picker = FakePhotoPicker(storage, photo: photo());
      final source = RememberingSource(picker);
      await takePhotoFrom(tester, source);
      await scrollToAndTap(tester, find.byTooltip(english.report_frame_up));
      expect(frameOnScreen(tester), isNot(ReportFrame.initial));

      await scrollToAndTap(tester, find.text(english.report_another_photo));
      await tester.pumpAndSettle();

      expect(find.byType(ReportFrameEditor), findsNothing);
      expect(wiped(source.handed.single), isTrue);

      await tester.tap(find.text(english.report_choose_photo));
      await pumpUntil(tester, find.byType(ReportFrameEditor));
      expect(picker.picks, [PhotoFrom.camera, PhotoFrom.library]);
      expect(frameOnScreen(tester), ReportFrame.initial);
      expect(wiped(source.handed.last), isFalse);
      expect(storage.left, isEmpty);
    });

    testWidgets('using the crop wipes the photo and keeps the crop', (
      tester,
    ) async {
      final source = RememberingSource(
        FakePhotoPicker(storage, photo: photo()),
      );
      final opened = await takePhotoFrom(tester, source);
      await showCrop(tester);

      await scrollToAndTap(tester, find.text(english.report_use));
      await tester.pumpAndSettle();

      expect(wiped(source.handed.single), isTrue);
      final crop = opened.results.single!;
      expect(crop.bytes.sublist(0, 2), [0xFF, 0xD8], reason: 'still a JPEG');
    });

    testWidgets('a screen closed while the camera is open hands back '
        'nothing, and the photo that comes back is deleted', (tester) async {
      final gate = Completer<void>();
      final picker = FakePhotoPicker(storage, photo: photo(), gate: gate);
      final source = RememberingSource(picker);
      final opened = await pumpHost(tester, source);
      await tester.tap(find.text(english.report_take_photo));
      await tester.pump();
      expect(storage.left, hasLength(1), reason: 'the camera\'s own file');

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(opened.results, [null]);

      gate.complete();
      await tester.pumpAndSettle();

      expect(storage.left, isEmpty);
      expect(source.handed, isEmpty, reason: 'never read');
      expect(tester.takeException(), isNull);
    });
  });

  group('when no photo comes back', () {
    testWidgets('backing out of the camera says nothing and leaves nothing', (
      tester,
    ) async {
      final picker = FakePhotoPicker(storage);
      final opened = await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.text(english.report_take_photo));
      await tester.pumpAndSettle();

      expect(picker.picks, [PhotoFrom.camera]);
      expect(find.byType(ReportFrameEditor), findsNothing);
      expect(find.text(english.report_camera_refused), findsNothing);
      expect(find.text(english.report_photo_failed), findsNothing);
      expect(find.text(english.report_working), findsNothing);
      // The empty file the plugin made for the camera is gone.
      expect(storage.left, isEmpty);
      expect(opened.results, isEmpty);

      // And the patient can try again.
      picker.photo = photo();
      await tester.tap(find.text(english.report_take_photo));
      await pumpUntil(tester, find.byType(ReportFrameEditor));
    });

    testWidgets('a refused camera is said in words, and choosing a photo '
        'still works', (tester) async {
      final picker = FakePhotoPicker(storage, error: const CameraRefused());
      await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.text(english.report_take_photo));
      await tester.pumpAndSettle();

      expect(find.text(english.report_camera_refused), findsOneWidget);
      expect(storage.left, isEmpty);

      picker
        ..error = null
        ..photo = photo();
      await tester.tap(find.text(english.report_choose_photo));
      await pumpUntil(tester, find.byType(ReportFrameEditor));
      expect(find.text(english.report_camera_refused), findsNothing);
    });

    testWidgets('a camera that fails is said in words', (tester) async {
      final picker = FakePhotoPicker(
        storage,
        error: PlatformException(code: 'no_available_camera'),
      );
      await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.text(english.report_take_photo));
      await tester.pumpAndSettle();

      expect(find.text(english.report_photo_failed), findsOneWidget);
      expect(find.text(english.report_camera_refused), findsNothing);
      expect(storage.left, isEmpty);
    });

    testWidgets('a file that is not a picture is said in words, deleted, '
        'and wiped', (tester) async {
      final picker = FakePhotoPicker(
        storage,
        photo: Uint8List.fromList(List.filled(64, 7)),
      );
      final source = RememberingSource(picker);
      await pumpHost(tester, source);

      await tester.tap(find.text(english.report_choose_photo));
      await pumpUntil(tester, find.text(english.report_photo_failed));

      expect(find.byType(ReportFrameEditor), findsNothing);
      expect(storage.left, isEmpty);
      expect(wiped(source.handed.single), isTrue);
    });

    testWidgets('while the camera is open nothing else can be started', (
      tester,
    ) async {
      final gate = Completer<void>();
      final picker = FakePhotoPicker(storage, photo: photo(), gate: gate);
      await pumpHost(tester, sourceFor(picker));

      await tester.tap(find.text(english.report_take_photo));
      await tester.pump();
      await tester.tap(find.text(english.report_choose_photo));
      await tester.tap(find.text(english.report_take_photo));
      await tester.pump();

      expect(picker.picks, [PhotoFrom.camera]);
      gate.complete();
      await pumpUntil(tester, find.byType(ReportFrameEditor));
    });
  });

  testWidgets('opening the screen deletes what a killed app left behind', (
    tester,
  ) async {
    final picker = FakePhotoPicker(storage, photo: photo());
    picker
      ..leave(PhotoFrom.camera, [1, 2, 3])
      ..leave(PhotoFrom.library, [4, 5, 6]);
    expect(storage.left, hasLength(3), reason: 'two files and a folder');

    await pumpHost(tester, sourceFor(picker));

    expect(picker.lostCalls, 1);
    expect(storage.left, isEmpty);
  });

  testWidgets('the picture of the crop is let go of with the crop: Flutter '
      'keeps none of it after the step, or after the screen', (tester) async {
    final opened = await takePhoto(
      tester,
      FakePhotoPicker(storage, photo: photo()),
    );
    await showCrop(tester);
    final first = tester.widget<Image>(find.byType(Image)).image;
    expect(imageCache.containsKey(first), isTrue, reason: 'while it is drawn');

    await scrollToAndTap(tester, find.text(english.report_change_frame));
    await tester.pumpAndSettle();
    expect(imageCache.containsKey(first), isFalse);

    await showCrop(tester);
    final second = tester.widget<Image>(find.byType(Image)).image;
    expect(imageCache.containsKey(second), isTrue);
    await scrollToAndTap(tester, find.text(english.report_use));
    await tester.pumpAndSettle();

    expect(imageCache.containsKey(second), isFalse);
    // The crop itself is the caller's now, whole.
    final crop = opened.results.single!;
    expect(identical((second as MemoryImage).bytes, crop.bytes), isTrue);
    expect(crop.bytes.sublist(0, 2), [0xFF, 0xD8]);
  });

  // The app gives the screen no source, and a test of a screen that opens
  // this one has no plugin behind it.
  testWidgets('with no source given it makes its own, and with no plugin '
      'behind it a photo fails in words and nothing is thrown', (tester) async {
    final opened = await pumpHost(tester, null);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(english.report_take_photo));
    await pumpUntil(tester, find.text(english.report_photo_failed));

    expect(tester.takeException(), isNull);
    await systemBack(tester);
    expect(opened.results, [null]);
  });

  testWidgets('the 1990 button is on every step and dials at once (E1)', (
    tester,
  ) async {
    final opener = FakeUrlOpener();
    final picker = FakePhotoPicker(storage, photo: photo());
    await pumpHost(tester, sourceFor(picker), opener: opener);

    Future<void> dial(String step) async {
      expect(find.byType(Call1990Button), findsOneWidget, reason: step);
      await tester.tap(find.byType(Call1990Button));
      await tester.pump();
      expect(opener.opened.last, Uri.parse('tel:1990'), reason: step);
    }

    await dial('getting a photo');
    await tester.tap(find.text(english.report_take_photo));
    await pumpUntil(tester, find.byType(ReportFrameEditor));
    await dial('framing');
    await showCrop(tester);
    await dial('checking');
    expect(opener.opened, hasLength(3));
  });

  // What this test can show and what it cannot. Here the camera is a fake
  // that only waits, so the screen stays in view and the test can tap its
  // 1990 button: that shows the screen's waiting state switches nothing off.
  // On a phone the camera and the photo chooser are the phone's own screens,
  // drawn over the whole app (image_picker starts the camera app on Android
  // and presents the system camera on iPhone), so while one is open the
  // 1990 button cannot be seen or tapped. No test of this screen can change
  // that; the first step says so before either opens (the test below).
  testWidgets('waiting for a photo, and making the crop, switch the 1990 '
      'button off at no time', (tester) async {
    final opener = FakeUrlOpener();
    final gate = Completer<void>();
    final picker = FakePhotoPicker(storage, photo: photo(), gate: gate);
    await pumpHost(tester, sourceFor(picker), opener: opener);
    await tester.tap(find.text(english.report_take_photo));
    await tester.pump();
    expect(find.text(english.report_working), findsOneWidget);

    await tester.tap(find.byType(Call1990Button));
    await tester.pump();

    expect(opener.opened, [Uri.parse('tel:1990')]);
    gate.complete();
    await pumpUntil(tester, find.byType(ReportFrameEditor));

    await scrollToAndTap(tester, find.text(english.report_show_crop));
    expect(find.text(english.report_working), findsOneWidget);
    await tester.tap(find.byType(Call1990Button));
    await tester.pump();
    expect(opener.opened, hasLength(2));
    await pumpUntil(tester, find.text(english.report_check_title));
  });

  for (final language in AppLanguage.values) {
    testWidgets('the first step says, in ${language.code}, that the camera '
        'and the photos hide the 1990 button, before either is opened', (
      tester,
    ) async {
      final strings = lookupAppLocalizations(Locale(language.code));
      final picker = FakePhotoPicker(storage, photo: photo());
      await pumpHost(tester, sourceFor(picker), language: language);

      final sentence = find.text(strings.report_camera_covers_1990);
      expect(sentence, findsOneWidget);
      expect(strings.report_camera_covers_1990, contains('1990'));
      // On the screen that has the 1990 button, while it can still be used.
      expect(find.byType(Call1990Button), findsOneWidget);
      expect(picker.picks, isEmpty, reason: 'nothing is open yet');
      // And above both buttons that open something over the app, so a
      // patient reading down the page meets it first.
      final said = tester.getRect(sentence).bottom;
      for (final button in [
        strings.report_take_photo,
        strings.report_choose_photo,
      ]) {
        expect(tester.getRect(find.text(button)).top, greaterThan(said));
      }

      // It is about the first step only: the steps after it open nothing.
      await tester.tap(find.text(strings.report_take_photo));
      await pumpUntil(tester, find.byType(ReportFrameEditor));
      expect(sentence, findsNothing);
    });
  }

  testWidgets('the language button opens the language screen over it, and '
      'coming back finds the frame as it was (L3)', (tester) async {
    await takePhoto(tester, FakePhotoPicker(storage, photo: photo()));
    await scrollToAndTap(tester, find.byTooltip(english.report_frame_down));
    final framed = frameOnScreen(tester);

    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    expect(find.text('Language stub'), findsOneWidget);

    await systemBack(tester);

    expect(find.text('Language stub'), findsNothing);
    expect(frameOnScreen(tester), framed);
  });
}
