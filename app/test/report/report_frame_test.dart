import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/report/report_frame.dart';

// T75 (#165): the frame is always inside the photo and never smaller than a
// tenth of it either way, however it is dragged or stepped.

Matcher frame(double left, double top, double right, double bottom) =>
    isA<ReportFrame>()
        .having((f) => f.left, 'left', moreOrLessEquals(left))
        .having((f) => f.top, 'top', moreOrLessEquals(top))
        .having((f) => f.right, 'right', moreOrLessEquals(right))
        .having((f) => f.bottom, 'bottom', moreOrLessEquals(bottom));

/// Inside the photo, and at least the smallest size.
void expectSound(ReportFrame f) {
  const slack = 1e-9;
  expect(f.left, greaterThanOrEqualTo(0), reason: '$f');
  expect(f.top, greaterThanOrEqualTo(0), reason: '$f');
  expect(f.right, lessThanOrEqualTo(1), reason: '$f');
  expect(f.bottom, lessThanOrEqualTo(1), reason: '$f');
  expect(f.width, greaterThanOrEqualTo(ReportFrame.minSide - slack));
  expect(f.height, greaterThanOrEqualTo(ReportFrame.minSide - slack));
}

void main() {
  test('starts over the middle of the photo, not the whole of it', () {
    const f = ReportFrame.initial;

    expect(f, frame(0.1, 0.25, 0.9, 0.75));
    // Every edge is inside the photo: sending all of it takes four drags.
    expect(f.left, greaterThan(0));
    expect(f.top, greaterThan(0));
    expect(f.right, lessThan(1));
    expect(f.bottom, lessThan(1));
    expect(f.width * f.height, moreOrLessEquals(0.4));
  });

  test('edges given outside the photo, or crossed, are put right', () {
    for (final f in [
      ReportFrame(left: -1, top: -1, right: 2, bottom: 2),
      ReportFrame(left: 0.9, top: 0.9, right: 0.1, bottom: 0.1),
      ReportFrame(left: 2, top: 2, right: 3, bottom: 3),
      ReportFrame(left: 0.5, top: 0.5, right: 0.5, bottom: 0.5),
      ReportFrame(
        left: double.nan,
        top: double.nan,
        right: double.nan,
        bottom: double.nan,
      ),
    ]) {
      expectSound(f);
    }
    expect(
      ReportFrame(left: -1, top: -1, right: 2, bottom: 2),
      frame(0, 0, 1, 1),
    );
    expect(
      ReportFrame(left: 0.5, top: 0.5, right: 0.5, bottom: 0.5),
      frame(0.5, 0.5, 0.6, 0.6),
    );
  });

  group('dragged', () {
    const f = ReportFrame.initial;

    test('by its inside, the whole frame moves and keeps its size', () {
      expect(
        f.dragged(FrameGrip.inside, 0.05, -0.1),
        frame(0.15, 0.15, 0.95, 0.65),
      );
    });

    test('by its inside, it stops at the photo\'s edge', () {
      expect(f.dragged(FrameGrip.inside, 5, 5), frame(0.2, 0.5, 1, 1));
      expect(f.dragged(FrameGrip.inside, -5, -5), frame(0, 0, 0.8, 0.5));
    });

    test('by an edge, only that edge moves', () {
      expect(f.dragged(FrameGrip.left, 0.2, 0.3), frame(0.3, 0.25, 0.9, 0.75));
      expect(f.dragged(FrameGrip.top, 0.2, 0.3), frame(0.1, 0.55, 0.9, 0.75));
      expect(
        f.dragged(FrameGrip.right, -0.2, 0.3),
        frame(0.1, 0.25, 0.7, 0.75),
      );
      expect(
        f.dragged(FrameGrip.bottom, 0.2, -0.3),
        frame(0.1, 0.25, 0.9, 0.45),
      );
    });

    test('by a corner, its two edges move', () {
      expect(
        f.dragged(FrameGrip.topLeft, 0.1, 0.1),
        frame(0.2, 0.35, 0.9, 0.75),
      );
      expect(
        f.dragged(FrameGrip.topRight, -0.1, 0.1),
        frame(0.1, 0.35, 0.8, 0.75),
      );
      expect(
        f.dragged(FrameGrip.bottomLeft, 0.1, -0.1),
        frame(0.2, 0.25, 0.9, 0.65),
      );
      expect(
        f.dragged(FrameGrip.bottomRight, -0.1, -0.1),
        frame(0.1, 0.25, 0.8, 0.65),
      );
    });

    test('an edge stops at the photo\'s edge', () {
      expect(f.dragged(FrameGrip.topLeft, -5, -5), frame(0, 0, 0.9, 0.75));
      expect(f.dragged(FrameGrip.bottomRight, 5, 5), frame(0.1, 0.25, 1, 1));
    });

    test('an edge stops a tenth of the photo short of the opposite edge', () {
      expect(ReportFrame.minSide, 0.1);
      expect(f.dragged(FrameGrip.left, 5, 0), frame(0.8, 0.25, 0.9, 0.75));
      expect(f.dragged(FrameGrip.right, -5, 0), frame(0.1, 0.25, 0.2, 0.75));
      expect(f.dragged(FrameGrip.top, 0, 5), frame(0.1, 0.65, 0.9, 0.75));
      expect(f.dragged(FrameGrip.bottom, 0, -5), frame(0.1, 0.25, 0.9, 0.35));
    });

    test('however it is dragged, it stays inside the photo and no smaller '
        'than the smallest size', () {
      const moves = [-5.0, -0.33, -0.07, 0.0, 0.04, 0.41, 5.0];
      for (final grip in FrameGrip.values) {
        for (final dx in moves) {
          for (final dy in moves) {
            var dragged = f.dragged(grip, dx, dy);
            expectSound(dragged);
            // And again from where that left it.
            dragged = dragged.dragged(grip, dy, dx);
            expectSound(dragged);
          }
        }
      }
    });
  });

  group('the buttons (Q7)', () {
    const f = ReportFrame.initial;

    test('move the frame one step and keep its size', () {
      expect(ReportFrame.step, 0.05);
      expect(f.movedLeft(), frame(0.05, 0.25, 0.85, 0.75));
      expect(f.movedRight(), frame(0.15, 0.25, 0.95, 0.75));
      expect(f.movedUp(), frame(0.1, 0.2, 0.9, 0.7));
      expect(f.movedDown(), frame(0.1, 0.3, 0.9, 0.8));
    });

    test('change its size one step, from the right and the bottom', () {
      expect(f.wider(), frame(0.1, 0.25, 0.95, 0.75));
      expect(f.narrower(), frame(0.1, 0.25, 0.85, 0.75));
      expect(f.taller(), frame(0.1, 0.25, 0.9, 0.8));
      expect(f.shorter(), frame(0.1, 0.25, 0.9, 0.7));
    });

    test('wider and taller use the left and the top once the right and the '
        'bottom are at the photo\'s edge', () {
      final atCorner = ReportFrame(left: 0.5, top: 0.5, right: 1, bottom: 1);

      expect(atCorner.wider(), frame(0.45, 0.5, 1, 1));
      expect(atCorner.taller(), frame(0.5, 0.45, 1, 1));
      // Part of the step each way when the right has less than a step left.
      expect(
        ReportFrame(left: 0.5, top: 0.5, right: 0.98, bottom: 0.98).wider(),
        frame(0.47, 0.5, 1, 0.98),
      );
    });

    test('every button can reach the whole photo, and the smallest frame, '
        'and then changes nothing', () {
      var whole = f;
      for (var i = 0; i < 40; i++) {
        whole = whole.wider().taller();
        expectSound(whole);
      }
      expect(whole, frame(0, 0, 1, 1));
      // Nothing left to do: the screen turns these buttons off.
      expect(whole.wider(), whole);
      expect(whole.taller(), whole);
      expect(whole.movedLeft(), whole);
      expect(whole.movedRight(), whole);
      expect(whole.movedUp(), whole);
      expect(whole.movedDown(), whole);

      var smallest = f;
      for (var i = 0; i < 40; i++) {
        smallest = smallest.narrower().shorter();
        expectSound(smallest);
      }
      expect(smallest, frame(0.1, 0.25, 0.2, 0.35));
      expect(smallest.narrower(), smallest);
      expect(smallest.shorter(), smallest);
    });
  });

  test('frames with the same edges are equal', () {
    expect(
      ReportFrame(left: 0.1, top: 0.25, right: 0.9, bottom: 0.75),
      ReportFrame.initial,
    );
    expect(
      ReportFrame(left: 0.1, top: 0.25, right: 0.9, bottom: 0.75).hashCode,
      ReportFrame.initial.hashCode,
    );
    expect(ReportFrame.initial.movedLeft(), isNot(ReportFrame.initial));
  });
}
