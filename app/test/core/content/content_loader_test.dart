import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/content/content_loader.dart';

import '../../fakes/fakes.dart';

class _StringAssets extends CachingAssetBundle {
  _StringAssets(this.files);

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
  test('loads assets/content.json', () async {
    final loader = ContentLoader(
      assets: _StringAssets({ContentLoader.assetPath: sampleContentJson()}),
    );

    final bundle = await loader.load();

    expect(bundle.contentVersion, 'sample-1');
    expect(bundle.presentations.single.id, 'sample_fever');
  });

  test('fails when the bundle is missing', () async {
    final loader = ContentLoader(assets: _StringAssets({}));

    await expectLater(loader.load(), throwsA(isA<FlutterError>()));
  });

  test('fails when the bundle is not a JSON object', () async {
    final loader = ContentLoader(
      assets: _StringAssets({ContentLoader.assetPath: '[]'}),
    );

    await expectLater(loader.load(), throwsFormatException);
  });
}
