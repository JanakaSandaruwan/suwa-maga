import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Where the photo of a report comes from.
enum PhotoFrom { camera, library }

/// The patient has not let the app use the camera, or the phone does not
/// allow it. Choosing a photo still works.
class CameraRefused implements Exception {
  const CameraRefused();
}

/// The phone's camera and photo picker. [ImagePickerPhotoPicker] is the real
/// one; tests use a fake that writes real files.
abstract interface class PhotoPicker {
  /// Opens the camera or the picker and waits for the patient. Gives the
  /// path of the file the photo was written to, or null when the patient
  /// came back without one. Throws [CameraRefused] when the app may not use
  /// the camera.
  Future<String?> pick(PhotoFrom from);

  /// The files of a photo that was taken or chosen while Android had closed
  /// the app underneath the camera, so [pick] never returned it. Empty on a
  /// phone that keeps none.
  Future<List<String>> lost();
}

/// [PhotoPicker] through the `image_picker` plugin (1.2.4).
///
/// It opens the phone's own camera screen and photo picker, so the app draws
/// neither. What it needs:
///
/// - iPhone: `NSCameraUsageDescription` in `Info.plist`, or iOS ends the app
///   when the camera opens. Choosing a photo goes through the system picker
///   (PHPicker), which runs outside the app and asks for no permission.
/// - Android: nothing in the manifest. The camera is another app, opened
///   with an intent, so this app needs no camera permission.
///
/// What it writes, on the phone and nowhere else:
///
/// - iPhone: the photo as `image_picker_….jpg` in the app's temporary folder.
/// - Android, camera: an empty `….jpg` in the app's cache folder before the
///   camera opens, which the camera app fills. If the patient backs out of
///   the camera the plugin leaves that file there and does not say where.
/// - Android, chosen photo: a copy, under its own name, in a new folder in
///   the app's cache folder.
/// - Android: the path of a photo that came back while the app was closed,
///   in the plugin's own preferences, until the next call. [lost] reads it.
///
/// [ReportPhotoSource] deletes every one of these files.
class ImagePickerPhotoPicker implements PhotoPicker {
  /// Callers pass the plugin as `picker:`; tests pass a stand-in.
  ImagePickerPhotoPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// What the plugin answers when the patient has refused the camera, or the
  /// phone's settings forbid it.
  static const _refused = {'camera_access_denied', 'camera_access_restricted'};

  @override
  Future<String?> pick(PhotoFrom from) async {
    try {
      // No size and no quality: with either, the plugin on Android writes a
      // second, scaled file beside the first. No full metadata: with it the
      // plugin may ask iOS for the whole photo library.
      final file = await _picker.pickImage(
        source: switch (from) {
          PhotoFrom.camera => ImageSource.camera,
          PhotoFrom.library => ImageSource.gallery,
        },
        requestFullMetadata: false,
      );
      return file?.path;
    } on PlatformException catch (error) {
      if (_refused.contains(error.code)) throw const CameraRefused();
      rethrow;
    }
  }

  @override
  Future<List<String>> lost() async {
    // Only the Android side of the plugin keeps one; the others throw.
    if (defaultTargetPlatform != TargetPlatform.android) return const [];
    final response = await _picker.retrieveLostData();
    return [for (final file in response.files ?? const <XFile>[]) file.path];
  }
}

/// A folder the plugin writes photos to, and how to tell what it wrote there
/// from anything else in the folder.
class PluginFolder {
  const PluginFolder(this.directory, {this.files, this.folders});

  final Directory directory;

  /// The names of the plugin's own files and folders directly inside
  /// [directory]. Null when it writes none of that kind.
  final RegExp? files;
  final RegExp? folders;

  static const _uuid =
      '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
      '[0-9a-fA-F]{12}';

  /// A folder the plugin makes for one chosen photo on Android.
  static final uuidName = RegExp('^$_uuid\$');

