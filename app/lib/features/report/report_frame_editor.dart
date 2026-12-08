import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../report/report_frame.dart';
import 'report_tap_button.dart';

/// The photo with the patient's frame over it. A finger on a corner or an
/// edge moves that corner or edge; a finger inside the frame moves the whole
/// frame. [ReportFrameButtons] does the same with taps (Q7).
///
/// What is outside the frame is darkened and hatched, and the frame has a
/// light line with a dark edge and a bracket at each corner, so it shows on a
/// white page and on a dark table, and not by colour alone (Q8).
///
/// It fills the box it is given: the parent gives it the photo's own shape.
class ReportFrameEditor extends StatefulWidget {
  const ReportFrameEditor({
    super.key,
    required this.photo,
    required this.frame,
    required this.onChanged,
  });

  /// The photo, decoded the right way up. The caller disposes it.
  final ui.Image photo;
  final ReportFrame frame;

  /// Null turns the editor off, while the crop is being made: no finger
  /// takes hold of the frame, and one that already has hold of it lets go,
  /// so the frame stays the one the crop is made of. The page scrolls from
  /// anywhere on the photo meanwhile.
  final ValueChanged<ReportFrame>? onChanged;

  /// How far outside the frame a finger still takes hold of it: half the
  /// smallest tap target, so a corner is 48dp to aim at (Q7).
  static const reach = minTapTarget / 2;

  /// What a finger at [point] takes hold of, in a photo drawn [size] large,
  /// or null when it is on the photo away from the frame.
  ///
  /// Near two edges it is their corner and near one it is that edge. The
  /// middle of the frame moves it whole: inside the frame an edge reaches
  /// [reach] in, or a third of the frame if that is less, so a small frame
  /// keeps a middle to move it by.
  static FrameGrip? gripAt(Offset point, Size size, ReportFrame frame) {
    final rect = frameRect(size, frame);
    if (!rect.inflate(reach).contains(point)) return null;
    final inX = math.min(reach, rect.width / 3);
    final inY = math.min(reach, rect.height / 3);
    final left = point.dx <= rect.left + inX;
    final right = point.dx >= rect.right - inX;
    final top = point.dy <= rect.top + inY;
    final bottom = point.dy >= rect.bottom - inY;
    return switch ((left, top, right, bottom)) {
      (true, true, _, _) => FrameGrip.topLeft,
      (_, true, true, _) => FrameGrip.topRight,
      (true, _, _, true) => FrameGrip.bottomLeft,
      (_, _, true, true) => FrameGrip.bottomRight,
      (true, _, _, _) => FrameGrip.left,
      (_, true, _, _) => FrameGrip.top,
      (_, _, true, _) => FrameGrip.right,
      (_, _, _, true) => FrameGrip.bottom,
      _ => FrameGrip.inside,
    };
  }

  /// Where [frame] is in a photo drawn [size] large.
  static Rect frameRect(Size size, ReportFrame frame) => Rect.fromLTRB(
    frame.left * size.width,
    frame.top * size.height,
    frame.right * size.width,
    frame.bottom * size.height,
  );

  @override
  State<ReportFrameEditor> createState() => _ReportFrameEditorState();
}

class _ReportFrameEditorState extends State<ReportFrameEditor> {
  Size _size = Size.zero;

  /// The finger that has hold of the frame, what it holds, and where the
  /// finger and the frame were when it took hold.
  int? _pointer;
  FrameGrip _grip = FrameGrip.inside;
  Offset _from = Offset.zero;
  ReportFrame _held = ReportFrame.initial;

  bool get _on => widget.onChanged != null;

  FrameGrip? _gripAt(Offset point) =>
      _on ? ReportFrameEditor.gripAt(point, _size, widget.frame) : null;

  @override
  void didUpdateWidget(ReportFrameEditor old) {
    super.didUpdateWidget(old);
    // Turned off with a finger on the frame: it lets go, and does not take
    // hold again when the editor comes back on. Only a new touch does.
    if (!_on) _pointer = null;
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    final grip = _gripAt(event.localPosition);
    if (grip == null) return;
    _pointer = event.pointer;
    _grip = grip;
    _from = event.localPosition;
    _held = widget.frame;
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer || _size.isEmpty) return;
    final moved = event.localPosition - _from;
    // From where the frame was when the finger took hold, so an edge that
    // was stopped by the photo's edge follows the finger back at once.
    final frame = _held.dragged(
      _grip,
      moved.dx / _size.width,
      moved.dy / _size.height,
    );
    if (frame != widget.frame) widget.onChanged?.call(frame);
  }

  void _up(PointerEvent event) {
    if (event.pointer == _pointer) _pointer = null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return RawGestureDetector(
          // A finger on the frame is the frame's at once, so the page under
          // it does not scroll. A finger on the rest of the photo is not
          // taken, so the page still scrolls from there.
          gestures: {
            _FrameHold: GestureRecognizerFactoryWithHandlers<_FrameHold>(
              _FrameHold.new,
              (hold) => hold.takes = (point) => _gripAt(point) != null,
            ),
          },
          child: Listener(
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _up,
            child: CustomPaint(
              foregroundPainter: _FramePainter(widget.frame),
              child: RawImage(image: widget.photo, fit: BoxFit.fill),
            ),
          ),
        );
      },
    );
  }
}

