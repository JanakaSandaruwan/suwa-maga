import 'dart:convert';

import 'package:flutter/services.dart';

import '../contracts/contracts.dart';

/// Loads the content bundle shipped inside the app, so it works offline from
/// the first launch (E2, Q3).
class ContentLoader {
  ContentLoader({AssetBundle? assets}) : _assets = assets ?? rootBundle;

  /// Written by `tools/bundle`; never committed.
  static const assetPath = 'assets/content.json';

  final AssetBundle _assets;

  /// Throws if the bundle is missing or malformed: the app must not run on
  /// partial clinical content.
  Future<ContentBundle> load() async {
    final json = jsonDecode(await _assets.loadString(assetPath, cache: false));
    if (json is! Map<String, Object?>) {
      throw const FormatException('content.json must hold a JSON object');
    }
    return ContentBundle.fromJson(json);
  }
}
