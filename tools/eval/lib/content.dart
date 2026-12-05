import 'dart:convert';
import 'dart:io';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:yaml/yaml.dart';

/// The bundle `tools/bundle` writes, with the prompt and schema read straight
/// from `content/model/`, so a prompt change can be measured before it is
/// bundled.
ContentBundle loadContent({required File bundle, required File modelSpec}) {
  final json = jsonDecode(bundle.readAsStringSync());
  if (json is! Map<String, Object?>) {
    throw FormatException('${bundle.path} must hold a JSON object');
  }
  final content = ContentBundle.fromJson(json);
  return ContentBundle(
    contentVersion: content.contentVersion,
    redFlags: content.redFlags,
    presentations: content.presentations,
    notCovered: content.notCovered,
    tipTopics: content.tipTopics,
    tips: content.tips,
    directory: content.directory,
    model: loadModelSpec(modelSpec),
  );
}

/// `content/model/model.yaml` as the app reads it from the bundle.
ModelSpec loadModelSpec(File file) => ModelSpec.fromJson(
  jsonDecode(jsonEncode(loadYaml(file.readAsStringSync())))
      as Map<String, Object?>,
);
