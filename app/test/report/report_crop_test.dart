import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:suwa_maga/report/report_crop.dart';
import 'package:suwa_maga/report/report_frame.dart';

import 'made_up_photo.dart';

// T75 (#165): what leaves the phone is the part of the photo inside the
// patient's frame, scaled down and encoded afresh, and nothing of the photo's
// own data (X1, #163). Every photo here is made up: see made_up_photo.dart.

/// What a camera writes into a photo, made up: where, with what, and a line
/// of text. None of it may be in a crop.
const place = (latitude: 12.5, longitude: 34.25);
const device = 'MADE-UP-CAMERA-7F3A';
const note = 'MADE-UP-NOTE-91C2';

/// [image] with [device], [note] and [place] in its EXIF data, as a JPEG.
Uint8List jpegWithOwnData(img.Image image, {int? orientation}) {
  image.exif.imageIfd
    ..make = device
    ..imageDescription = note;
  if (orientation != null) image.exif.imageIfd.orientation = orientation;
  image.exif.gpsIfd.setGpsLocation(
    latitude: place.latitude,
    longitude: place.longitude,
  );
  return jpegOf(image);
}

void main() {
  group('cropReportPhoto', () {
    test('keeps the pixels inside the frame and no others', () async {
      // Four cells by three, 100 pixels each. The frame is the two middle
      // cells of the bottom two rows.
      final photo = pngOf(grid(columns: 4, rows: 3));

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0.25, top: 1 / 3, right: 0.75, bottom: 1),
      );

      expect((crop.width, crop.height), (200, 200));
      final pixels = await Pixels.of(crop.bytes);
      expect((pixels.width, pixels.height), (200, 200));
      // The middle of each cell in the crop is that cell of the photo.
      for (final (x, y, column, row) in [
        (50, 50, 1, 1),
        (150, 50, 2, 1),
        (50, 150, 1, 2),
        (150, 150, 2, 2),
      ]) {
        expect(
          pixels.at(x, y),
          near(cellColour(column, row)),
          reason: 'cell $column, $row',
        );
      }
      // Right up to its edges: one pixel in from each corner is still the
      // framed cell, not its neighbour outside the frame.
      expect(pixels.at(2, 2), near(cellColour(1, 1), by: 25));
      expect(pixels.at(197, 2), near(cellColour(2, 1), by: 25));
      expect(pixels.at(2, 197), near(cellColour(1, 2), by: 25));
      expect(pixels.at(197, 197), near(cellColour(2, 2), by: 25));
    });

    test('the frame the screen starts with is the middle of the photo, not '
        'all of it', () async {
      final photo = pngOf(grid(columns: 5, rows: 4));

      final crop = await cropReportPhoto(photo, ReportFrame.initial);

      // Four fifths of 500 wide and half of 400 high.
      expect((crop.width, crop.height), (400, 200));
      final pixels = await Pixels.of(crop.bytes);
      // Its corners are 50 and 100 pixels into the photo: inside the outer
      // cells, with the photo's own edges cut away.
      expect(pixels.at(20, 50), near(cellColour(0, 1)));
      expect(pixels.at(380, 50), near(cellColour(4, 1)));
      expect(pixels.at(20, 150), near(cellColour(0, 2)));
      expect(pixels.at(380, 150), near(cellColour(4, 2)));
    });

    test(
      'scales a large frame down until its longer side is the limit',
      () async {
        // 2400 by 1200, all of it framed.
        final photo = jpegOf(grid(columns: 4, rows: 2, cell: 600));

        final crop = await cropReportPhoto(
          photo,
          ReportFrame(left: 0, top: 0, right: 1, bottom: 1),
        );

        expect(ReportCrop.maxSide, 1600);
        expect((crop.width, crop.height), (1600, 800));
        final pixels = await Pixels.of(crop.bytes);
        expect((pixels.width, pixels.height), (1600, 800));
        // Scaled, not cut: all eight cells are there, each 400 pixels now.
        for (var row = 0; row < 2; row++) {
          for (var column = 0; column < 4; column++) {
            expect(
              pixels.at(200 + 400 * column, 200 + 400 * row),
              near(cellColour(column, row)),
              reason: 'cell $column, $row',
            );
          }
        }
      },
    );

    test('a tall frame is held to the limit by its height', () async {
      final photo = jpegOf(grid(columns: 2, rows: 4, cell: 500));

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 0.5, bottom: 1),
      );

      // 500 by 2000 of the photo.
      expect((crop.width, crop.height), (400, 1600));
    });

    test('never scales a small frame up', () async {
      final photo = pngOf(grid(columns: 4, rows: 3));

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 0.25, bottom: 1 / 3),
      );

      expect((crop.width, crop.height), (100, 100));
      expect((await Pixels.of(crop.bytes)).at(50, 50), near(cellColour(0, 0)));
    });

    test(
      'decodes a very large photo smaller, never at its full size',
      () async {
        // 5000 pixels wide: past what the crop decodes at. A frame a fifth of
        // its width is cut from the photo at 4096, so it is 819 wide, not 1000.
        final photo = pngOf(grid(columns: 5, rows: 1, cell: 1000));

        final crop = await cropReportPhoto(
          photo,
          ReportFrame(left: 0.2, top: 0, right: 0.4, bottom: 1),
        );

        expect((crop.width, crop.height), (819, 819));
        final pixels = await Pixels.of(crop.bytes);
        expect(pixels.at(400, 400), near(cellColour(1, 0)));
      },
    );

    test('writes a new JPEG with none of the photo\'s own data', () async {
      final photo = jpegWithOwnData(grid(columns: 4, rows: 3));
      // The made-up photo does carry all three.
      expect(holds(photo, device), isTrue);
      expect(holds(photo, note), isTrue);
      expect(jpegSegments(photo), contains(0xE1), reason: 'an EXIF segment');

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 1, bottom: 1),
      );

      expect(ReportCrop.mimeType, 'image/jpeg');
      expect(holds(crop.bytes, device), isFalse);
      expect(holds(crop.bytes, note), isFalse);
      // The plain header, then only what the pixels need: the quantisation
      // tables, the frame header, the Huffman tables and the scan. No EXIF
      // (where the place, the time and the device are), no colour profile,
      // no comment, no thumbnail of the whole photo.
      expect(jpegSegments(crop.bytes), [0xE0, 0xDB, 0xC0, 0xC4, 0xDA]);
      // Nor is the photo itself tucked in anywhere: the crop of all of it is
      // still its own encoding of the pixels.
      final pixels = await Pixels.of(crop.bytes);
      expect(pixels.at(50, 50), near(cellColour(0, 0)));
      expect(pixels.at(350, 250), near(cellColour(3, 2)));
    });

    test('drops the text a PNG carries too', () async {
      final image = grid(columns: 2, rows: 2)..textData = {'Comment': note};
      final photo = pngOf(image);
      expect(holds(photo, note), isTrue);

      final crop = await cropReportPhoto(photo, ReportFrame.initial);

      expect(holds(crop.bytes, note), isFalse);
      expect(jpegSegments(crop.bytes), [0xE0, 0xDB, 0xC0, 0xC4, 0xDA]);
    });

    test('a photo taken with the phone on its side is cropped the way up '
        'the patient saw it', () async {
      // Stored three cells wide and two high, and marked to be shown turned
      // a quarter clockwise (EXIF orientation 6), as a phone held upright
      // stores a photo. Shown, it is two cells wide and three high: the
      // stored top-left cell is at the top right.
      final photo = jpegWithOwnData(grid(columns: 3, rows: 2), orientation: 6);

      // What the screen draws under the frame.
      final shown = await decodeReportPhoto(photo, maxSide: 1600);
      addTearDown(shown.dispose);
      expect((shown.width, shown.height), (200, 300));

      // The top third as shown.
      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 1, bottom: 1 / 3),
      );

      expect((crop.width, crop.height), (200, 100));
      final pixels = await Pixels.of(crop.bytes);
      expect(pixels.at(50, 50), near(cellColour(0, 1)));
      expect(pixels.at(150, 50), near(cellColour(0, 0)));
      // And the turn was made in the pixels: no orientation is left to read.
      expect(jpegSegments(crop.bytes), isNot(contains(0xE1)));
    });

    test('puts white behind a photo with see-through parts', () async {
      final image = img.Image(width: 100, height: 100, numChannels: 4);
      final photo = pngOf(image);

      final crop = await cropReportPhoto(photo, ReportFrame.initial);

      expect((await Pixels.of(crop.bytes)).at(20, 20), near((255, 255, 255)));
    });

    test('the smallest frame of a tiny photo is still a crop', () async {
      final photo = pngOf(grid(columns: 1, rows: 1, cell: 4));

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 0, bottom: 0),
      );

      expect((crop.width, crop.height), (1, 1));
      expect(jpegSegments(crop.bytes), [0xE0, 0xDB, 0xC0, 0xC4, 0xDA]);
    });

    test('bytes that are not an image are refused', () async {
      await expectLater(
        cropReportPhoto(
          Uint8List.fromList('not a photo'.codeUnits),
          ReportFrame.initial,
        ),
        throwsA(anything),
      );
      await expectLater(
        decodeReportPhoto(Uint8List(0), maxSide: 100),
        throwsA(anything),
      );
    });
  });

  group('decodeReportPhoto', () {
    test('gives the screen the photo no larger than asked', () async {
      final photo = jpegOf(grid(columns: 4, rows: 2, cell: 600));

      final shown = await decodeReportPhoto(photo, maxSide: 800);
      addTearDown(shown.dispose);

      expect((shown.width, shown.height), (800, 400));
    });

    test('never makes a small photo larger', () async {
      final photo = pngOf(grid(columns: 2, rows: 1));

      final shown = await decodeReportPhoto(photo, maxSide: 1600);
      addTearDown(shown.dispose);

      expect((shown.width, shown.height), (200, 100));
    });
  });

  group('ReportCrop', () {
    test('cannot be written to', () async {
      final crop = await cropReportPhoto(
        pngOf(grid(columns: 2, rows: 2)),
        ReportFrame.initial,
      );

      expect(() => crop.bytes[0] = 0, throwsUnsupportedError);
      expect(
        () => crop.bytes.fillRange(0, crop.bytes.length, 0),
        throwsUnsupportedError,
      );
    });

    // From the review of PR #170 (finding 4). The type says where the
    // bytes came from, not how much of the photo they are: the crop
    // function takes any frame, the whole photo's too.
    test('is of the whole photo when the frame is the whole photo', () async {
      final photo = jpegWithOwnData(grid(columns: 4, rows: 3));

      final crop = await cropReportPhoto(
        photo,
        ReportFrame(left: 0, top: 0, right: 1, bottom: 1),
      );

      // Every cell of the photo is in it, corner to corner.
      expect((crop.width, crop.height), (400, 300));
      final pixels = await Pixels.of(crop.bytes);
      expect(pixels.at(50, 50), near(cellColour(0, 0)));
      expect(pixels.at(350, 50), near(cellColour(3, 0)));
      expect(pixels.at(50, 250), near(cellColour(0, 2)));
      expect(pixels.at(350, 250), near(cellColour(3, 2)));
      // It is still the function's own output: a new file, not the photo's.
      expect(crop.bytes, isNot(photo));
      expect(holds(crop.bytes, device), isFalse);
      expect(holds(crop.bytes, note), isFalse);
      expect(jpegSegments(crop.bytes), isNot(contains(0xE1)));
    });

    // So what keeps the rest of the photo out is the frame, and that it is
    // the patient's. One place in the app makes a crop, the screen where the
    // patient sets the frame and sees the result. A second caller would
    // have to change this test, and say whose frame it passes.
    test('is made in one place in the app, the report photo screen', () {
      final callers = [
        for (final file
            in Directory('lib')
                .listSync(recursive: true)
                .whereType<File>()
                .where((file) => file.path.endsWith('.dart')))
          if (file.readAsStringSync().contains(RegExp(r'cropReportPhoto\s*\(')))
            file.path,
      ]..sort();

      expect(callers, [
        'lib/features/report/report_photo_screen.dart',
        'lib/report/report_crop.dart',
      ]);
      // And there it is given the frame the patient set, by name.
      final screen = File('lib/features/report/report_photo_screen.dart')
          .readAsStringSync();
      expect(RegExp(r'cropReportPhoto\s*\(').allMatches(screen), hasLength(1));
      expect(screen, contains('cropReportPhoto(photo, _frame)'));
    });

    // The compiler keeps other files from building one: the constructor is
    // private and the class is final. This pins both in the source, with the
    // one place that calls the constructor, so a change that opened a second
    // way in would have to change this test too.
    test('has one way to be made, the crop function', () {
      final source = File('lib/report/report_crop.dart').readAsStringSync();

      expect(source, contains('final class ReportCrop {'));
      expect(
        RegExp(r'ReportCrop\s*\(').hasMatch(source),
        isFalse,
        reason: 'no public constructor, and no factory',
      );
      // Its declaration, and the one call in cropReportPhoto.
      expect('ReportCrop._('.allMatches(source), hasLength(2));
      expect(RegExp(r'ReportCrop\.\w+\(').allMatches(source), hasLength(2));
      final body = source.substring(
        source.indexOf('Future<ReportCrop> cropReportPhoto('),
        source.indexOf('Future<ui.Image> decodeReportPhoto('),
      );
      expect(body, contains('return ReportCrop._('));

      // And nothing else in the app extends or implements it, or names its
      // constructor.
      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))) {
        if (file.path.endsWith('report/report_crop.dart')) continue;
        final text = file.readAsStringSync();
        expect(text, isNot(contains('ReportCrop._')), reason: file.path);
        expect(
          RegExp(r'(extends|implements|on)\s+ReportCrop\b').hasMatch(text),
          isFalse,
          reason: file.path,
        );
      }
    });
  });
}