  /// Where the plugin writes on this phone. On anything that is not a phone,
  /// such as the computer a test runs on, nowhere: the operating system is
  /// asked, not Flutter's target platform, which a test can set.
  static List<PluginFolder> forThisPhone() =>
      switch (Platform.operatingSystem) {
        'ios' => on(TargetPlatform.iOS, Directory.systemTemp),
        'android' => on(TargetPlatform.android, Directory.systemTemp),
        _ => const [],
      };

  /// Where the plugin writes on [platform], given what `Directory.systemTemp`
  /// is there.
  ///
  /// - iPhone: `NSTemporaryDirectory()`, which is `Directory.systemTemp`.
  ///   Files named `image_picker_….jpg` (or `.png`, `.gif`).
  /// - Android: `Context.getCacheDir()`, the `cache` folder of the app's own
  ///   data. `Directory.systemTemp` there is `code_cache`, its neighbour
  ///   (Flutter's `PathUtils.getCacheDirectory`). A camera photo is a file
  ///   named by a UUID and a number, `.jpg`; a chosen photo is in a folder
  ///   named by a UUID.
  ///
  /// Read from the plugin's source: `ImagePickerPhotoAssetUtil.swift` in
  /// `image_picker_ios` 0.8.13+16; `ImagePickerDelegate.java` and
  /// `FileUtils.java` in `image_picker_android` 0.8.13+25.
  static List<PluginFolder> on(TargetPlatform platform, Directory systemTemp) =>
      switch (platform) {
        TargetPlatform.iOS => [
          PluginFolder(systemTemp, files: RegExp(r'^image_picker_')),
        ],
        TargetPlatform.android => [
          PluginFolder(
            Directory('${systemTemp.parent.path}/cache'),
            files: RegExp('^$_uuid-?[0-9]+\\.jpg\$'),
            folders: uuidName,
          ),
        ],
        _ => const [],
      };
}

/// Gets one photo of a report from the camera or the picker and hands it on
/// as bytes, leaving no file of it on the phone.
///
/// The plugin writes the photo to a file. That file is deleted as soon as its
/// bytes are read, before [take] returns, whether or not it could be read.
/// So is whatever else the plugin left in its folders ([PluginFolder]): on
/// Android, the file of a camera the patient backed out of.
///
/// If the app is killed while the camera is open, none of that runs. So
/// [deleteStale] clears what a killed app left behind; the screen calls it
/// when it is first built.
///
/// What this cannot remove: a photo the patient took with the phone's own
/// camera app before, or one that app saves to the gallery by its own
/// choice. Those are the patient's, outside the app.
///
/// And what it will not touch: a file anywhere but in the plugin's own
/// folders. On both phones the pinned plugin hands back its own copy of the
/// photo, in its own folder. Its desktop sides hand back the user's own
/// file, and a later version could do so on a phone. Such a path is never
/// deleted, since it may be the patient's own photo. It is not read
/// either: a photo the app could not delete afterwards counts as one that
/// did not come back, and [take] throws.
class ReportPhotoSource {
  /// [folders] defaults to where the plugin writes on this phone. The plugin
  /// is made on the first use, [take] or [deleteStale]: making a source, or
  /// disposing one that was never used, asks the phone for nothing.
  ReportPhotoSource({this._picker, this._folders});

  PhotoPicker? _picker;
  final List<PluginFolder>? _folders;

  bool _taking = false;
  bool _disposed = false;
  Future<void>? _clearing;

  PhotoPicker get _pick => _picker ??= ImagePickerPhotoPicker();

  /// Opens the camera or the picker. Gives the photo's bytes, or null when
  /// the patient came back without a photo. No file of it is left when this
  /// returns or throws.
  ///
  /// Throws [CameraRefused] when the app may not use the camera, and
  /// whatever else went wrong: no camera on the phone, a file that cannot be
  /// read, an empty one, one that is not in the plugin's own folders.
  Future<Uint8List?> take(PhotoFrom from) async {
    if (_taking) throw StateError('Already taking a photo');
    _taking = true;
    try {
      // The plugin's next file must not be swept up by a clear in progress.
      await _clearing;
      if (_disposed) return null;
      String? path;
      try {
        path = await _pick.pick(from);
        // The screen has gone: the photo is not read at all.
        if (path == null || _disposed) return null;
        if (!_isPlugins(path)) {
          throw FileSystemException('Not in the plugin\'s folders', path);
        }
        final bytes = File(path).readAsBytesSync();
        if (bytes.isEmpty) throw FileSystemException('Empty photo', path);
        return bytes;
      } finally {
        if (path != null) _delete(path);
        _sweep();
      }
    } finally {
      _taking = false;
    }
  }

