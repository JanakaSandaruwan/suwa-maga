import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:suwa_maga/features/report/report_photo_source.dart';

import 'report_test_support.dart';

// T75 (#165): the photo is not kept. The file the plugin writes is deleted
// as soon as it is read, and so is whatever else the plugin left: the file
// of a camera the patient backed out of, and what a killed app left behind.

/// Stands in for the plugin itself: records what it was asked, and answers
/// with [file], [error] or [lostData].
class FakeImagePicker extends ImagePicker {
  XFile? file;
  Object? error;
  LostDataResponse lostData = LostDataResponse.empty();

  final List<Map<String, Object?>> asked = [];
  int lostCalls = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    asked.add({
      'source': source,
      'maxWidth': maxWidth,
      'maxHeight': maxHeight,
      'imageQuality': imageQuality,
      'camera': preferredCameraDevice,
      'requestFullMetadata': requestFullMetadata,
    });
    if (error case final error?) throw error;
    return file;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async {
    lostCalls++;
    return lostData;
  }
}

void main() {
  late FakePhone storage;

  setUp(() => storage = FakePhone());

  final bytes = Uint8List.fromList([7, 8, 9]);

  group('ReportPhotoSource.take', () {
    test(
      'a camera photo comes back as bytes, its file already deleted',
      () async {
        final picker = FakePhotoPicker(storage, photo: bytes);

        final photo = await sourceFor(picker).take(PhotoFrom.camera);

        expect(picker.picks, [PhotoFrom.camera]);
        expect(picker.written, startsWith(storage.cache.path));
        expect(photo, [7, 8, 9]);
        expect(storage.left, isEmpty);
      },
    );

    test('a chosen photo comes back as bytes, and the copy and the folder '
        'made for it are deleted', () async {
      final picker = FakePhotoPicker(storage, photo: bytes);

      final photo = await sourceFor(picker).take(PhotoFrom.library);

      expect(picker.picks, [PhotoFrom.library]);
      // The picker kept the photo's own name, in a folder of its own.
      expect(picker.written, endsWith('/IMG_made_up.jpg'));
      expect(photo, [7, 8, 9]);
      expect(storage.left, isEmpty);
    });

    test('backing out of the camera gives nothing, and the empty file the '
        'plugin made for the photo is deleted', () async {
      final picker = FakePhotoPicker(storage);

      final photo = await sourceFor(picker).take(PhotoFrom.camera);

      expect(photo, isNull);
      // The plugin made it and never said where.
      expect(picker.written, isNotNull);
      expect(storage.left, isEmpty);
    });

    test(
      'backing out of the picker gives nothing and leaves nothing',
      () async {
        final picker = FakePhotoPicker(storage);

        expect(await sourceFor(picker).take(PhotoFrom.library), isNull);
        expect(storage.left, isEmpty);
      },
    );

    test('a refused camera is told apart, and leaves no file', () async {
      final picker = FakePhotoPicker(storage, error: const CameraRefused());

      await expectLater(
        sourceFor(picker).take(PhotoFrom.camera),
        throwsA(isA<CameraRefused>()),
      );
      expect(storage.left, isEmpty);
    });

    test('a camera that fails leaves no file', () async {
      final picker = FakePhotoPicker(storage, error: Exception('no camera'));

      await expectLater(
        sourceFor(picker).take(PhotoFrom.camera),
        throwsException,
      );
      expect(storage.left, isEmpty);
    });

    test('an empty photo is an error and leaves no file', () async {
      final picker = FakePhotoPicker(storage, photo: Uint8List(0));

      await expectLater(
        sourceFor(picker).take(PhotoFrom.camera),
        throwsA(isA<FileSystemException>()),
      );
      expect(storage.left, isEmpty);
    });

    test('a file that cannot be read is an error', () async {
      final source = ReportPhotoSource(
        picker: _PathOnly('${storage.cache.path}/not-there.jpg'),
        folders: storage.folders,
      );

      await expectLater(
        source.take(PhotoFrom.camera),
        throwsA(isA<FileSystemException>()),
      );
      expect(storage.left, isEmpty);
    });

    // From the review of PR #170 (finding 5). On both phones the pinned
    // plugin hands back its own copy of the photo, in its own folder. If it
    // ever hands back a path anywhere else, as its desktop sides do, that
    // may be the patient's own photo: the app does not delete it, and does
    // not use a photo it cannot delete afterwards.
    group('a path outside the plugin\'s folders', () {
      late File own;

      setUp(() {
        final gallery = Directory('${storage.systemTemp.path}/gallery')
          ..createSync();
        own = File('${gallery.path}/IMG_made_up.jpg')..writeAsBytesSync(bytes);
      });

      test('is not read and not deleted, and no photo comes of it', () async {
        final source = ReportPhotoSource(
          picker: _PathOnly(own.path),
          folders: storage.folders,
        );

        await expectLater(
          source.take(PhotoFrom.library),
          throwsA(isA<FileSystemException>()),
        );

        expect(own.readAsBytesSync(), bytes, reason: 'left as it was');
      });

      test('is left alone when the screen has gone before it comes back, '
          'too', () async {
        final gate = Completer<void>();
        final source = ReportPhotoSource(
          picker: _PathOnly(own.path, gate: gate),
          folders: storage.folders,
        );
        final taking = source.take(PhotoFrom.library);
        await pumpEventQueue();

        source.dispose();
        gate.complete();

        expect(await taking, isNull);
        expect(own.readAsBytesSync(), bytes);
      });

      test('is still outside when it is written as a way out of the '
          'plugin\'s folder', () async {
        final source = ReportPhotoSource(
          picker: _PathOnly(
            '${storage.cache.path}/../code_cache/gallery/IMG_made_up.jpg',
          ),
          folders: storage.folders,
        );

        await expectLater(
          source.take(PhotoFrom.library),
          throwsA(isA<FileSystemException>()),
        );

        expect(own.readAsBytesSync(), bytes);
      });

      test('is still outside when its folder only starts with the same '
          'name', () async {
        final beside = Directory('${storage.cache.path}_other')..createSync();
        final file = File('${beside.path}/photo.jpg')..writeAsBytesSync(bytes);
        final source = ReportPhotoSource(
          picker: _PathOnly(file.path),
          folders: storage.folders,
        );

        await expectLater(
          source.take(PhotoFrom.library),
          throwsA(isA<FileSystemException>()),
        );

        expect(file.readAsBytesSync(), bytes);
      });
    });

    test('a path into the plugin\'s folder by another name for it is the '
        'plugin\'s: read, then deleted', () async {
      // As on an iPhone, where the same folder is /var/… and /private/var/….
      final link = Link('${storage.cache.parent.path}/also_cache')
        ..createSync(storage.cache.path);
      addTearDown(() {
        if (link.existsSync()) link.deleteSync();
      });
      final written = File(
        '${storage.cache.path}/3f2b8c1e-0a4d-4e6f-9b7a-0000000000771.jpg',
      )..writeAsBytesSync(bytes);
      final source = ReportPhotoSource(
        picker: _PathOnly('${link.path}/${written.uri.pathSegments.last}'),
        folders: storage.folders,
      );

      expect(await source.take(PhotoFrom.camera), bytes);

      expect(written.existsSync(), isFalse);
      expect(storage.left, isEmpty);
    });

    test('other files in the cache folder are left alone', () async {
      // Not the plugin's: other names, a folder that is not a UUID, and a
      // photo-like file one level down.
      File('${storage.cache.path}/notes.jpg').writeAsBytesSync([1]);
      File('${storage.cache.path}/image_picker_1.jpg').writeAsBytesSync([1]);
      Directory('${storage.cache.path}/suwa_voice_x').createSync();
      File('${storage.cache.path}/suwa_voice_x/answer.m4a')
          .writeAsBytesSync([1]);
      File(
        '${storage.cache.path}/suwa_voice_x/'
        '3f2b8c1e-0a4d-4e6f-9b7a-0000000000991.jpg',
      ).writeAsBytesSync([1]);
      final before = storage.left.toSet();
      final picker = FakePhotoPicker(storage, photo: bytes);

      await sourceFor(picker).take(PhotoFrom.camera);
      await sourceFor(picker).take(PhotoFrom.library);

      expect(storage.left.toSet(), before);
    });

    test('a photo that comes back after the screen has gone is deleted '
        'unread', () async {
      final gate = Completer<void>();
      final picker = FakePhotoPicker(storage, photo: bytes, gate: gate);
      final source = sourceFor(picker);
      final taking = source.take(PhotoFrom.camera);
      await pumpEventQueue();

      source.dispose();
      gate.complete();

      expect(await taking, isNull);
      expect(storage.left, isEmpty);
    });

    test('two photos are not taken at once', () async {
      final gate = Completer<void>();
      final picker = FakePhotoPicker(storage, photo: bytes, gate: gate);
      final source = sourceFor(picker);
      final first = source.take(PhotoFrom.camera);
      await pumpEventQueue();

      await expectLater(source.take(PhotoFrom.library), throwsStateError);

      gate.complete();
      expect(await first, [7, 8, 9]);
      expect(picker.picks, [PhotoFrom.camera]);
      expect(storage.left, isEmpty);
    });

    // From the review of PR #170 (finding 8): this test had no expectation
    // and could not fail. It now listens to every message the app sends the
    // phone, and shows the listening works by the message the first use
    // sends.
    test('making one, and disposing it unused, asks the phone for nothing; '
        'the first use does', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final channels = <String>[];
      messenger.allMessagesHandler = (channel, handler, message) async {
        channels.add(channel);
        return null;
      };
      addTearDown(() => messenger.allMessagesHandler = null);

      ReportPhotoSource().dispose();
      await pumpEventQueue();

      expect(channels, isEmpty);

      // With no source of its own to stand in, a used one goes to the
      // plugin, which is not there on the computer a test runs on: the call
      // is heard, and fails.
      await expectLater(
        ReportPhotoSource().take(PhotoFrom.library),
        throwsA(isA<MissingPluginException>()),
      );

      expect(channels, isNotEmpty);
      expect(channels, everyElement(contains('image_picker')));
    });
  });

  group('ReportPhotoSource.deleteStale: what a killed app left behind', () {
    test('a photo the phone finished after the app was closed under the '
        'camera is deleted', () async {
      final picker = FakePhotoPicker(storage);
      final taken = picker.leave(PhotoFrom.camera, [1, 2, 3]);
      final chosen = picker.leave(PhotoFrom.library, [4, 5, 6]);
      picker.lostFiles = [taken, chosen];

      await sourceFor(picker).deleteStale();

      expect(picker.lostCalls, 1);
      expect(storage.left, isEmpty);
    });

    test(
      'the plugin\'s own files are deleted even when it lists none',
      () async {
        // Killed between the plugin writing the photo and the app reading it:
        // the plugin no longer knows of the file.
        final picker = FakePhotoPicker(storage)
          ..leave(PhotoFrom.camera, [1, 2, 3])
          ..leave(PhotoFrom.library, [4, 5, 6]);
        expect(storage.left, hasLength(3), reason: 'two files and a folder');

        await sourceFor(picker).deleteStale();

        expect(storage.left, isEmpty);
      },
    );

    test(
      'a plugin that cannot say what it lost does not stop the sweep',
      () async {
        final picker = FakePhotoPicker(storage, lostError: Exception('gone'))
          ..leave(PhotoFrom.camera, [1, 2, 3]);

        await sourceFor(picker).deleteStale();

        expect(storage.left, isEmpty);
      },
    );

    // From the review of PR #170 (finding 5): this used to be deleted.
    test('a lost file outside the plugin\'s folders is left alone: it may '
        'be the patient\'s own photo', () async {
      final elsewhere = Directory('${storage.systemTemp.path}/kept')
        ..createSync();
      final lost = File('${elsewhere.path}/photo.jpg')..writeAsBytesSync([1]);
      final picker = FakePhotoPicker(storage, lostFiles: [lost.path]);

      await sourceFor(picker).deleteStale();

      expect(lost.readAsBytesSync(), [1]);
    });

    test('so is one in a folder that is only named like the plugin\'s, and '
        'the folder with it', () async {
      // A UUID for a name, as the plugin gives the folder of a chosen
      // photo, but not in the plugin's cache folder.
      final folder = Directory(
        '${storage.systemTemp.path}/3f2b8c1e-0a4d-4e6f-9b7a-000000000042',
      )..createSync();
      final lost = File('${folder.path}/photo.jpg')..writeAsBytesSync([1]);
      final picker = FakePhotoPicker(storage, lostFiles: [lost.path]);

      await sourceFor(picker).deleteStale();

      expect(lost.readAsBytesSync(), [1]);
    });

    test('a lost file that is no longer there is no error', () async {
      final picker = FakePhotoPicker(
        storage,
        lostFiles: [
          '${storage.cache.path}/gone.jpg',
          '${storage.cache.path}/no-such-folder/gone.jpg',
          '/no/such/place/gone.jpg',
        ],
      )..leave(PhotoFrom.camera, [1, 2, 3]);

      await sourceFor(picker).deleteStale();

      expect(storage.left, isEmpty, reason: 'the rest is still swept');
    });

    test('nothing is deleted while the camera is open', () async {
      final gate = Completer<void>();
      final picker = FakePhotoPicker(storage, photo: bytes, gate: gate);
      final source = sourceFor(picker);
      final taking = source.take(PhotoFrom.camera);
      await pumpEventQueue();
      // The empty file the camera app is about to fill.
      expect(storage.left, hasLength(1));

      await source.deleteStale();

      expect(storage.left, hasLength(1));
      expect(picker.lostCalls, 0);
      gate.complete();
      expect(await taking, [7, 8, 9]);
      expect(storage.left, isEmpty);
    });

    test(
      'the camera opens only once a clear in progress has finished',
      () async {
        final picker = _SlowLost(storage, photo: bytes);
        final source = sourceFor(picker);
        final clearing = source.deleteStale();
        final taking = source.take(PhotoFrom.camera);
        await pumpEventQueue();

        expect(picker.picks, isEmpty, reason: 'still clearing');

        picker.lostGate.complete();
        await clearing;
        expect(await taking, [7, 8, 9]);
        expect(picker.picks, [PhotoFrom.camera]);
        expect(storage.left, isEmpty);
      },
    );

    test('a folder that is not there is no error', () async {
      final source = ReportPhotoSource(
        picker: FakePhotoPicker(storage),
        folders: [PluginFolder(Directory('${storage.cache.path}/missing'))],
      );

      await source.deleteStale();
    });
  });

  group('PluginFolder', () {
    final systemTemp = Directory('/data/user/0/app/code_cache');

    test('on Android is the cache folder beside Directory.systemTemp, with '
        'the names the plugin gives a camera photo and a chosen one', () {
      final folder = PluginFolder.on(TargetPlatform.android, systemTemp).single;

      expect(folder.directory.path, '/data/user/0/app/cache');
      const uuid = '0f8fad5b-d9cb-469f-a165-70867728950e';
      // File.createTempFile(uuid, ".jpg"): the UUID, a number, the suffix.
      expect(folder.files!.hasMatch('${uuid}1234567890123456789.jpg'), isTrue);
      expect(folder.files!.hasMatch('$uuid-42.jpg'), isTrue);
      expect(folder.folders!.hasMatch(uuid), isTrue);
      for (final other in [
        'photo.jpg',
        '$uuid.jpg',
        '${uuid}12.png',
        'x${uuid}12.jpg',
        '${uuid}12.jpg.bak',
        'scaled_${uuid}12.jpg',
      ]) {
        expect(folder.files!.hasMatch(other), isFalse, reason: other);
      }
      for (final other in ['cache', 'suwa_voice_1', '${uuid}x', 'x$uuid']) {
        expect(folder.folders!.hasMatch(other), isFalse, reason: other);
      }
    });

    test('on iPhone is Directory.systemTemp, with the plugin\'s file name '
        'and no folders', () {
      final temp = Directory('/private/var/mobile/app/tmp');
      final folder = PluginFolder.on(TargetPlatform.iOS, temp).single;

      expect(folder.directory.path, temp.path);
      expect(folder.files!.hasMatch('image_picker_0F8FAD5B-D9CB.jpg'), isTrue);
      expect(folder.files!.hasMatch('my_image_picker_1.jpg'), isFalse);
      expect(folder.files!.hasMatch('answer.m4a'), isFalse);
      expect(folder.folders, isNull);
    });

    test('is nowhere on anything else, the computer the tests run on '
        'included', () {
      expect(PluginFolder.on(TargetPlatform.macOS, systemTemp), isEmpty);
      expect(PluginFolder.on(TargetPlatform.linux, systemTemp), isEmpty);
      expect(PluginFolder.forThisPhone(), isEmpty);
    });

    test('a file the iPhone plugin wrote is swept from the temporary '
        'folder', () async {
      File('${storage.systemTemp.path}/image_picker_ABC.jpg')
          .writeAsBytesSync([1]);
      File('${storage.systemTemp.path}/keep.txt').writeAsBytesSync([1]);
      final source = ReportPhotoSource(
        picker: FakePhotoPicker(storage),
        folders: PluginFolder.on(TargetPlatform.iOS, storage.systemTemp),
      );

      await source.deleteStale();

      expect(storage.systemTemp.listSync().map((e) => e.path.split('/').last), [
        'keep.txt',
      ]);
    });
  });

  group('ImagePickerPhotoPicker', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('asks the plugin for the camera, with no full metadata and no '
        'second, scaled file', () async {
      final plugin = FakeImagePicker()..file = XFile('/made/up/photo.jpg');

      final path = await ImagePickerPhotoPicker(picker: plugin)
          .pick(PhotoFrom.camera);

      expect(path, '/made/up/photo.jpg');
      expect(plugin.asked.single, {
        'source': ImageSource.camera,
        'maxWidth': null,
        'maxHeight': null,
        'imageQuality': null,
        'camera': CameraDevice.rear,
        'requestFullMetadata': false,
      });
    });

    test('asks the plugin for the photo picker the same way', () async {
      final plugin = FakeImagePicker()..file = XFile('/made/up/chosen.png');

      final path = await ImagePickerPhotoPicker(picker: plugin)
          .pick(PhotoFrom.library);

      expect(path, '/made/up/chosen.png');
      expect(plugin.asked.single['source'], ImageSource.gallery);
      expect(plugin.asked.single['requestFullMetadata'], isFalse);
    });

    test('gives no path when the patient backs out', () async {
      expect(
        await ImagePickerPhotoPicker(picker: FakeImagePicker())
            .pick(PhotoFrom.camera),
        isNull,
      );
    });

    for (final code in ['camera_access_denied', 'camera_access_restricted']) {
      test('$code from the plugin is a refused camera', () async {
        final plugin = FakeImagePicker()..error = PlatformException(code: code);

        await expectLater(
          ImagePickerPhotoPicker(picker: plugin).pick(PhotoFrom.camera),
          throwsA(isA<CameraRefused>()),
        );
      });
    }

    test('any other error from the plugin is passed on', () async {
      final plugin = FakeImagePicker()
        ..error = PlatformException(code: 'no_available_camera');

      await expectLater(
        ImagePickerPhotoPicker(picker: plugin).pick(PhotoFrom.camera),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'no_available_camera',
          ),
        ),
      );
    });

    test('on Android, asks the plugin what it lost', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final plugin = FakeImagePicker()
        ..lostData = LostDataResponse(
          file: XFile('/made/up/a.jpg'),
          files: [XFile('/made/up/a.jpg'), XFile('/made/up/b.jpg')],
        );

      final lost = await ImagePickerPhotoPicker(picker: plugin).lost();

      expect(lost, ['/made/up/a.jpg', '/made/up/b.jpg']);
      expect(plugin.lostCalls, 1);
    });

    test('on Android, nothing lost is an empty list', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      expect(
        await ImagePickerPhotoPicker(picker: FakeImagePicker()).lost(),
        isEmpty,
      );
    });

    test('on iPhone, where the plugin keeps none and would throw, it is '
        'not asked', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final plugin = FakeImagePicker();

      expect(await ImagePickerPhotoPicker(picker: plugin).lost(), isEmpty);
      expect(plugin.lostCalls, 0);
    });
  });
}

/// A picker that gives a path and writes nothing there.
class _PathOnly implements PhotoPicker {
  _PathOnly(this.path, {this.gate});

  final String path;

  /// When set, [pick] waits for it, as for the patient in the picker.
  final Completer<void>? gate;

  @override
  Future<String?> pick(PhotoFrom from) async {
    await gate?.future;
    return path;
  }

  @override
  Future<List<String>> lost() async => const [];
}

/// A picker whose [lost] waits for [lostGate].
class _SlowLost extends FakePhotoPicker {
  _SlowLost(super.phone, {super.photo});

  final lostGate = Completer<void>();

  @override
  Future<List<String>> lost() async {
    await lostGate.future;
    return super.lost();
  }
}
