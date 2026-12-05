import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'core/content/content_loader.dart';
import 'core/contracts/contracts.dart';
import 'engine/card/content_card_builder.dart';
import 'engine/differential/table_differential_engine.dart';
import 'engine/redflags/content_red_flag_matcher.dart';
import 'features/assessment/assessment_scope.dart';
import 'flow/assessment_flow.dart';
import 'gemini/firebase_gemini_transport.dart';
import 'storage/stores.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrap();
  final app = await SuwaMagaApp.load(languageStore: createLanguageStore());
  final flow = await loadAssessmentFlow();
  runApp(flow == null ? app : AssessmentScope(driver: flow, child: app));
}

/// The assessment over the content bundle shipped inside the app, so the
/// button-only path works offline (Q3). Null when there is no bundle, before
/// `tools/bundle` has run: the assessment screens then stay on their
/// placeholders, and the 1990 button and the emergency card still work
/// (E1, E2). [assets] defaults to the app's own; tests pass their own.
Future<AssessmentFlow?> loadAssessmentFlow({AssetBundle? assets}) async {
  final ContentBundle content;
  try {
    content = await ContentLoader(assets: assets).load();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'suwa_maga',
        context: ErrorDescription('loading the content bundle'),
      ),
    );
    return null;
  }
  return AssessmentFlow(
    content: content,
    redFlags: ContentRedFlagMatcher(content.redFlags.rules),
    engine: TableDifferentialEngine(content),
    cards: ContentCardBuilder(content),
    // Until Firebase is started (T03), every call fails and the screen asks
    // the patient to tap or type instead.
    extractor: firebaseAnswerExtractor(content),
    // No profile store until T12 (#13) is wired: then add
    // `profiles: createProfileStore(),` from storage/stores.dart. Until
    // then everyone is Patient.fallback, an adult woman, so no build is
    // demoed before that line lands.
    // Voice stays off until T03 (#4) declares the microphone permission:
    // iOS ends an app that asks for it without NSMicrophoneUsageDescription.
  );
}
