import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'report_frame.dart';

/// The framed part of a report photo, as a new JPEG: what may be sent to the
/// model in place of the photo (X1, #163).
///
/// There is one way to make one: [cropReportPhoto], from a photo's bytes and
/// a frame. The constructor is private to this file and the class is final,
/// so no other file can build, extend or implement it.
///
/// What the type guarantees is where its bytes came from. They are that
/// function's output: a JPEG newly encoded from pixels, at most [maxSide] a
/// side, carrying none of the photo file's own data. Code that takes a
/// [ReportCrop] cannot be handed the photo's file.
///
/// What it does not guarantee is how much of the photo those pixels are.
/// [cropReportPhoto] is public and takes any frame, and a frame of the whole
/// photo gives a crop of the whole photo, scaled down. What keeps the rest
/// of the photo out is the frame: it has to be the one the patient set and
/// then saw the result of. The report photo screen is the one place in the
/// app that calls [cropReportPhoto], with that frame, and a test holds it
/// to that; whoever sends a crop sends the one that screen handed back, and
/// makes none of their own.
///
/// A name the patient leaves inside the frame is in the crop too.
final class ReportCrop {
  ReportCrop._(Uint8List bytes, this.width, this.height)
    : bytes = bytes.asUnmodifiableView();

  /// What [bytes] are.
  static const mimeType = 'image/jpeg';

  /// The most the longer side measures, in pixels. A report's results are a
  /// table of a few dozen lines at most: at 1600 a line of forty has 40
  /// pixels, several times what its digits need to be read. A larger crop
  /// would only take longer to send on a slow connection.
  static const maxSide = 1600;

  /// A JPEG of the framed pixels and nothing else. It cannot be written to.
  final Uint8List bytes;

  /// The crop's size in pixels; the longer is at most [maxSide].
  final int width;
  final int height;
}

/// The longer side of a photo as it is decoded for cropping. A frame smaller
/// than [ReportCrop.maxSide] is cut from the photo at this size. 4096 is the
/// largest picture every phone's graphics chip takes, and holds a
/// 12-megapixel photo whole; a larger photo is decoded smaller, never at a
/// size that could run a small phone out of memory.
const _maxDecodeSide = 4096;

/// The JPEG quality of a crop, of 100. High, so small digits and decimal
/// points keep their edges; the file is still several times smaller than a
/// PNG of the same pixels, which is what a slow connection has to carry.
const _jpegQuality = 90;

/// Cuts the part of [photo] inside [frame] and encodes it afresh.
///
/// [photo] is an image file's bytes, as the camera or the picker wrote them.
/// It is decoded the right way up, the pixels inside [frame] are kept, scaled
/// down (never up) until the longer side is at most [ReportCrop.maxSide], and
/// written as a new JPEG. The new file is built from pixels alone: nothing
/// of the photo's own data (place, time, device, a thumbnail of the whole
/// photo) is copied into it.
///
/// Throws if [photo] is not an image the phone can decode.
Future<ReportCrop> cropReportPhoto(Uint8List photo, ReportFrame frame) async {
  // Decoded no larger than the crop needs: the framed part at the size it
  // will be sent, or the whole photo at [_maxDecodeSide] if that is smaller.
  final image = await _decode(photo, (width, height) {
    final framed = math.max(frame.width * width, frame.height * height);
    return math.min(
      ReportCrop.maxSide / framed,
      _maxDecodeSide / math.max(width, height),
    );
  });
  final int width;
  final int height;
  final ui.Image cut;
  try {
    // The frame in whole pixels of the photo as it was decoded, which may be
    // smaller than asked for.
    final left = (frame.left * image.width).round().clamp(0, image.width - 1);
    final top = (frame.top * image.height).round().clamp(0, image.height - 1);
    final right = (frame.right * image.width).round().clamp(
      left + 1,
      image.width,
    );
    final bottom = (frame.bottom * image.height).round().clamp(
      top + 1,
      image.height,
    );
    final source = ui.Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right.toDouble(),
      bottom.toDouble(),
    );
    final scale = math.min(1.0, ReportCrop.maxSide / source.longestSide);
    width = math.max(1, (source.width * scale).round());
    height = math.max(1, (source.height * scale).round());

    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      // White under a photo with see-through parts, which JPEG cannot hold.
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImageRect(
        image,
        source,
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    final picture = recorder.endRecording();
    try {
      cut = await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  } finally {
    image.dispose();
  }

  final ByteData? pixels;
  try {
    pixels = await cut.toByteData();
  } finally {
    cut.dispose();
  }
  if (pixels == null) throw StateError('The crop has no pixels');
  final rgba = pixels.buffer.asUint8List(
    pixels.offsetInBytes,
    pixels.lengthInBytes,
  );
  return ReportCrop._(
    await _encodeOffTheMainThread(rgba, width, height),
    width,
    height,
  );
}

/// Decodes [photo] the right way up for the screen to draw under the frame,
/// its longer side at most [maxSide] pixels. The caller disposes the image.
///
/// The screen and [cropReportPhoto] decode through the same code, so the
/// frame the patient draws on this image is the part the crop keeps, whichever
/// way the phone was held.
///
/// Throws if [photo] is not an image the phone can decode.
Future<ui.Image> decodeReportPhoto(Uint8List photo, {required int maxSide}) =>
    _decode(photo, (width, height) => maxSide / math.max(width, height));

/// Decodes [photo] at the scale [scaleFor] gives for its size in pixels, and
/// never larger than it is. The decoder turns a photo taken sideways the
/// right way up, and gives [scaleFor] the size it has that way up.
Future<ui.Image> _decode(
  Uint8List photo,
  double Function(int width, int height) scaleFor,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(photo);
  // Disposes the buffer itself.
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      final scale = math.min(1.0, scaleFor(width, height));
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// Encodes in another isolate, so the screen, and the 1990 button on it,
/// stays live while a large crop is encoded (E1).
///
/// The closure holds only these three values: an isolate cannot be sent a
/// `dart:ui` image, so it must not sit in a function that has one.
Future<Uint8List> _encodeOffTheMainThread(
  Uint8List rgba,
  int width,
  int height,
) => Isolate.run(() => _encodeJpeg(rgba, width, height));

/// A JPEG of [rgba], [width] by [height] pixels of red, green, blue and
/// alpha. The encoder is pure Dart (`package:image`) and is given pixels
/// only: with no EXIF data and no colour profile to copy, it writes neither.
Uint8List _encodeJpeg(Uint8List rgba, int width, int height) => img.encodeJpg(
  img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  ),
  quality: _jpegQuality,
);
