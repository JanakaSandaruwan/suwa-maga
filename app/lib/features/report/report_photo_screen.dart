import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../report/report_crop.dart';
import '../../report/report_frame.dart';
import '../assessment/assessment_layout.dart';
import 'report_crop_view.dart';
import 'report_frame_editor.dart';
import 'report_photo_source.dart';

/// The phone half of reading a test report from a photo (#163, T75): the
/// patient takes or chooses a photo, puts a frame around the results, sees
/// exactly what would be sent, and agrees to it or goes back.
///
/// Whoever wants the photo pushes this screen and waits. It pops with the
/// [ReportCrop] when the patient taps "Yes, use this", and with nothing when
/// they leave any other way:
///
/// ```dart
/// final crop = await Navigator.of(context).push<ReportCrop>(
///   MaterialPageRoute(builder: (_) => const ReportPhotoScreen()),
/// );
/// ```
///
/// The screen sends nothing itself and keeps nothing. The photo is in memory
/// only while it is being framed: its file is deleted as soon as it is read
/// ([ReportPhotoSource]), and its bytes are wiped when the patient picks
/// another, goes back, or the screen closes. The crop is made by
/// [cropReportPhoto] and by nothing else, and the check step draws those
/// same bytes, not the photo, in a picture the patient can enlarge to read.
///
/// The 1990 button is in the app bar on every step (E1); nothing here waits
/// for a network or a model. The one time it cannot be reached is while the
/// phone's own camera or photo chooser is open: those are not this app's
/// screens, they cover the whole of it, and the button with it, until the
/// patient closes them. The first step says so before either is opened.
class ReportPhotoScreen extends StatefulWidget {
  const ReportPhotoScreen({
    super.key,
    this.source,
    @visibleForTesting this.pictureOf,
  });

  /// Where the photo comes from; tests pass one with a fake camera. The
  /// screen disposes it when it closes, so each screen needs its own.
  final ReportPhotoSource? source;

  /// For a test of a picture that cannot be drawn, and for nothing else:
  /// what the check step draws for a crop. The app leaves it out, and the
  /// check step draws the crop's own bytes; a test holds the app to that.
  @visibleForTesting
  final ImageProvider Function(ReportCrop crop)? pictureOf;

  @override
  State<ReportPhotoScreen> createState() => _ReportPhotoScreenState();
}

/// One decision a step: get a photo, frame the results, agree to what is
/// sent.
enum _Step { choose, frame, check }

/// Why the last try gave no photo or no crop.
enum _Problem { cameraRefused, failed }

class _ReportPhotoScreenState extends State<ReportPhotoScreen> {
  /// The photo as the screen draws it under the frame: enough for the
  /// patient to see a name on it, and a fraction of the photo's memory.
  static const _shownSide = 1600;

  late final ReportPhotoSource _source = widget.source ?? ReportPhotoSource();

  _Step _step = _Step.choose;
  bool _busy = false;
  _Problem? _problem;

  /// The photo's bytes, and the photo decoded for the screen. Both are held
  /// only from the frame step until the patient leaves it backwards.
  Uint8List? _photo;
  ui.Image? _shown;
  ReportFrame _frame = ReportFrame.initial;

  /// What the check step shows, and what "Yes, use this" hands back.
  ReportCrop? _crop;

  /// How much bigger than its box the patient has made the check step's
  /// picture. Each crop is first shown whole.
  final ReportCropZoom _zoom = ReportCropZoom();

  /// Whether the picture of [_crop] is on the screen, and whether it could
  /// not be drawn. "Yes, use this" is live only once the patient can see
  /// what it agrees to, and is not offered at all for a picture that will
  /// not draw.
  bool _pictureDrawn = false;
  bool _pictureFailed = false;

  @override
  void initState() {
    super.initState();
    // What a killed app left behind.
    unawaited(_source.deleteStale());
  }

  @override
  void dispose() {
    _source.dispose();
    _dropPhoto();
    _zoom.dispose();
    super.dispose();
  }

  /// Wipes the photo's bytes and lets go of everything made from it.
  void _dropPhoto() {
    _photo?.fillRange(0, _photo!.length, 0);
    _photo = null;
    _shown?.dispose();
    _shown = null;
    _dropCrop();
  }

