import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'auth/firebase_auth_service.dart' show firebaseStarted;
import 'core/content/content_loader.dart';
import 'core/contracts/contracts.dart';
import 'engine/card/content_card_builder.dart';
import 'engine/differential/table_differential_engine.dart';
import 'engine/redflags/content_red_flag_matcher.dart';
import 'features/assessment/assessment_scope.dart';
import 'flow/assessment_flow.dart';
import 'flow/danger_check.dart';
import 'gemini/firebase_gemini_transport.dart';
import 'gemini/gemini_table_generator.dart';
import 'gemini/generated_table.dart';
import 'gemini/generated_table_exception.dart';
import 'gemini/table_banned_terms.dart';
import 'gemini/table_request.dart';
import 'storage/stores.dart';

/// The switch for the Gemini-written tree (#161, #176), read here and nowhere
/// else. Off unless the app is built with `--dart-define=AI_TREE=true`.
///
/// Off, the app asks Gemini for nothing but answer extraction, a problem
/// with no reviewed table gets the not-covered card, and fever and cough run
/// whole from their reviewed tables. On, every check gets questions and
/// possible causes that Gemini writes on the spot and no doctor has checked:
/// a problem with no table after every reviewed screening question (see
/// [tableGeneratorFor]), fever and cough after their own table's danger
/// check (see [dangerCheckFor]).
const aiTree = bool.fromEnvironment('AI_TREE');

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
  final tables = tableGeneratorFor(content);
  return AssessmentFlow(
    content: content,
    redFlags: ContentRedFlagMatcher(content.redFlags.rules),
    engine: TableDifferentialEngine(content),
    cards: ContentCardBuilder(content),
    // Until Firebase is started (T03), every call fails and the screen asks
    // the patient to tap or type instead.
    extractor: firebaseAnswerExtractor(content),
    profiles: createProfileStore(),
    tables: tables,
    dangerCheck: dangerCheckFor(content, tables),
    // Voice stays off until a person decides L8 (#12): whether Gemini
    // handles spoken Sinhala well enough. The microphone permission is
    // declared on both platforms (T52, PR #118), so voice no longer waits
    // for that.
  );
}

/// The app's one generator of Gemini-written tables (#161), or null, which
/// leaves every path as it was before there was one. Null when:
///
/// - the switch is off ([aiTree]), which is the default;
/// - the bundle carries no banned-terms lists, or lists that cannot be read
///   in full. The generator scans every reply with them (D3), and a missing
///   list, or half of one, must not pass for a whole one.
///
/// Whether Firebase has started is not decided here, once, at launch:
/// `bootstrap()` gives it two seconds, and a start that finishes later still
/// counts. [started] is asked each time a table is wanted
/// ([WhenFirebaseStarted]); while it says no, that request fails like any
/// other and the patient gets the not-covered card.
///
/// Which list scans which text, as `tools/bundle` scans reviewed content
/// (`Scan` in its `banned_terms.dart`): `conclusions`, `medicines`, `doses`
/// and `diet_and_fluids` scan every text of a reply, as they do a cause's
/// label. `conditions` scans its warning signs only: they are card text,
/// which never names a condition, while a cause's label is the one place a
/// condition may be named (D9). One difference: the bundler does not scan
/// reviewed question text or answer labels at all, and here Gemini's are
/// scanned with the first four lists.
///
/// [enabled] and [started] are for tests; the app passes neither.
TableGenerator? tableGeneratorFor(
  ContentBundle content, {
  bool enabled = aiTree,
  bool Function() started = firebaseStarted,
}) {
  final lists = content.bannedTerms;
  if (!enabled || lists == null) return null;
  try {
    // Made now, so that lists the app cannot use are found at launch and not
    // at the first request. The transport touches Firebase only when it
    // sends, as the answer extractor's does.
    return WhenFirebaseStarted(
      GeminiTableGenerator(
        content: content,
        transport: FirebaseGeminiTransport(),
        banned: _terms([
          lists.conclusions,
          lists.medicines,
          lists.doses,
          lists.dietAndFluids,
        ]),
        bannedOnCard: _terms([lists.conditions]),
      ),
      started: started,
    );
  } catch (error, stack) {
    // A term or pattern the app cannot read: no generator, so nothing is
    // ever scanned with half a list.
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'suwa_maga',
        context: ErrorDescription('reading the banned-terms lists'),
      ),
    );
    return null;
  }
}

/// The danger check of the reviewed tables (#176), or null, which leaves
/// fever and cough running whole from their hard-coded tables. Null exactly
/// when [tables] is: with no generator there is no Gemini-written tree to
/// run a danger check ahead of.
///
/// It is the reviewed engine, the same class that runs the tables whole,
/// over a copy of the bundle in which each table has only the emergency
/// band left to settle (`dangerCheckContent`). With it, a fever or cough
/// check asks the table's screening questions and what can settle "go to
/// hospital now" from the reviewed table, then questions Gemini writes; a
/// tree that fails leaves the check going on from the hard-coded table.
DifferentialEngine? dangerCheckFor(
  ContentBundle content,
  TableGenerator? tables,
) => tables == null
    ? null
    : TableDifferentialEngine(dangerCheckContent(content));

TableBannedTerms _terms(List<BannedTermList> lists) => TableBannedTerms(
  terms: [for (final list in lists) ...list.terms],
  patterns: [for (final list in lists) ...list.patterns],
);

/// A table generator that asks whether Firebase has started each time a
/// table is wanted (#161), and passes the request on only when it has.
///
/// While [started] says no, [generate] fails at once with
/// [GeneratedTableFault.callFailed], without reaching the generator, the
/// transport or the Firebase SDK: to the flow a failure like any other, and
/// the patient gets the not-covered card. A later request, once Firebase
/// has started, goes through. So a slow start does not turn the feature off
/// for the whole launch.
class WhenFirebaseStarted implements TableGenerator {
  /// Callers name the private parameter without the underscore: `started:`.
  const WhenFirebaseStarted(this._tables, {required this._started});

  final TableGenerator _tables;
  final bool Function() _started;

  @override
  Future<GeneratedTable> generate(TableRequest request) async {
    if (!_started()) {
      throw const GeneratedTableException(
        GeneratedTableFault.callFailed,
        'Firebase has not started',
      );
    }
    return _tables.generate(request);
  }
}
