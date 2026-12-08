import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/report/report_frame_editor.dart';
import 'package:suwa_maga/features/report/report_photo_source.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../language/bundled_fonts.dart';
import 'report_test_support.dart';

// T75 (#165): the whole screen, every step and every message, on a phone
// 360 by 640 in English, Sinhala and Tamil, at the phone's normal text size
// and at twice it (L1, Q5, Q7), with the 1990 button on each (E1).
//
// The first group draws text in Flutter's test font, where every character
// is a square one em wide: wider than any real glyph, so what fits there
// fits a phone, but a button label's width there is not a phone's. The
// second group loads the bundled Sinhala and Tamil fonts and measures the
// button labels as a phone draws them.
//
// Where each step opens, and what is on screen when it does, is
// report_step_opening_test.dart.

/// A made-up photo five cells by four: wider than tall, as a report laid
/// flat and photographed with the phone on its side.
Uint8List wide() => pngOf(grid(columns: 5, rows: 4));

/// A made-up photo three cells by five: taller than wide, as a phone held
/// upright takes it.
Uint8List tall() => pngOf(grid(columns: 3, rows: 5));

void main() {
  late FakePhone storage;

  setUp(() => storage = FakePhone());

  group('every step fits a phone 360 by 640', () {
    for (final language in AppLanguage.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('in ${language.code} at ${scale}x text', (tester) async {
          final strings = lookupAppLocalizations(Locale(language.code));
          final picker = FakePhotoPicker(storage, error: const CameraRefused());
          await pumpHost(
            tester,
            sourceFor(picker),
            language: language,
            size: phone,
            textScale: scale,
          );

          // The first step, as it opens.
          expect(find.text(strings.report_title), findsOneWidget);
          expect(find.text(strings.report_intro), findsOneWidget);
          expectOpensAtTop(tester, reason: 'the first step');
          await expectFitsPhone(tester, reason: 'the first step');

          // With each of its two messages.
          await scrollToAndTap(tester, find.text(strings.report_take_photo));
          await tester.pumpAndSettle();
          expect(find.text(strings.report_camera_refused), findsOneWidget);
          await expectFitsPhone(tester, reason: 'the camera refused');

          picker.error = PlatformException(code: 'no_available_camera');
          await scrollToAndTap(tester, find.text(strings.report_choose_photo));
          await tester.pumpAndSettle();
          expect(find.text(strings.report_photo_failed), findsOneWidget);
          await expectFitsPhone(tester, reason: 'the photo failed');

          // While the camera is open.
          final gate = Completer<void>();
          picker
            ..error = null
            ..photo = wide()
            ..gate = gate;
          await scrollToAndTap(tester, find.text(strings.report_take_photo));
          expect(find.text(strings.report_working), findsOneWidget);
          await expectFitsPhone(tester, reason: 'the camera open');

          // The frame step.
          gate.complete();
          await pumpUntil(tester, find.byType(ReportFrameEditor));
          expect(find.text(strings.report_frame_title), findsOneWidget);
          expect(find.text(strings.report_frame_keep_out), findsOneWidget);
          expect(find.text(strings.report_frame_hint), findsOneWidget);
          expect(find.text(strings.report_frame_move), findsOneWidget);
          expect(find.text(strings.report_frame_size), findsOneWidget);
          // The button that opened it was at the foot of the first step.
          expectOpensAtTop(tester, reason: 'the frame step');
          await expectFitsPhone(tester, reason: 'the frame step');

          // While the crop is made.
          await scrollToAndTap(tester, find.text(strings.report_show_crop));
          expect(find.text(strings.report_working), findsOneWidget);
          await expectFitsPhone(tester, reason: 'the crop being made');

          // The check step.
          await pumpUntil(tester, find.text(strings.report_check_title));
          expect(find.text(strings.report_check_note), findsOneWidget);
          expect(find.text(strings.report_use), findsOneWidget);
          expect(find.text(strings.report_change_frame), findsOneWidget);
          expectOpensAtTop(tester, reason: 'the check step');
          await expectFitsPhone(tester, reason: 'the check step');
        });
      }
    }
  });

  // From the review of PR #170 (finding 7): a state the check step did not
  // have before.
  group('the check step with a picture that cannot be drawn fits too', () {
    for (final language in AppLanguage.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('in ${language.code} at ${scale}x text', (tester) async {
          final strings = lookupAppLocalizations(Locale(language.code));
          final picker = FakePhotoPicker(storage, photo: wide());
          await pumpHost(
            tester,
            sourceFor(picker),
            language: language,
            size: phone,
            textScale: scale,
            pictureOf: brokenPicture,
          );
          await scrollToAndTap(tester, find.text(strings.report_take_photo));
          await pumpUntil(tester, find.byType(ReportFrameEditor));
          await scrollToAndTap(tester, find.text(strings.report_show_crop));
          await pumpUntil(tester, find.text(strings.report_photo_failed));

          expect(find.text(strings.report_use), findsNothing);
          expect(find.text(strings.report_change_frame), findsOneWidget);
          expectOpensAtTop(tester, reason: 'the check step');
          await expectFitsPhone(tester, reason: 'the picture not drawn');
        });
      }
    }
  });

  group('the photo is drawn whole, in its own shape', () {
    for (final (name, photo, shape) in [
      ('wider than tall', wide, 5 / 4),
      ('taller than wide', tall, 3 / 5),
    ]) {
      testWidgets('a photo $name, under the frame and as the crop', (
        tester,
      ) async {
        final english = lookupAppLocalizations(const Locale('en'));
        final picker = FakePhotoPicker(storage, photo: photo());
        await pumpHost(tester, sourceFor(picker), size: phone);
        await scrollToAndTap(tester, find.text(english.report_take_photo));
        await pumpUntil(tester, find.byType(ReportFrameEditor));

        final box = tester.getSize(find.byType(ReportFrameEditor));
        expect(box.width / box.height, closeTo(shape, 0.01));
        expect(box.width, lessThanOrEqualTo(phone.width));
        // No taller than half the phone, so there is page to scroll by.
        expect(box.height, lessThanOrEqualTo(phone.height / 2));
        // And large enough to frame with a finger.
        expect(box.shortestSide, greaterThanOrEqualTo(180));

        await scrollToAndTap(tester, find.text(english.report_show_crop));
        await pumpUntil(tester, find.text(english.report_check_title));

        // The crop is four fifths of the photo's width and half its height.
        final crop = tester.getSize(find.byType(RawImage));
        expect(crop.width / crop.height, closeTo(shape * 0.8 / 0.5, 0.02));
        expect(crop.width, lessThanOrEqualTo(phone.width));
        expect(crop.height, lessThanOrEqualTo(phone.height / 2));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('in the bundled Sinhala and Tamil fonts', () {
    setUpAll(loadBundledFonts);

    for (final language in AppLanguage.values) {
      testWidgets('every button label is on one line in ${language.code}, '
          'and the 1990 button is whole', (tester) async {
        final strings = lookupAppLocalizations(Locale(language.code));
        final picker = FakePhotoPicker(storage, photo: wide());
        await pumpHost(
          tester,
          sourceFor(picker),
          language: language,
          size: phone,
        );

        final measured = <String>{};

        /// Every button label on screen that is one of [labels] needs no
        /// more width than its button gives it.
        void expectOneLine(String step, List<String> labels) {
          expect(tester.takeException(), isNull, reason: step);
          for (final label in labels) {
            final element = find
                .descendant(
                  of: find.byWidgetPredicate((w) => w is ButtonStyleButton),
                  matching: find.text(label, findRichText: true),
                )
                .evaluate()
                .where((e) => e.widget is RichText)
                .single;
            final paragraph = element.renderObject! as RenderParagraph;
            final needs = paragraph.getMaxIntrinsicWidth(double.infinity);
            final room = paragraph.constraints.maxWidth;
            expect(room.isFinite, isTrue, reason: '$step: "$label"');
            expect(
              needs,
              lessThanOrEqualTo(room),
              reason:
                  '$step: "$label" needs ${needs.toStringAsFixed(1)}dp on '
                  'one line and has ${room.toStringAsFixed(1)}dp',
            );
            measured.add(label);
          }
          final call = tester.getRect(find.byType(Call1990Button));
          expect(call.left, greaterThanOrEqualTo(0), reason: step);
          expect(call.right, lessThanOrEqualTo(phone.width), reason: step);
        }

        expectOneLine('the first step', [
          strings.report_take_photo,
          strings.report_choose_photo,
        ]);

        await scrollToAndTap(tester, find.text(strings.report_take_photo));
        await pumpUntil(tester, find.byType(ReportFrameEditor));
        expectOneLine('the frame step', [
          strings.report_show_crop,
          strings.report_another_photo,
        ]);

        await scrollToAndTap(tester, find.text(strings.report_show_crop));
        await pumpUntil(tester, find.text(strings.report_check_title));
        expectOneLine('the check step', [
          strings.report_use,
          strings.report_change_frame,
        ]);

        expect(measured, hasLength(6));
      });
    }
  });
}
