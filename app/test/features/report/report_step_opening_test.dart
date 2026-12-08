import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/report/report_frame_editor.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../language/bundled_fonts.dart';
import 'report_test_support.dart';

// T75 (#165), from the review of PR #170 (finding 1): each step opens at its
// own top, with what the step is for on screen, however far down the patient
// had scrolled the step before.
//
// The patient reaches the button at the foot of a step by scrolling, taps
// it, and the next step opens. If the next step kept the last one's place on
// the page, the check step would open at its foot: "Yes, use this" on
// screen and the picture of what will be sent scrolled off it, so the
// patient could agree without having seen it. That is what these tests
// would catch. They move the page only as a patient does, to reach a
// button, and never put it back at the top before they look.
//
// Text is drawn in the bundled fonts, so the heights are a phone's.
//
// From finding 2 of the same review: the first step opens with the sentence
// that says the camera and the photos hide the 1990 button.

/// A made-up photo five cells by four: wider than tall.
Uint8List wide() => pngOf(grid(columns: 5, rows: 4));

/// A made-up photo three cells by five: taller than wide.
Uint8List tall() => pngOf(grid(columns: 3, rows: 5));

void main() {
  late FakePhone storage;

  setUpAll(loadBundledFonts);
  setUp(() => storage = FakePhone());

  for (final language in AppLanguage.values) {
    for (final scale in [1.0, 2.0]) {
      for (final (shape, photo) in [
        ('wider than tall', wide),
        ('taller than wide', tall),
      ]) {
        testWidgets('in ${language.code} at ${scale}x text, with a photo '
            '$shape: the frame step opens on the keep-out sentence and the '
            'check step on the picture', (tester) async {
          final strings = lookupAppLocalizations(Locale(language.code));
          final picker = FakePhotoPicker(storage, photo: photo());
          await pumpHost(
            tester,
            sourceFor(picker),
            language: language,
            size: phone,
            textScale: scale,
          );
          final window = pageWindow(tester);

          /// The frame step, as it opens: at its top, with the sentence
          /// that says what to keep out of the frame on screen. All of it
          /// at the phone's normal text size; at twice that it is taller
          /// than what is left of the screen, so its start and at least
          /// five lines of it.
          void expectFrameStepOpens(String reason) {
            expectOpensAtTop(tester, reason: reason);
            final sentence = find.text(strings.report_frame_keep_out);
            final rect = tester.getRect(sentence);
            final line = tester
                .renderObject<RenderParagraph>(sentence)
                .getFullHeightForCaret(const TextPosition(offset: 0));
            expect(
              rect.top,
              greaterThanOrEqualTo(window.top),
              reason: '$reason: the keep-out sentence starts on screen',
            );
            expect(
              rect.intersect(window).height,
              greaterThanOrEqualTo(math.min(rect.height, line * 5)),
              reason: '$reason: five lines of the keep-out sentence, or all',
            );
            if (scale == 1.0) {
              expect(
                rect.bottom,
                lessThanOrEqualTo(window.bottom),
                reason: '$reason: all of the keep-out sentence',
              );
            }
          }

          // The first step, as it opens: the sentence that says the
          // camera and the photos hide the 1990 button, with that button
          // on screen. All of the sentence at the phone's normal text
          // size. At twice that it is further down the page than the
          // screen is tall, and still above the buttons it is about, so a
          // patient reading down to them meets it first.
          expectOpensAtTop(tester, reason: 'the first step');
          final hides = tester.getRect(
            find.text(strings.report_camera_covers_1990),
          );
          final call = tester.getRect(find.byType(Call1990Button));
          expect(call.bottom, lessThanOrEqualTo(window.top));
          expect(call.top, greaterThanOrEqualTo(0));
          if (scale == 1.0) {
            expect(hides.top, greaterThanOrEqualTo(window.top));
            expect(hides.bottom, lessThanOrEqualTo(window.bottom));
          }
          for (final button in [
            strings.report_take_photo,
            strings.report_choose_photo,
          ]) {
            expect(
              tester.getRect(find.text(button)).top,
              greaterThan(hides.bottom),
            );
          }

          // Down to the button, as far as that takes.
          await scrollToAndTap(tester, find.text(strings.report_take_photo));
          await pumpUntil(tester, find.byType(ReportFrameEditor));
          expectFrameStepOpens('the frame step');

          // Down to the foot of the frame step, where its button is.
          await scrollToAndTap(tester, find.text(strings.report_show_crop));
          await pumpUntil(tester, find.text(strings.report_check_title));

          // The check step opens: the whole picture of what will be sent
          // is on screen, and the button that agrees to it comes after it.
          expectOpensAtTop(tester, reason: 'the check step');
          final picture = tester.getRect(find.byType(RawImage));
          expect(
            picture.top,
            greaterThanOrEqualTo(window.top),
            reason: 'the top of the picture is on screen',
          );
          expect(
            picture.bottom,
            lessThanOrEqualTo(window.bottom),
            reason: 'the whole picture of what will be sent is on screen',
          );
          final use = tester.getRect(find.text(strings.report_use));
          expect(use.top, greaterThanOrEqualTo(picture.bottom));

          // Back to the frame, from the foot of the check step.
          await scrollToAndTap(tester, find.text(strings.report_change_frame));
          await tester.pumpAndSettle();
          expect(find.byType(ReportFrameEditor), findsOneWidget);
          expectFrameStepOpens('the frame step, come back to');

          // And back to the first step, from the foot of the frame step.
          await scrollToAndTap(tester, find.text(strings.report_another_photo));
          await tester.pumpAndSettle();
          expectOpensAtTop(tester, reason: 'the first step, come back to');
          final title = tester.getRect(find.text(strings.report_title));
          expect(title.top, greaterThanOrEqualTo(window.top));
          expect(title.bottom, lessThanOrEqualTo(window.bottom));
        });
      }
    }
  }
}
