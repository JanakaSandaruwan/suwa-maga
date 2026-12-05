import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import 'assessment_layout.dart';
import 'voice_recorder.dart';

enum VoiceStatus { idle, starting, recording, finishing }

/// Why the last take gave no answer; the screen says so and asks the patient
/// to tap or type instead, or only to type on the open prompt, which has
/// nothing to tap (C3).
enum VoiceProblem { noPermission, failed }

/// One screen's voice input: tap to start, tap Done to send, or Cancel. Tap
/// rather than hold, so no action is gesture-only (Q7).
///
/// A take that finishes goes to [onClip] as bytes, its file already deleted.
/// [dispose] deletes any take in progress.
class VoiceController extends ChangeNotifier {
  VoiceController({
    required this._recorder,
    required this.onClip,
    this.maxLength = const Duration(seconds: 30),
  });

  final VoiceClipRecorder _recorder;

  /// Called with each finished take, unless the controller is disposed first.
  final void Function(SpokenAnswer clip) onClip;

  /// A take ends by itself after this long: the clip stays short.
  final Duration maxLength;

  VoiceStatus _status = VoiceStatus.idle;
  VoiceProblem? _problem;
  Timer? _limit;
  int _takes = 0;
  bool _disposed = false;

  VoiceStatus get status => _status;
  VoiceProblem? get problem => _problem;

  /// True from tapping speak until the take is sent or thrown away.
  bool get active => _status != VoiceStatus.idle;

  Future<void> start() async {
    if (_status != VoiceStatus.idle) return;
    final take = ++_takes;
    _set(VoiceStatus.starting, null);
    final bool allowed;
    try {
      allowed = await _recorder.start();
    } catch (_) {
      if (!_disposed && take == _takes) {
        _set(VoiceStatus.idle, VoiceProblem.failed);
      }
      return;
    }
    if (_disposed) return;
    if (take != _takes) {
      // Cancelled while the microphone was starting.
      if (allowed) await _recorder.cancel();
      return;
    }
    if (!allowed) {
      _set(VoiceStatus.idle, VoiceProblem.noPermission);
      return;
    }
    _limit = Timer(maxLength, finish);
    _set(VoiceStatus.recording, null);
  }

  /// Sends the take: its file is deleted, then [onClip] gets the bytes.
  Future<void> finish() async {
    if (_status != VoiceStatus.recording) return;
    final take = _takes;
    _limit?.cancel();
    _set(VoiceStatus.finishing, null);
    SpokenAnswer? clip;
    try {
      clip = await _recorder.finish();
    } catch (_) {
      clip = null;
    }
    if (_disposed || take != _takes) {
      // Thrown away while finishing: the bytes never leave the screen.
      clip?.audio.fillRange(0, clip.audio.length, 0);
      return;
    }
    _set(VoiceStatus.idle, clip == null ? VoiceProblem.failed : null);
    if (clip != null) onClip(clip);
  }

  /// Throws the take away, deleting its file. A take already finishing is
  /// not sent.
  Future<void> cancel() async {
    if (_status == VoiceStatus.idle) return;
    final wasRecording = _status == VoiceStatus.recording;
    _takes++;
    _limit?.cancel();
    _set(VoiceStatus.idle, null);
    if (wasRecording) {
      try {
        await _recorder.cancel();
      } catch (_) {
        // The file is deleted whether or not the microphone stopped cleanly.
      }
    }
  }

  /// Deletes takes a killed app left behind ([VoiceClipRecorder.deleteStale]).
  void clearStale() => _recorder.deleteStale();

  @override
  void dispose() {
    _disposed = true;
    _limit?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  void _set(VoiceStatus status, VoiceProblem? problem) {
    if (_disposed) return;
    _status = status;
    _problem = problem;
    notifyListeners();
  }
}

/// For a screen that records. When it is first built it deletes takes a
/// killed app left behind. A take in progress is thrown away, its file
/// deleted, as soon as the screen stops being the one the patient sees:
/// another screen or a dialog covers it (tips, the emergency card, the
/// language screen), or the app is hidden (the 1990 button opening the
/// dialler, the home button, the screen turned off). Nothing records behind
/// the patient's back.
///
/// The app going merely inactive, as it does under the microphone permission
/// dialog, keeps the take.
mixin VoiceScreen<T extends StatefulWidget> on State<T> {
  /// This screen's voice input. The state disposes it.
  VoiceController get voice;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    voice.clearStale();
    _lifecycle = AppLifecycleListener(onHide: voice.cancel);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false) voice.cancel();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }
}

/// Shown in place of the inputs while a take is recording.
class VoicePanel extends StatelessWidget {
  const VoicePanel({super.key, required this.voice});

  final VoiceController voice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recording = voice.status == VoiceStatus.recording;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.primary, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 10,
            children: [
              const Icon(Icons.mic, color: AppColors.primary),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.assessment_listening,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          Row(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: recording ? voice.cancel : null,
                  child: Text(l10n.assessment_cancel),
                ),
              ),
              Expanded(
                child: FilledButton(
                  onPressed: recording ? voice.finish : null,
                  child: Text(l10n.assessment_done),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Says why the last take gave no answer, if it didn't. With [openPrompt],
/// the wording for the open prompt after "Something else", which has nothing
/// to tap (C3).
class VoiceProblemNotice extends StatelessWidget {
  const VoiceProblemNotice({
    super.key,
    required this.problem,
    this.openPrompt = false,
  });

  final VoiceProblem problem;

  /// True on the open prompt: the notice asks only for typing, not a tap.
  final bool openPrompt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NoticeBox(
      text: switch ((problem, openPrompt)) {
        (VoiceProblem.noPermission, false) =>
          l10n.assessment_voice_no_permission,
        (VoiceProblem.noPermission, true) =>
          l10n.assessment_voice_open_no_permission,
        (VoiceProblem.failed, false) => l10n.assessment_voice_failed,
        (VoiceProblem.failed, true) => l10n.assessment_voice_open_failed,
      },
    );
  }
}
