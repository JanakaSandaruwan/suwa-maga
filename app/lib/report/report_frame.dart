import 'dart:math' as math;

/// What the patient's finger has hold of: the whole frame, one edge, or the
/// corner where two edges meet.
enum FrameGrip {
  inside,
  left(movesLeft: true),
  top(movesTop: true),
  right(movesRight: true),
  bottom(movesBottom: true),
  topLeft(movesLeft: true, movesTop: true),
  topRight(movesRight: true, movesTop: true),
  bottomLeft(movesLeft: true, movesBottom: true),
  bottomRight(movesRight: true, movesBottom: true);

  const FrameGrip({
    this.movesLeft = false,
    this.movesTop = false,
    this.movesRight = false,
    this.movesBottom = false,
  });

  /// The edges this grip moves. None for [inside], which moves the frame.
  final bool movesLeft;
  final bool movesTop;
  final bool movesRight;
  final bool movesBottom;
}

/// The part of a report photo the patient framed: the only part that leaves
/// the phone (X1, #163).
///
/// Each edge is a fraction of the photo, from 0 at its left or top to 1 at
/// its right or bottom, so the same frame fits the photo at any size: as the
/// screen draws it, and as the crop decodes it.
///
/// A frame is always inside the photo and never smaller than [minSide] either
/// way. Every change gives a new frame that keeps both.
final class ReportFrame {
  const ReportFrame._(this.left, this.top, this.right, this.bottom);

  /// A frame with these edges, each moved into the photo and no closer to the
  /// opposite one than [minSide].
  factory ReportFrame({
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    final l = _within(left, 0, 1 - minSide);
    final t = _within(top, 0, 1 - minSide);
    return ReportFrame._(
      l,
      t,
      _within(right, l + minSide, 1),
      _within(bottom, t + minSide, 1),
    );
  }

  /// Where the frame starts: over the middle of the photo, four fifths of its
  /// width and half its height. It is not the whole photo, so sending
  /// everything takes a deliberate drag of all four edges. A report's results
  /// are a band across the page, under the name at its head.
  static const initial = ReportFrame._(0.1, 0.25, 0.9, 0.75);

  /// The least a frame measures, as a fraction of the photo's side: a tenth.
  /// Room for one or two lines of a report that fills the photo, and on a
  /// phone 360dp wide still about 30dp, so the corners stay apart.
  static const minSide = 0.1;

  /// How far one tap of a button moves the frame or an edge.
  static const step = 0.05;

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  /// The frame after a drag of ([dx], [dy]) with [grip] held, both fractions
  /// of the photo's side. An edge stops at the photo's edge and [minSide]
  /// short of the opposite edge; the whole frame stops at the photo's edge
  /// and keeps its size.
  ReportFrame dragged(FrameGrip grip, double dx, double dy) {
    if (grip == FrameGrip.inside) {
      final x = _within(dx, -left, 1 - right);
      final y = _within(dy, -top, 1 - bottom);
      return ReportFrame._(left + x, top + y, right + x, bottom + y);
    }
    return ReportFrame._(
      grip.movesLeft ? _within(left + dx, 0, right - minSide) : left,
      grip.movesTop ? _within(top + dy, 0, bottom - minSide) : top,
      grip.movesRight ? _within(right + dx, left + minSide, 1) : right,
      grip.movesBottom ? _within(bottom + dy, top + minSide, 1) : bottom,
    );
  }

  /// One [step] to the side or up or down, for the buttons (Q7).
  ReportFrame movedLeft() => dragged(FrameGrip.inside, -step, 0);
  ReportFrame movedRight() => dragged(FrameGrip.inside, step, 0);
  ReportFrame movedUp() => dragged(FrameGrip.inside, 0, -step);
  ReportFrame movedDown() => dragged(FrameGrip.inside, 0, step);

  /// One [step] wider: the right edge moves out, and the left edge takes
  /// what the right has no room for.
  ReportFrame wider() {
    final room = 1 - right;
    if (room >= step) return ReportFrame._(left, top, right + step, bottom);
    return ReportFrame._(math.max(0, left - (step - room)), top, 1, bottom);
  }

  /// One [step] taller: the bottom edge moves out, and the top edge takes
  /// what the bottom has no room for.
  ReportFrame taller() {
    final room = 1 - bottom;
    if (room >= step) return ReportFrame._(left, top, right, bottom + step);
    return ReportFrame._(left, math.max(0, top - (step - room)), right, 1);
  }

  /// One [step] narrower or shorter: the right or bottom edge moves in.
  ReportFrame narrower() => dragged(FrameGrip.right, -step, 0);
  ReportFrame shorter() => dragged(FrameGrip.bottom, 0, -step);

  @override
  bool operator ==(Object other) =>
      other is ReportFrame &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'ReportFrame($left, $top, $right, $bottom)';
}

/// [value], or the nearer of [low] and [high] when it is outside them. Not a
/// number counts as [low], so no edge is ever not a number.
double _within(double value, double low, double high) =>
    value.isNaN ? low : math.min(math.max(value, low), high);
