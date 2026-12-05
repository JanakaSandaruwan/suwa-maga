import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/content/content_loader.dart';
import 'package:suwa_maga/main.dart' show loadAssessmentFlow;

import '../fakes/fakes.dart';

/// Assets holding only [files].
class _Assets extends CachingAssetBundle {
  _Assets(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(Uint8List.fromList(text.codeUnits));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final text = files[key];
    if (text == null) throw FlutterError('Unable to load asset: $key');
    return text;
  }
}

void main() {
  test('with no content.json there is no flow, so the app runs on its '
      'placeholders, and the error is reported', () async {
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    final flow = await loadAssessmentFlow(assets: _Assets({}));

    expect(flow, isNull);
    expect(reported, hasLength(1));
    expect(reported.single.exception, isA<FlutterError>());
  });

  test('with content.json, the flow over it, voice off', () async {
    final flow = await loadAssessmentFlow(
      assets: _Assets({ContentLoader.assetPath: sampleContentJson()}),
    );

    expect(flow, isNotNull);
    expect(flow!.home.presentations.map((p) => p.id), ['sample_fever']);
    expect(flow.voice, isFalse);
    expect(flow.home.onSpoken, isNull);
  });
}
