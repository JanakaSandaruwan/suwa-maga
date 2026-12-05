import 'dart:async';
import 'dart:io';

import 'package:record/record.dart';

import '../../core/contracts/contracts.dart';

/// The phone's microphone, recording to a file. [RecordMicrophone] is the
/// real one; tests use a fake that writes real files.
abstract interface class Microphone {
  /// Asks for the microphone permission if it hasn't been asked yet. False
  /// when the patient has refused it.
  Future<bool> hasPermission();

  /// Starts recording to the file at [path].
  Future<void> start(String path);

  /// Ends the take. The file is complete when this returns.
  Future<void> stop();

  /// Ends the take and discards it.
  Future<void> cancel();

  Future<void> dispose();
}

/// [Microphone] through the `record` package.
class RecordMicrophone implements Microphone {
  final AudioRecorder _recorder = AudioRecorder();

  /// AAC in an MP4 container (.m4a), mono at 16 kHz: small, and enough for
  /// speech.
  static const config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    sampleRate: 16000,
    numChannels: 1,
    bitRate: 32000,
  );

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path) => _recorder.start(config, path: path);

  @override
  Future<void> stop() async {
    await _recorder.stop();
  }

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Future<void> dispose() => _recorder.dispose();
}

/// Records one spoken answer to a temporary file and hands it on as bytes.
///
/// The file is deleted as soon as its bytes are read, before [finish]
/// returns, so it is gone before the answer leaves the screen. It is also
/// deleted when the take is cancelled, when recording fails, and when the
/// screen is disposed ([dispose] deletes it synchronously). No file outlives
/// the screen (#15, docs/review-checklist.md section 2).
///
/// If the app is killed mid-recording (swiped away, or killed in the
/// background during a 1990 call), none of that runs. So [deleteStale]
/// clears what a killed app left behind: before every take, and when a
/// screen that records is first built.
class VoiceClipRecorder {
  /// [tempRoot] defaults to the system temporary folder (the app's cache
  /// folder on Android and iOS). The microphone is created on the first
  /// [start], so building a screen touches no platform code.
  VoiceClipRecorder({this._microphone, this._tempRoot});

  /// The type [RecordMicrophone.config] writes.
  static const mimeType = 'audio/mp4';
  static const _fileName = 'answer.m4a';
  static const _prefix = 'suwa_voice_';

  /// Takes in progress in this process. A folder not listed here was left by
  /// an earlier run of the app.
  static final Set<String> _live = {};

  Microphone? _microphone;
  final Directory? _tempRoot;

  /// The current take's own folder, from [start] until it is deleted.
  Directory? _take;
  bool _disposed = false;

  Microphone get _mic => _microphone ??= RecordMicrophone();

  Directory get _root => _tempRoot ?? Directory.systemTemp;

  /// Deletes every take folder under the temporary folder that no recorder in
  /// this process is using: what an app killed mid-recording left behind.
  void deleteStale() {
    final List<FileSystemEntity> entries;
    try {
      entries = _root.listSync();
    } on FileSystemException {
      return;
    }
    for (final entry in entries) {
      final name = entry.path.split(Platform.pathSeparator).last;
      if (entry is! Directory ||
          !name.startsWith(_prefix) ||
          _live.contains(entry.path)) {
        continue;
      }
      try {
        entry.deleteSync(recursive: true);
      } on FileSystemException {
        // Gone already, or not ours to delete.
      }
    }
  }

  /// Starts a take. Completes with false, and records nothing, when the
  /// patient has refused the microphone. Throws if recording can't start,
  /// leaving no file behind.
  Future<bool> start() async {
    if (_disposed) throw StateError('VoiceClipRecorder is disposed');
    if (_take != null) throw StateError('Already recording');
    if (!await _mic.hasPermission() || _disposed) return false;
    deleteStale();
    final take = _take = _root.createTempSync(_prefix);
    _live.add(take.path);
    try {
      await _mic.start(_file(take).path);
    } catch (_) {
      _delete(take);
      rethrow;
    }
    if (_disposed) {
      // Disposed while starting: stop the microphone and delete again.
      await _quietly(_mic.cancel);
      _delete(take);
      return false;
    }
    return true;
  }

  /// Ends the take and returns it as a [SpokenAnswer]. The file is deleted
  /// before this returns, whether reading it worked or not. Throws if the take
  /// is empty or can't be read.
  Future<SpokenAnswer> finish() async {
    final take = _take;
    if (take == null) throw StateError('Not recording');
    try {
      await _mic.stop();
      if (_disposed) throw StateError('VoiceClipRecorder is disposed');
      final bytes = _file(take).readAsBytesSync();
      if (bytes.isEmpty) {
        throw FileSystemException('Empty recording', _file(take).path);
      }
      return SpokenAnswer(bytes, mimeType: mimeType);
    } finally {
      _delete(take);
    }
  }

  /// Ends the take, if any, and deletes it.
  Future<void> cancel() async {
    final take = _take;
    if (take == null) return;
    try {
      await _mic.cancel();
    } finally {
      _delete(take);
    }
  }

  /// Deletes the current take at once, then stops and releases the
  /// microphone. Synchronous, so the file is gone when the screen is.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final take = _take;
    if (take != null) _delete(take);
    final mic = _microphone;
    if (mic == null) return;
    unawaited(() async {
      await _quietly(mic.cancel);
      await _quietly(mic.dispose);
      // In case the platform recorder wrote again before it stopped.
      if (take != null) _delete(take);
    }());
  }

  File _file(Directory take) => File('${take.path}/$_fileName');

  void _delete(Directory take) {
    if (identical(_take, take)) _take = null;
    _live.remove(take.path);
    try {
      if (take.existsSync()) take.deleteSync(recursive: true);
    } on FileSystemException {
      // Already gone.
    }
  }

  static Future<void> _quietly(Future<void> Function() call) async {
    try {
      await call();
    } catch (_) {
      // The take is being thrown away; nothing to report.
    }
  }
}