  /// Deletes what the plugin left on the phone: a photo that came back while
  /// the app was closed, and anything of its own in its folders. Does
  /// nothing while [take] is waiting for the patient, whose photo the plugin
  /// is about to write. Never throws.
  Future<void> deleteStale() =>
      _clearing ??= _deleteStale().whenComplete(() => _clearing = null);

  Future<void> _deleteStale() async {
    if (_taking) return;
    var lost = const <String>[];
    try {
      lost = await _pick.lost();
    } catch (_) {
      // The folders are swept all the same.
    }
    // [take] waits for this to end before it opens the camera, so nothing
    // the plugin is about to fill can be here yet.
    lost.forEach(_delete);
    _sweep();
  }

  /// A photo the patient is still taking is deleted, unread, when it comes
  /// back.
  void dispose() => _disposed = true;

  /// Whether [path] is inside one of the plugin's folders: only there is a
  /// file the plugin's copy, the app's to read and delete.
  ///
  /// Both are followed to where they really are before they are compared,
  /// so a folder that has two names (on an iPhone, `/var/…` and
  /// `/private/var/…`) is one folder, and a path that climbs out of the
  /// plugin's folder with `..` is outside it. A file whose folder is not
  /// there is in no folder of the plugin's.
  bool _isPlugins(String path) {
    final parent = _real(File(path).parent);
    if (parent == null) return false;
    for (final folder in _folders ?? PluginFolder.forThisPhone()) {
      final own = _real(folder.directory);
      if (own == null) continue;
      if (parent == own) return true;
      if (parent.startsWith('$own${Platform.pathSeparator}')) return true;
    }
    return false;
  }

  /// Where [directory] really is, with every link followed, or null when
  /// there is no such folder.
  static String? _real(Directory directory) {
    try {
      return directory.resolveSymbolicLinksSync();
    } on FileSystemException {
      return null;
    }
  }

  /// Deletes the file at [path] if it is in one of the plugin's folders,
  /// and leaves it alone if it is anywhere else. On Android a chosen photo
  /// is alone in a folder the plugin made for it: that folder goes too,
  /// once it is empty.
  void _delete(String path) {
    if (!_isPlugins(path)) return;
    final file = File(path);
    _quietly(() {
      if (file.existsSync()) file.deleteSync();
    });
    final folder = file.parent;
    if (PluginFolder.uuidName.hasMatch(_name(folder))) {
      // Not recursive: a folder that still holds something is left alone.
      _quietly(() {
        if (folder.existsSync()) folder.deleteSync();
      });
    }
  }

  /// Deletes the plugin's own files and folders from each of its folders.
  void _sweep() {
    for (final folder in _folders ?? PluginFolder.forThisPhone()) {
      final List<FileSystemEntity> entries;
      try {
        entries = folder.directory.listSync(followLinks: false);
      } on FileSystemException {
        continue;
      }
      for (final entry in entries) {
        final pattern = switch (entry) {
          File() => folder.files,
          Directory() => folder.folders,
          _ => null,
        };
        if (pattern == null || !pattern.hasMatch(_name(entry))) continue;
        _quietly(() => entry.deleteSync(recursive: true));
      }
    }
  }

  static String _name(FileSystemEntity entry) =>
      entry.path.split(Platform.pathSeparator).last;

  static void _quietly(void Function() delete) {
    try {
      delete();
    } on FileSystemException {
      // Gone already, or not ours to delete.
    }
  }
}
