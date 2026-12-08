import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/report/report_crop_view.dart';
import 'package:suwa_maga/features/report/report_frame_editor.dart';
import 'package:suwa_maga/features/report/report_photo_screen.dart';
import 'package:suwa_maga/features/report/report_photo_source.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';
import 'package:suwa_maga/report/report_crop.dart';
import 'package:suwa_maga/report/report_frame.dart';

import '../../report/made_up_photo.dart';
import '../emergency/harness.dart' show FakeUrlOpener;

export '../../report/made_up_photo.dart';
export '../emergency/harness.dart' show FakeUrlOpener;

/// A made-up phone's storage for one test: the app's `cache` folder, where
/// the plugin writes on Android, beside `code_cache`, which is what
/// `Directory.systemTemp` is there. Deleted after the test.
class FakePhone {
  FakePhone() : _root = Directory.systemTemp.createTempSync('t75_report_') {
    cache.createSync();
    systemTemp.createSync();
    addTearDown(() {
      if (_root.existsSync()) _root.deleteSync(recursive: true);
    });
  }

  final Directory _root;

  Directory get cache => Directory('${_root.path}/cache');
  Directory get systemTemp => Directory('${_root.path}/code_cache');

  /// The plugin's folders on this made-up phone, by the app's own rule for
  /// Android.
  List<PluginFolder> get folders =>
      PluginFolder.on(TargetPlatform.android, systemTemp);

  /// Everything in the cache folder, by its path under it: empty once
  /// nothing of a photo is left.
  List<String> get left => [
    for (final entry in cache.listSync(recursive: true))
      entry.path.substring(cache.path.length + 1),
  ];
}

/// A camera and photo picker that write real files where and how the plugin
/// does on Android, so a test can check that none is left behind.
///
/// - The camera: an empty file named by a UUID and a number, `.jpg`, made in
///   the cache folder before the patient is asked. The photo goes into it. If
///   the patient backs out, it stays there empty and [pick] gives no path.
/// - The picker: the photo, under the name it had in the gallery, in a new
///   folder named by a UUID. Nothing if the patient backs out.
class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker(
    this.phone, {
    this.photo,
    this.error,
    this.gate,
    this.lostFiles = const [],
    this.lostError,
  });

  final FakePhone phone;

  /// The file the patient's photo is written as. Null: the patient backs
  /// out.
  Uint8List? photo;

  /// Thrown by [pick] when set, after the camera's empty file is made.
  Object? error;

  /// When set, [pick] waits for it, as for the patient in the camera.
  Completer<void>? gate;

  /// What [lost] gives, and what it throws when set.
  List<String> lostFiles;
  Object? lostError;

  final List<PhotoFrom> picks = [];
  int lostCalls = 0;

  /// The file the last [pick] wrote, whether or not it gave its path.
  String? written;
  int _made = 0;

  String _uuid() =>
      '3f2b8c1e-0a4d-4e6f-9b7a-${(++_made).toString().padLeft(12, '0')}';

  /// A photo file as the plugin leaves one, for a test of what a killed app
  /// left behind.
  String leave(PhotoFrom from, List<int> bytes) {
    final String path;
    switch (from) {
      case PhotoFrom.camera:
        path = '${phone.cache.path}/${_uuid()}4611686018427387.jpg';
      case PhotoFrom.library:
        final folder = Directory('${phone.cache.path}/${_uuid()}')
          ..createSync();
        path = '${folder.path}/IMG_made_up.jpg';
    }
    File(path).writeAsBytesSync(bytes);
    return path;
  }

  @override
  Future<String?> pick(PhotoFrom from) async {
    picks.add(from);
    written = null;
    if (from == PhotoFrom.camera) written = leave(from, const []);
    await gate?.future;
    if (error case final error?) throw error;
    final photo = this.photo;
    if (photo == null) return null;
    if (from == PhotoFrom.camera) {
      File(written!).writeAsBytesSync(photo);
    } else {
      written = leave(from, photo);
    }
    return written;
  }

  @override
  Future<List<String>> lost() async {
    lostCalls++;
    if (lostError case final error?) throw error;
    final files = lostFiles;
    lostFiles = const [];
    return files;
  }
}

