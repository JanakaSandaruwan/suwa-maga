import 'dart:async';
import 'dart:developer' show reachabilityBarrier;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';

import 'flow_support.dart';

/// The flow owns the in-memory clip (#18, from the review of #38): it passes
/// it straight to `extract`, never stores it, and holds nothing once the call
/// completes, fails or times out. These tests let the garbage collector
/// decide: once the extractor has let go, nothing may still reach the clip.
/// The flow saves no session, so there is none for a clip to reach.
void main() {
  group('a spoken answer leaves no clip in the flow', () {
    for (final ending in _Ending.values) {
      testWidgets('when the call ${ending.name}', (tester) async {
        final model = _CallHolder();
        final rig = FlowRig(voice: true, extractor: model);
        await rig.pump(tester);
        await tapText(tester, 'Fever');
        await tapText(tester, 'No');

        final clip = _speak(rig, tester);
        await tester.pump();
        expect(rig.flow.question!.busy, isTrue);

        if (ending == _Ending.timesOut) {
          await tester.pump(rig.flow.timeout);
          expect(rig.flow.question!.notice, AssessmentNotice.tapOrType);
          expect(clip.audio.target, everyElement(0), reason: 'wiped');
          // Still mid-call, the extractor holds the clip; this shows the
          // check below can see a clip that is still reachable.
          await _collectGarbage(tester);
          expect(clip.answer.target, isNotNull);
        }

        model.settle(ending);
        await tester.pumpAndSettle();
        expect(
          showing(tester),
          ending == _Ending.completes ? Showing.check : Showing.question,
        );

        await _collectGarbage(tester);
        expect(clip.answer.target, isNull);
        expect(clip.audio.target, isNull);
      });
    }
  });
}

enum _Ending { completes, fails, timesOut }

/// Speaks a fresh clip on the question screen and keeps only weak
/// references to it, so this test holds nothing that keeps it alive.
({WeakReference<SpokenAnswer> answer, WeakReference<Uint8List> audio}) _speak(
  FlowRig rig,
  WidgetTester tester,
) {
  final clip = SpokenAnswer(
    Uint8List.fromList(List.filled(1024, 7)),
    mimeType: 'audio/mp4',
  );
  rig.flow.question!.onSpoken!(questionContext(tester), clip);
  return (answer: WeakReference(clip), audio: WeakReference(clip.audio));
}

/// An extractor that holds the request, clip and all, while the call is in
/// flight, as the real one does, and lets go when it settles.
class _CallHolder implements AnswerExtractor {
  ExtractionRequest? _request;
  Completer<ExtractionResult>? _call;

  @override
  Future<ExtractionResult> extract(ExtractionRequest request) {
    _request = request;
    return (_call = Completer()).future;
  }

  void settle(_Ending ending) {
    expect(_request, isNotNull);
    _request = null;
    final call = _call!;
    _call = null;
    if (ending == _Ending.fails) {
      call.completeError(const SocketException());
    } else {
      call.complete(
        const ExtractionResult(
          answers: {'q_days': 'under_3'},
          transcript: 'two days',
        ),
      );
    }
  }
}

/// One round's garbage, in bytes. A buffer this big does not fit in new
/// space, so the VM allocates it straight into old space.
const _bufferBytes = 1024 * 1024;

/// The most rounds [_collectGarbage] waits, far more than the 60 or so that
/// a wait takes.
const _maxRounds = 4096;

/// A buffer in old space that nothing holds.
WeakReference<Uint8List> _unheldBuffer() =>
    WeakReference(Uint8List(_bufferBytes));

/// Waits until the VM has collected the whole heap, which clears every weak
/// reference whose target nothing else reaches. Fails the test if it has not
/// by the end of [_maxRounds] rounds, so no test passes without it.
///
/// The collection is over when [reachabilityBarrier] has advanced by two and
/// a buffer allocated as the wait began, which nothing holds, is gone. The
/// barrier alone can mislead: the VM advances it when a collection starts as
/// well as when it ends, so two advances may be the end of a collection that
/// began while the clip was still held, then the start of the next. The
/// buffer goes only in a collection that began after the wait did.
///
/// Each round allocates one buffer in old space, which makes this thread
/// help the collector mark, so the collection finishes. Garbage that reaches
/// old space by outliving new space, as the rounds made before, gives the
/// collector work and no help: in some runs it never caught up, and the wait
/// went on for 190 s (#107).
Future<void> _collectGarbage(WidgetTester tester) async {
  final wait = await tester.runAsync(() async {
    final barrier = reachabilityBarrier;
    final unheld = _unheldBuffer();
    // Holds the latest buffer, so that no allocation is optimised away.
    final garbage = <Uint8List?>[null];
    var rounds = 0;
    while (rounds < _maxRounds &&
        (reachabilityBarrier < barrier + 2 || unheld.target != null)) {
      await Future<void>.delayed(Duration.zero);
      garbage[0] = Uint8List(_bufferBytes);
      rounds++;
    }
    return (
      advanced: reachabilityBarrier - barrier,
      unheldCollected: unheld.target == null,
    );
  });
  if (wait == null) {
    fail(
      'The wait for garbage collection threw; the error is reported above. '
      'The clip was not checked.',
    );
  }
  if (wait.advanced < 2 || !wait.unheldCollected) {
    fail(
      'Gave up waiting for garbage collection after $_maxRounds rounds of '
      '${_bufferBytes ~/ 1024} KB of garbage each. reachabilityBarrier '
      'advanced by ${wait.advanced}; the test waits for 2, since the VM '
      'advances it when a collection starts and again when it ends. The '
      'buffer that nothing holds was '
      '${wait.unheldCollected ? '' : 'not '}collected; the test waits for '
      'that too. The clip was not checked.',
    );
  }
}
