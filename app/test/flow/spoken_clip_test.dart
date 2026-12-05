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
          await tester.runAsync(_collectGarbage);
          expect(clip.answer.target, isNotNull);
        }

        model.settle(ending);
        await tester.pumpAndSettle();
        expect(
          showing(tester),
          ending == _Ending.completes ? Showing.check : Showing.question,
        );

        await tester.runAsync(_collectGarbage);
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

/// Allocates until the VM has run two full garbage collections, which clear
/// every weak reference whose target nothing else reaches.
Future<void> _collectGarbage() async {
  final barrier = reachabilityBarrier;
  final garbage = <List<Object>>[];
  while (reachabilityBarrier < barrier + 2) {
    await Future<void>.delayed(Duration.zero);
    garbage.add(List<Object>.generate(20000, (i) => Object()));
    if (garbage.length > 50) garbage.removeAt(0);
  }
}