/// A source that takes photos from [picker] on its made-up phone.
ReportPhotoSource sourceFor(FakePhotoPicker picker) =>
    ReportPhotoSource(picker: picker, folders: picker.phone.folders);

/// The small phone the screen must fit (Q5).
const phone = Size(360, 640);

/// What the screen handed back each time it closed: a crop, or null.
class Opened {
  final List<ReportCrop?> results = [];
}

/// Shows a page with one button, "Open", that pushes [ReportPhotoScreen] the
/// way the app will and records what it pops with. The app's theme, strings
/// in [language], the language scope, and a fake opener so the 1990 button
/// dials nothing. With [source] null the screen makes its own, as it does in
/// the app. [pictureOf] is only for a test of a picture that cannot be
/// drawn: the app never passes it.
Future<Opened> pumpHost(
  WidgetTester tester,
  ReportPhotoSource? source, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
  double textScale = 1,
  UrlOpener? opener,
  ImageProvider Function(ReportCrop crop)? pictureOf,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final opened = Opened();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => opened.results.add(
                await Navigator.of(context).push<ReportCrop>(
                  MaterialPageRoute(
                    builder: (_) =>
                        ReportPhotoScreen(source: source, pictureOf: pictureOf),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: Routes.language,
        builder: (_, _) => const Scaffold(body: Text('Language stub')),
      ),
    ],
  );
  addTearDown(router.dispose);
  final languages = AppLanguageController(initial: language);
  addTearDown(languages.dispose);

  await tester.pumpWidget(
    AppLanguageScope(
      controller: languages,
      child: UrlOpenerScope(
        opener: opener ?? FakeUrlOpener(),
        child: MaterialApp.router(
          theme: buildTheme(),
          locale: Locale(language.code),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(find.byType(ReportPhotoScreen), findsOneWidget);
  return opened;
}

/// Pumps until [finder] finds something. Reading a photo and making a crop
/// are real work in the engine and in another isolate, which a test's fake
/// clock does not move: so this lets real time pass between frames.
Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 400; i++) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 400));
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  fail('Never appeared: $finder');
}

/// Scrolls the screen until [finder] is on it, then taps it.
Future<void> scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

/// A source that remembers the bytes it handed the screen, so a test can see
/// what became of them.
class RememberingSource extends ReportPhotoSource {
  RememberingSource(FakePhotoPicker picker)
    : super(picker: picker, folders: picker.phone.folders);

  final List<Uint8List> handed = [];

  @override
  Future<Uint8List?> take(PhotoFrom from) async {
    final bytes = await super.take(from);
    if (bytes != null) handed.add(bytes);
    return bytes;
  }
}

/// A picture that cannot be drawn: these bytes are no image. Each call
/// makes a new one, as each crop has its own bytes.
ImageProvider brokenPicture(ReportCrop crop) =>
    MemoryImage(Uint8List.fromList(const [1, 2, 3, 4]));

/// The check step's picture once it has been decoded and drawn, which is
/// real work in the engine: wait for it with [pumpUntil].
final Finder checkPictureDrawn = find.descendant(
  of: find.byType(ReportCropView),
  matching: find.byWidgetPredicate((w) => w is RawImage && w.image != null),
);

/// The box of the check step's picture as it is drawn, pixel by pixel, one
/// pixel to each dp: what the patient sees of the crop, at whatever size
/// they have made it.
Future<Pixels> checkPictureAsDrawn(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(
      of: find.byType(ReportCropView),
      matching: find.byType(RepaintBoundary),
    ),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    return Pixels.of(png.buffer.asUint8List());
  }))!;
}

/// The frame the editor on screen has.
ReportFrame frameOnScreen(WidgetTester tester) =>
    tester.widget<ReportFrameEditor>(find.byType(ReportFrameEditor)).frame;

