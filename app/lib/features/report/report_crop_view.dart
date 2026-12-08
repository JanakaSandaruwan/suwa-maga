import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'report_tap_button.dart';

/// How much bigger than its box the check step's picture is drawn, and which
/// part of it is in the box. [ReportCropView] draws by it and changes it
/// under the patient's fingers; [ReportCropZoomButtons] changes it by taps.
///
/// It only ever changes how the picture is looked at. What the picture is,
/// and what would be sent, is the crop, which nothing here can touch.
class ReportCropZoom extends ChangeNotifier {
  /// The most the picture is enlarged. The crop is at most 1600 pixels a
  /// side and its box about 320dp on a small phone, so at four times a line
  /// of a whole printed page, some 8dp high in the box, is over 30dp.
  static const most = 4.0;

  static const _middle = Offset(0.5, 0.5);

  double _scale = 1;
  Offset _centre = _middle;

  /// 1 is the whole picture in its box; [most] is the largest.
  double get scale => _scale;

  /// The point of the picture at the middle of its box: how far across the
  /// picture and how far down it, each 0 to 1.
  Offset get centre => _centre;

  bool get canGrow => _scale < most;
  bool get canShrink => _scale > 1;

  /// Twice as big, about the same middle.
  void bigger() => show(scale: _scale * 2, centre: _centre);

  /// Half as big, about the same middle.
  void smaller() => show(scale: _scale / 2, centre: _centre);

  /// The whole picture in its box, as a new crop is first shown.
  void reset() => show(scale: 1, centre: _middle);

  /// Draws the picture [scale] times its box with [centre] in the middle,
  /// or as near to that as there is: never smaller than its box nor larger
  /// than [most], and never past an edge of the picture, so the box is
  /// always full of it.
  void show({required double scale, required Offset centre}) {
    final next = scale.clamp(1.0, most);
    // Half of what shows, as a part of the picture.
    final reach = 1 / (2 * next);
    final middle = Offset(
      centre.dx.clamp(reach, 1 - reach),
      centre.dy.clamp(reach, 1 - reach),
    );
    if (next == _scale && middle == _centre) return;
    _scale = next;
    _centre = middle;
    notifyListeners();
  }
}

/// The picture of exactly what would be sent, which the patient can make
/// bigger to read. Print that fills a report is too small, in a picture that
/// fits a phone, to see whether a name is in it; and seeing that is what the
/// check step is for.
///
/// Two fingers pulled apart on the picture enlarge it, and one finger drags
/// an enlarged picture about. A finger on a picture at its own size is left
/// to the page, which scrolls. [child] is the picture; it is given the size
/// of the box and drawn larger behind it, so what shows is always [child]
/// and nothing else.
class ReportCropView extends StatefulWidget {
  const ReportCropView({super.key, required this.zoom, required this.child});

  final ReportCropZoom zoom;
  final Widget child;

  @override
  State<ReportCropView> createState() => _ReportCropViewState();
}

class _ReportCropViewState extends State<ReportCropView> {
  Size _size = Size.zero;

  /// What the fingers took hold of: the size the picture was, and the point
  /// of it that was under them.
  double _scaleThen = 1;
  Offset _held = Offset.zero;

  ReportCropZoom get _zoom => widget.zoom;

  /// How far [place], a point in the box, is from the picture's middle
  /// point, as parts of the picture, when it is drawn [scale] times.
  Offset _fromCentre(Offset place, double scale) => Offset(
    (place.dx - _size.width / 2) / (_size.width * scale),
    (place.dy - _size.height / 2) / (_size.height * scale),
  );

  void _start(ScaleStartDetails details) {
    if (_size.isEmpty) return;
    _scaleThen = _zoom.scale;
    _held = _zoom.centre + _fromCentre(details.localFocalPoint, _zoom.scale);
  }

  void _update(ScaleUpdateDetails details) {
    if (_size.isEmpty) return;
    final scale = (_scaleThen * details.scale).clamp(1.0, ReportCropZoom.most);
    // The point the fingers took hold of stays under them.
    _zoom.show(
      scale: scale,
      centre: _held - _fromCentre(details.localFocalPoint, scale),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _PictureHold: GestureRecognizerFactoryWithHandlers<_PictureHold>(
              _PictureHold.new,
              (hold) => hold
                ..enlarged = (() => _zoom.scale > 1)
                ..onStart = _start
                ..onUpdate = _update,
            ),
          },
          // Its own layer: enlarging and dragging repaint the picture, not
          // the page.
          child: RepaintBoundary(
            child: ClipRect(
              child: ListenableBuilder(
                listenable: _zoom,
                builder: (context, child) {
                  final scale = _zoom.scale;
                  final centre = _zoom.centre;
                  return Transform(
                    // A point of the picture goes to [scale] times where it
                    // was, moved so that [centre] is in the middle.
                    transform: Matrix4.diagonal3Values(scale, scale, 1)
                      ..setTranslationRaw(
                        _size.width * (0.5 - centre.dx * scale),
                        _size.height * (0.5 - centre.dy * scale),
                        0,
                      ),
                    child: child,
                  );
                },
                child: widget.child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Takes the fingers that are the picture's the moment they land, ahead of
/// the scrolling page: two fingers at any size, and any finger on a picture
/// that is enlarged. One finger on a picture at its own size is left to the
/// page, so the page still scrolls from there.
class _PictureHold extends ScaleGestureRecognizer {
  /// Whether the picture is drawn larger than its box now.
  bool Function() enlarged = () => false;

  final Set<int> _fingers = {};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _fingers.add(event.pointer);
    if (_fingers.length > 1 || enlarged()) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _fingers.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _fingers.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _fingers.clear();
    super.didStopTrackingLastPointer(pointer);
  }
}

/// The check picture's size by taps: one button makes it twice as big and
/// one half as big, so nothing needs a pinch (Q7). A button that would
/// change nothing, at the largest or with the whole picture showing, is off.
class ReportCropZoomButtons extends StatelessWidget {
  const ReportCropZoomButtons({super.key, required this.zoom});

  final ReportCropZoom zoom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: zoom,
      builder: (context, _) => Row(
        spacing: 8,
        children: [
          Expanded(
            child: ReportTapButton(
              onPressed: zoom.canGrow ? zoom.bigger : null,
              tooltip: l10n.report_check_bigger,
              icon: const Icon(Icons.zoom_in),
            ),
          ),
          Expanded(
            child: ReportTapButton(
              onPressed: zoom.canShrink ? zoom.smaller : null,
              tooltip: l10n.report_check_smaller,
              icon: const Icon(Icons.zoom_out),
            ),
          ),
        ],
      ),
    );
  }
}
