import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// Every image in the report tests is made here, out of flat-coloured cells.
// None is a photo, and none shows a report, a name or a number.

/// Red, green and blue, each 0 to 255.
typedef Rgb = (int, int, int);

/// The colour of the cell in [column] and [row] of a [grid]. No two cells of
/// a grid up to five by five share one, and two that differ do so by 40 or
/// more in red or green, far more than JPEG moves a flat colour.
Rgb cellColour(int column, int row) =>
    (40 + 40 * column, 40 + 40 * row, (column + row).isEven ? 60 : 200);

/// A made-up photo [columns] cells wide and [rows] high, each cell [cell]
/// pixels square in its own [cellColour].
img.Image grid({required int columns, required int rows, int cell = 100}) {
  final image = img.Image(width: columns * cell, height: rows * cell);
  for (var row = 0; row < rows; row++) {
    for (var column = 0; column < columns; column++) {
      final (r, g, b) = cellColour(column, row);
      img.fillRect(
        image,
        x1: column * cell,
        y1: row * cell,
        x2: (column + 1) * cell - 1,
        y2: (row + 1) * cell - 1,
        color: img.ColorRgb8(r, g, b),
      );
    }
  }
  return image;
}

/// [image] as the bytes of a PNG file, with whatever text it carries.
Uint8List pngOf(img.Image image) => img.encodePng(image);

/// [image] as the bytes of a JPEG file, with whatever EXIF data it carries.
Uint8List jpegOf(img.Image image) => img.encodeJpg(image);

/// An image file's pixels, as the phone's own decoder reads them.
class Pixels {
  Pixels._(this.width, this.height, this._rgba);

  /// Decodes [file] with the engine's decoder, not the package that wrote
  /// the test's photos and the crop.
  static Future<Pixels> of(Uint8List file) async {
    final codec = await ui.instantiateImageCodec(file);
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    final pixels = Pixels._(image.width, image.height, data);
    image.dispose();
    codec.dispose();
    return pixels;
  }

  final int width;
  final int height;
  final ByteData _rgba;

  Rgb at(int x, int y) {
    final i = (y * width + x) * 4;
    return (_rgba.getUint8(i), _rgba.getUint8(i + 1), _rgba.getUint8(i + 2));
  }
}

/// Matches a colour within [by] of [colour] in red, green and blue: a JPEG
/// does not keep a colour exactly.
Matcher near(Rgb colour, {int by = 10}) => predicate<Rgb>(
  (actual) =>
      (actual.$1 - colour.$1).abs() <= by &&
      (actual.$2 - colour.$2).abs() <= by &&
      (actual.$3 - colour.$3).abs() <= by,
  'within $by of $colour',
);

/// Whether the bytes of [text] are anywhere in [file].
bool holds(Uint8List file, String text) {
  final wanted = text.codeUnits;
  outer:
  for (var i = 0; i + wanted.length <= file.length; i++) {
    for (var j = 0; j < wanted.length; j++) {
      if (file[i + j] != wanted[j]) continue outer;
    }
    return true;
  }
  return false;
}

/// The marker of each segment of the JPEG [file] up to where its pixels
/// start: 0xE0 is the plain JFIF header, 0xE1 is EXIF, 0xE2 a colour
/// profile, 0xFE a comment.
List<int> jpegSegments(Uint8List file) {
  expect(file.sublist(0, 2), [0xFF, 0xD8], reason: 'a JPEG file');
  final markers = <int>[];
  var at = 2;
  while (at + 4 <= file.length) {
    expect(file[at], 0xFF, reason: 'a segment at byte $at');
    final marker = file[at + 1];
    markers.add(marker);
    // The pixels follow the start-of-scan segment.
    if (marker == 0xDA) break;
    at += 2 + ((file[at + 2] << 8) | file[at + 3]);
  }
  return markers;
}