/// Matches a frame with these edges, to within what a drag's arithmetic
/// leaves.
Matcher frameNear(double left, double top, double right, double bottom) =>
    isA<ReportFrame>()
        .having((f) => f.left, 'left', closeTo(left, 1e-6))
        .having((f) => f.top, 'top', closeTo(top, 1e-6))
        .having((f) => f.right, 'right', closeTo(right, 1e-6))
        .having((f) => f.bottom, 'bottom', closeTo(bottom, 1e-6));

/// The point [x] and [y] of the way across and down [box], each 0 to 1.
Offset pointIn(Rect box, double x, double y) =>
    box.topLeft + Offset(box.width * x, box.height * y);

/// The scrolling of the report screen's page.
ScrollPosition pagePosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ReportPhotoScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Where [element] is drawn on the screen.
Rect _onScreen(Element element) {
  final box = element.renderObject! as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// The part of the screen the report screen's page is seen through: under
/// the app bar, down to the foot of the phone.
Rect pageWindow(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(ReportPhotoScreen),
        matching: find.byType(Scrollable),
      )
      .first,
);

/// Expects the step on screen to have opened at the top of its page: the
/// page has not been scrolled, by the step before it or by anything else.
/// For a test to call as soon as a step opens, before anything moves the
/// page.
void expectOpensAtTop(WidgetTester tester, {String? reason}) =>
    expect(pagePosition(tester).pixels, 0, reason: '$reason opens at its top');

/// Expects the step on screen to fit a [phone] (Q5, Q7), from the top of its
/// page to the end: nothing overflows, every text and button is inside the
/// phone's width, every text is as tall as its lines need, every button is
/// at least 48dp each way, and the 1990 button is there, whole (E1).
///
/// It looks first at the page as it finds it, then goes through all of it,
/// and puts it back where it found it: so it says nothing about where a step
/// opens and hides nothing about it. [expectOpensAtTop] is the check for
/// that.
Future<void> expectFitsPhone(WidgetTester tester, {String? reason}) async {
  void check() {
    expect(tester.takeException(), isNull, reason: reason);
    for (final element in find.byType(RichText).evaluate()) {
      final rect = _onScreen(element);
      final text = (element.widget as RichText).text.toPlainText();
      expect(rect.left, greaterThanOrEqualTo(0), reason: '$reason: $text');
      expect(
        rect.right,
        lessThanOrEqualTo(phone.width),
        reason: '$reason: $text',
      );
      // A text in a place too short for it throws nothing: it is cut off at
      // the bottom. So it must be as tall as its lines need at its width.
      final paragraph = element.renderObject! as RenderParagraph;
      expect(
        paragraph.size.height,
        greaterThanOrEqualTo(
          paragraph.getMaxIntrinsicHeight(paragraph.size.width),
        ),
        reason: '$reason: "$text" is cut short',
      );
    }
    final buttons = find.byWidgetPredicate((w) => w is ButtonStyleButton);
    expect(buttons, findsWidgets, reason: reason);
    for (final element in buttons.evaluate()) {
      final rect = _onScreen(element);
      final what = '$reason: ${element.widget} is ${rect.size}';
      expect(rect.left, greaterThanOrEqualTo(0), reason: what);
      expect(rect.right, lessThanOrEqualTo(phone.width), reason: what);
      expect(rect.height, greaterThanOrEqualTo(minTapTarget), reason: what);
      expect(rect.width, greaterThanOrEqualTo(minTapTarget), reason: what);
    }
    final call = tester.getRect(find.byType(Call1990Button));
    expect(call.left, greaterThanOrEqualTo(0), reason: '$reason: 1990');
    expect(call.right, lessThanOrEqualTo(phone.width), reason: '$reason: 1990');
    expect(
      call.height,
      greaterThanOrEqualTo(minTapTarget),
      reason: '$reason: 1990',
    );
  }

  final position = pagePosition(tester);
  final found = position.pixels;
  check();
  for (var offset = 0.0; ; offset += 200) {
    final end = position.maxScrollExtent;
    position.jumpTo(offset.clamp(0, end).toDouble());
    await tester.pump();
    check();
    if (offset >= end) break;
  }
  position.jumpTo(found.clamp(0, position.maxScrollExtent).toDouble());
  await tester.pump();
}