  /// Lets go of the crop, and of the picture of it that Flutter keeps for
  /// drawing again, which would otherwise stay in memory after the screen.
  /// A crop already handed back is the caller's, and is not touched.
  void _dropCrop() {
    final crop = _crop;
    if (crop != null) imageCache.evict(_pictureOf(crop));
    _crop = null;
    _pictureDrawn = false;
    _pictureFailed = false;
  }

  /// The crop's own bytes as a picture: what is drawn is what would be sent.
  ImageProvider _pictureOf(ReportCrop crop) =>
      widget.pictureOf?.call(crop) ?? MemoryImage(crop.bytes);

  /// The check step's picture of [crop] has been drawn, or could not be.
  /// Called while it is being built, so the screen is told after the frame
  /// in which the picture is painted, and the button comes alive in the
  /// next: never before the picture is there to see.
  void _pictureIs(ReportCrop crop, {required bool drawn}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(crop, _crop)) return;
      if (_pictureDrawn == drawn && _pictureFailed == !drawn) return;
      setState(() {
        _pictureDrawn = drawn;
        _pictureFailed = !drawn;
      });
    });
  }

  Future<void> _take(PhotoFrom from) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    Uint8List? photo;
    ui.Image? shown;
    _Problem? problem;
    try {
      photo = await _source.take(from);
      if (photo != null) {
        shown = await decodeReportPhoto(photo, maxSide: _shownSide);
      }
    } on CameraRefused {
      problem = _Problem.cameraRefused;
    } catch (_) {
      problem = _Problem.failed;
    }
    if (!mounted || photo == null || shown == null) {
      // Nothing to frame: the patient came back without a photo, it could
      // not be opened, or the screen has gone.
      photo?.fillRange(0, photo.length, 0);
      shown?.dispose();
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = problem;
        });
      }
      return;
    }
    setState(() {
      _busy = false;
      _photo = photo;
      _shown = shown;
      _frame = ReportFrame.initial;
      _step = _Step.frame;
    });
  }

  Future<void> _makeCrop() async {
    final photo = _photo;
    if (_busy || photo == null) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    ReportCrop? crop;
    try {
      crop = await cropReportPhoto(photo, _frame);
    } catch (_) {
      crop = null;
    }
    // The patient left the frame step, or the screen, while it was made.
    if (!mounted || !identical(photo, _photo)) return;
    setState(() {
      _busy = false;
      if (crop == null) {
        _problem = _Problem.failed;
      } else {
        _crop = crop;
        _pictureDrawn = false;
        _pictureFailed = false;
        _zoom.reset();
        _step = _Step.check;
      }
    });
  }

  /// Hands the crop to whoever opened the screen: only one whose picture
  /// the patient has had on screen.
  void _use() {
    if (_pictureDrawn) Navigator.of(context).pop(_crop);
  }

  /// One step back, using nothing: from the check to the frame, and from the
  /// frame to the first step with the photo wiped. From the first step the
  /// screen itself closes, which the router does.
  void _back() {
    setState(() {
      _problem = null;
      _busy = false;
      if (_step == _Step.check) {
        _dropCrop();
        _step = _Step.frame;
      } else {
        _dropPhoto();
        _step = _Step.choose;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BackHandler(
      onBack: _step == _Step.choose ? null : _back,
      child: AppShell(
        // Each step is its own page, keyed by the step, so it opens at its
        // top. Without the key the three share one scrolling page, and a
        // step opens wherever the one before it had been scrolled to: the
        // check step at its foot, with "Yes, use this" on screen and the
        // picture of what will be sent off it.
        body: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            _Step.choose => _chooseStep(context),
            _Step.frame => _frameStep(context),
            _Step.check => _checkStep(context),
          },
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Text(
    text,
    style: Theme.of(context).textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w600),
  );

  /// The message for the last try that failed, and the spinner while one is
  /// under way.
  List<Widget> _status(AppLocalizations l10n) => [
    if (_problem case final problem?)
      NoticeBox(
        text: switch (problem) {
          _Problem.cameraRefused => l10n.report_camera_refused,
          _Problem.failed => l10n.report_photo_failed,
        },
      ),
    if (_busy) const _Working(),
  ];

  Widget _chooseStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AssessmentBody(
      top: [
        _title(context, l10n.report_title),
        _Note(icon: Icons.lock_outline, text: l10n.report_intro),
        // Both buttons below open something that covers the 1990 button.
        _Note(icon: Icons.info_outline, text: l10n.report_camera_covers_1990),
        ..._status(l10n),
      ],
      bottom: [
        FilledButton.icon(
          onPressed: _busy ? null : () => _take(PhotoFrom.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(l10n.report_take_photo),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _take(PhotoFrom.library),
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(l10n.report_choose_photo),
        ),
      ],
    );
  }

  Widget _frameStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shown = _shown!;
    void change(ReportFrame frame) {
      // Not once the crop has been asked for: not even by a touch that
      // arrives before the editor has been rebuilt turned off.
      if (!_busy) setState(() => _frame = frame);
    }

    return AssessmentBody(
      top: [
        _title(context, l10n.report_frame_title),
        _Note(icon: Icons.lock_outline, text: l10n.report_frame_keep_out),
        _PictureBox(
          aspectRatio: shown.width / shown.height,
          // Off while the crop is made, for a finger already on the frame
          // too: the frame stays the one the crop is being made from.
          child: ReportFrameEditor(
            photo: shown,
            frame: _frame,
            onChanged: _busy ? null : change,
          ),
        ),
        Text(
          l10n.report_frame_hint,
          style: const TextStyle(color: AppColors.muted),
        ),
        ReportFrameButtons(frame: _frame, onChanged: _busy ? null : change),
        ..._status(l10n),
      ],
      bottom: [
        FilledButton(
          onPressed: _busy ? null : _makeCrop,
          child: Text(l10n.report_show_crop),
        ),
        OutlinedButton(
          onPressed: _back,
          child: Text(l10n.report_another_photo),
        ),
      ],
    );
  }

  Widget _checkStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final crop = _crop!;
    if (_pictureFailed) {
      // Nothing to see, so nothing to agree to: only the way back.
      return AssessmentBody(
        // No heading: "This is what will be sent" would be over nothing.
        top: [NoticeBox(text: l10n.report_photo_failed)],
        bottom: [
          OutlinedButton(
            onPressed: _back,
            child: Text(l10n.report_change_frame),
          ),
        ],
      );
    }
    return AssessmentBody(
      top: [
        _title(context, l10n.report_check_title),
        _PictureBox(
          aspectRatio: crop.width / crop.height,
          // The patient can make it bigger, to read whether a name is in
          // it. Bigger or not, it is the crop's own bytes that are drawn.
          child: ReportCropView(
            zoom: _zoom,
            child: Image(
              image: _pictureOf(crop),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              semanticLabel: l10n.report_check_title,
              // [frame] is null until the picture's pixels are there; the
              // build it is first set in is the one that paints them.
              frameBuilder: (context, child, frame, _) {
                if (frame != null && !_pictureDrawn) {
                  _pictureIs(crop, drawn: true);
                }
                return child;
              },
              errorBuilder: (context, _, _) {
                _pictureIs(crop, drawn: false);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
        Text(
          l10n.report_check_zoom_hint,
          style: const TextStyle(color: AppColors.muted),
        ),
        ReportCropZoomButtons(zoom: _zoom),
        _Note(icon: Icons.lock_outline, text: l10n.report_check_note),
      ],
      bottom: [
        // Not before the patient can see what it agrees to.
        FilledButton(
          onPressed: _pictureDrawn ? _use : null,
          child: Text(l10n.report_use),
        ),
        OutlinedButton(onPressed: _back, child: Text(l10n.report_change_frame)),
      ],
    );
  }
}

/// A picture in its own shape, as wide as the screen allows and no taller
/// than half of it, so there is always page beside it to scroll by.
class _PictureBox extends StatelessWidget {
  const _PictureBox({required this.aspectRatio, required this.child});

  final double aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: (height / 2).clamp(160, 560).toDouble(),
      ),
      child: Align(
        heightFactor: 1,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Something the patient is told before they act, in a box with an icon, so
/// it reads as a promise and not as a warning. With a lock: what happens to
/// the photo, and what to keep out of the frame. With the plain "i": that
/// the camera covers the 1990 button.
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.primary),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(icon, color: AppColors.primary),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Shown while the app waits for a photo or makes the crop. Waiting switches
/// nothing in the app bar off: the 1990 button dials as before (E1). While
/// the patient is in the phone's camera or photo chooser, though, neither
/// this nor the button can be seen: those cover the app.
class _Working extends StatelessWidget {
  const _Working();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        spacing: 12,
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context).report_working,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