/// Wins a finger that lands on the frame the moment it lands, ahead of the
/// scrolling page, and leaves every other finger alone. The [Listener] under
/// it follows the finger.
class _FrameHold extends EagerGestureRecognizer {
  /// Whether a finger at this point, in the editor's own box, is the frame's.
  bool Function(Offset point) takes = (_) => false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) && takes(event.localPosition);
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.frame);

  final ReportFrame frame;

  static const _light = Color(0xFFFFFFFF);
  static const _dark = Color(0xCC000000);

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Offset.zero & size;
    final rect = ReportFrameEditor.frameRect(size, frame);

    // Outside the frame: darkened, and hatched so it is not shade alone.
    canvas
      ..save()
      ..clipRect(whole)
      ..clipRect(rect, clipOp: ui.ClipOp.difference)
      ..drawRect(whole, Paint()..color = const Color(0x99000000));
    final hatch = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 1.5;
    for (var x = -size.height; x < size.width; x += 12) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        hatch,
      );
    }
    canvas.restore();

    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.square;

    // The frame: a light line on a dark one, so it shows on any photo.
    canvas
      ..drawRect(rect, line(_dark, 4))
      ..drawRect(rect, line(_light, 2));

    // A bracket at each corner and a bar on each edge: where to take hold.
    final arm = math.min(22.0, math.min(rect.width, rect.height) / 3);
    final marks = Path();
    for (final (corner, dx, dy) in [
      (rect.topLeft, 1.0, 1.0),
      (rect.topRight, -1.0, 1.0),
      (rect.bottomLeft, 1.0, -1.0),
      (rect.bottomRight, -1.0, -1.0),
    ]) {
      marks
        ..moveTo(corner.dx + dx * arm, corner.dy)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(corner.dx, corner.dy + dy * arm);
    }
    if (rect.width >= 4 * arm) {
      for (final y in [rect.top, rect.bottom]) {
        marks
          ..moveTo(rect.center.dx - arm / 2, y)
          ..lineTo(rect.center.dx + arm / 2, y);
      }
    }
    if (rect.height >= 4 * arm) {
      for (final x in [rect.left, rect.right]) {
        marks
          ..moveTo(x, rect.center.dy - arm / 2)
          ..lineTo(x, rect.center.dy + arm / 2);
      }
    }
    canvas
      ..drawPath(marks, line(_dark, 8))
      ..drawPath(marks, line(_light, 5));
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.frame != frame;
}

/// The frame by taps: a row of arrows that move it and a row that changes
/// its size, one step a tap, so nothing needs a drag (Q7). A button that
/// would change nothing, with the frame against the photo's edge or at its
/// smallest, is off.
class ReportFrameButtons extends StatelessWidget {
  const ReportFrameButtons({
    super.key,
    required this.frame,
    required this.onChanged,
  });

  final ReportFrame frame;

  /// Null turns every button off, while the crop is being made.
  final ValueChanged<ReportFrame>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.muted,
    );
    Widget step(String tooltip, ReportFrame next, Widget icon) => Expanded(
      child: ReportTapButton(
        onPressed: onChanged == null || next == frame
            ? null
            : () => onChanged!(next),
        tooltip: tooltip,
        icon: icon,
      ),
    );
    // The same two icons turned on their side for the width.
    Widget sideways(IconData icon) =>
        RotatedBox(quarterTurns: 1, child: Icon(icon));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(l10n.report_frame_move, style: label),
        Row(
          spacing: 8,
          children: [
            step(
              l10n.report_frame_left,
              frame.movedLeft(),
              const Icon(Icons.west),
            ),
            step(
              l10n.report_frame_up,
              frame.movedUp(),
              const Icon(Icons.north),
            ),
            step(
              l10n.report_frame_down,
              frame.movedDown(),
              const Icon(Icons.south),
            ),
            step(
              l10n.report_frame_right,
              frame.movedRight(),
              const Icon(Icons.east),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(l10n.report_frame_size, style: label),
        Row(
          spacing: 8,
          children: [
            step(
              l10n.report_frame_wider,
              frame.wider(),
              sideways(Icons.expand),
            ),
            step(
              l10n.report_frame_narrower,
              frame.narrower(),
              sideways(Icons.compress),
            ),
            step(
              l10n.report_frame_taller,
              frame.taller(),
              const Icon(Icons.expand),
            ),
            step(
              l10n.report_frame_shorter,
              frame.shorter(),
              const Icon(Icons.compress),
            ),
          ],
        ),
      ],
    );
  }
}
