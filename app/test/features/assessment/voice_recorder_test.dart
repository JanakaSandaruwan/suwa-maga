import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/voice_input.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';

import 'assessment_test_support.dart';

// #15: the recording file is deleted as soon as its bytes are read, before
// the answer leaves the screen, and on cancel, on failure and on dispose.
void main() {
  late Directory root;

  setUp(() => root = tempRoot());

  group('VoiceClipRecorder', () {
    test('records to a file, then hands back its bytes with the file '
        'already deleted', () async {
      final mic = FakeMicrophone(bytes: [7, 8, 9]);
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);

      expect(await recorder.start(), isTrue);
      expect(mic.path, startsWith(root.path));
      expect(File(mic.path!).existsSync(), isTrue);

      final clip = await recorder.finish();

      expect(clip.audio, [7, 8, 9]);
      expect(clip.mimeType, 'audio/mp4');
      expect(leftIn(root), isEmpty);
    });

    test('a cancelled take leaves no file', () async {
      final mic = FakeMicrophone();
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);
      await recorder.start();

      await recorder.cancel();

      expect(mic.log, contains('cancel'));
      expect(leftIn(root), isEmpty);
    });

    test('a microphone that fails to start leaves no file', () async {
      final recorder = VoiceClipRecorder(
        microphone: FakeMicrophone(startError: Exception('busy')),
        tempRoot: root,
      );

      await expectLater(recorder.start(), throwsException);
      expect(leftIn(root), isEmpty);
    });

    test('a microphone that fails to stop leaves no file', () async {
      final recorder = VoiceClipRecorder(
        microphone: FakeMicrophone(stopError: Exception('lost')),
        tempRoot: root,
      );
      await recorder.start();

      await expectLater(recorder.finish(), throwsException);
      expect(leftIn(root), isEmpty);
    });

    test('an empty take is an error and leaves no file', () async {
      final recorder = VoiceClipRecorder(
        microphone: FakeMicrophone(bytes: const []),
        tempRoot: root,
      );
      await recorder.start();

      await expectLater(recorder.finish(), throwsA(isA<FileSystemException>()));
      expect(leftIn(root), isEmpty);
    });

    test('a refused microphone records nothing', () async {
      final mic = FakeMicrophone(allowed: false);
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);

      expect(await recorder.start(), isFalse);
      expect(mic.log, ['hasPermission']);
      expect(leftIn(root), isEmpty);
    });

    test('dispose mid-recording deletes the take at once, then stops the '
        'microphone', () async {
      final mic = FakeMicrophone();
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);
      await recorder.start();

      recorder.dispose();

      expect(leftIn(root), isEmpty, reason: 'deleted synchronously');
      await pumpEventQueue();
      expect(mic.log, containsAllInOrder(['cancel', 'dispose']));
      expect(leftIn(root), isEmpty);
    });

    test('dispose while the microphone is starting leaves no file', () async {
      final gate = Completer<void>();
      final mic = FakeMicrophone(startGate: gate);
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);
      final started = recorder.start();
      await pumpEventQueue();
      expect(leftIn(root), isNotEmpty);

      recorder.dispose();
      gate.complete();

      expect(await started, isFalse);
      expect(leftIn(root), isEmpty);
    });

    test('dispose while finishing leaves no file and no answer', () async {
      final gate = Completer<void>();
      final mic = FakeMicrophone(stopGate: gate);
      final recorder = VoiceClipRecorder(microphone: mic, tempRoot: root);
      await recorder.start();
      final finished = recorder.finish();
      await pumpEventQueue();

      recorder.dispose();
      expect(leftIn(root), isEmpty);
      gate.complete();

      await expectLater(finished, throwsStateError);
      expect(leftIn(root), isEmpty);
    });

    test('building one touches no platform code until it records', () {
      // The real microphone is created on the first start, so a screen can
      // be built and disposed in a test or with no microphone at all.
      VoiceClipRecorder().dispose();
    });
  });

  group('VoiceController', () {
    test('a finished take reaches onClip after its file is deleted', () async {
      final clips = <SpokenAnswer>[];
      final filesAtDelivery = <List<FileSystemEntity>>[];
      final voice = VoiceController(
        recorder: VoiceClipRecorder(
          microphone: FakeMicrophone(bytes: [5, 5]),
          tempRoot: root,
        ),
        onClip: (clip) {
          filesAtDelivery.add(leftIn(root));
          clips.add(clip);
        },
      );
      addTearDown(voice.dispose);

      await voice.start();
      expect(voice.status, VoiceStatus.recording);
      await voice.finish();

      expect(clips.single.audio, [5, 5]);
      expect(filesAtDelivery.single, isEmpty);
      expect(voice.status, VoiceStatus.idle);
      expect(voice.problem, isNull);
    });

    test('a take ends by itself at the length limit', () async {
      final clips = <SpokenAnswer>[];
      final voice = VoiceController(
        recorder: VoiceClipRecorder(
          microphone: FakeMicrophone(),
          tempRoot: root,
        ),
        onClip: clips.add,
        maxLength: const Duration(milliseconds: 10),
      );
      addTearDown(voice.dispose);

      await voice.start();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(clips, hasLength(1));
      expect(leftIn(root), isEmpty);
    });

    test('cancelled while the microphone starts: nothing is sent and no file '
        'is left', () async {
      final gate = Completer<void>();
      final mic = FakeMicrophone(startGate: gate);
      final clips = <SpokenAnswer>[];
      final voice = VoiceController(
        recorder: VoiceClipRecorder(microphone: mic, tempRoot: root),
        onClip: clips.add,
      );
      addTearDown(voice.dispose);

      final started = voice.start();
      await pumpEventQueue();
      await voice.cancel();
      gate.complete();
      await started;

      expect(voice.status, VoiceStatus.idle);
      expect(mic.log, contains('cancel'));
      expect(clips, isEmpty);
      expect(leftIn(root), isEmpty);
    });

    test('a failure or a refusal is reported, not sent', () async {
      for (final (mic, problem) in [
        (FakeMicrophone(startError: Exception('busy')), VoiceProblem.failed),
        (FakeMicrophone(allowed: false), VoiceProblem.noPermission),
        (FakeMicrophone(bytes: const []), VoiceProblem.failed),
      ]) {
        final clips = <SpokenAnswer>[];
        final voice = VoiceController(
          recorder: VoiceClipRecorder(microphone: mic, tempRoot: root),
          onClip: clips.add,
        );

        await voice.start();
        await voice.finish();

        expect(voice.problem, problem);
        expect(voice.status, VoiceStatus.idle);
        expect(clips, isEmpty);
        expect(leftIn(root), isEmpty);
        voice.dispose();
      }
    });

    test(
      'disposed mid-recording: no clip is sent and no file is left',
      () async {
        final clips = <SpokenAnswer>[];
        final voice = VoiceController(
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
          onClip: clips.add,
        );
        await voice.start();

        voice.dispose();

        expect(leftIn(root), isEmpty);
        await pumpEventQueue();
        expect(clips, isEmpty);
      },
    );
  });
}
