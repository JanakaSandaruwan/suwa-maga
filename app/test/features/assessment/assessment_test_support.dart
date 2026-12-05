import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';

/// The sample presentation: q_screen_bleeding ("Screening", ask first),
/// q_days ("How long", with a warning sign) and q_rash ("Rash").
Presentation samplePresentation() =>
    sampleContent().presentation('sample_fever')!;

/// A microphone that writes real files, so tests can check that none is
/// left behind. [start] creates the file, [stop] writes [bytes] to it and
/// [cancel] deletes it, like the `record` package.
class FakeMicrophone implements Microphone {
  FakeMicrophone({
    this.bytes = const [1, 2, 3, 4],
    this.allowed = true,
    this.startError,
    this.stopError,
    this.startGate,
    this.stopGate,
  });

  final List<int> bytes;
  final bool allowed;
  final Object? startError;
  final Object? stopError;

  /// When set, [start] (after creating the file) and [stop] wait for these.
  final Completer<void>? startGate;
  final Completer<void>? stopGate;

  final List<String> log = [];
  String? path;

  @override
  Future<bool> hasPermission() async {
    log.add('hasPermission');
    return allowed;
  }

  @override
  Future<void> start(String path) async {
    log.add('start');
    this.path = path;
    if (startError case final error?) throw error;
    File(path).writeAsBytesSync(const []);
    await startGate?.future;
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    await stopGate?.future;
    if (stopError case final error?) throw error;
    final file = File(path!);
    if (file.parent.existsSync()) file.writeAsBytesSync(bytes);
  }

  @override
  Future<void> cancel() async {
    log.add('cancel');
    final file = File(path ?? '');
    if (file.existsSync()) file.deleteSync();
  }

  @override
  Future<void> dispose() async => log.add('dispose');
}

/// A fresh folder for recordings, deleted after the test.
Directory tempRoot() {
  final root = Directory.systemTemp.createTempSync('t14_voice_test_');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  return root;
}

/// Everything under [root]: empty once every take is deleted.
List<FileSystemEntity> leftIn(Directory root) => root.listSync(recursive: true);

/// Hosts an assessment view the way the app does: theme, localizations,
/// language scope and a router with stubs for the tips and profile routes.
/// Set [screen] to replace the view, for example to dispose it.
class AssessmentHarness {
  AssessmentHarness(Widget view, AppLanguage language)
    : screen = ValueNotifier(view),
      _language = AppLanguageController(initial: language);

  final ValueNotifier<Widget> screen;
  final AppLanguageController _language;

  late final GoRouter _router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (_, _) => ValueListenableBuilder(
          valueListenable: screen,
          builder: (_, view, _) => view,
        ),
      ),
      GoRoute(
        path: Routes.tips,
        builder: (_, _) => const Scaffold(body: Text('Tips stub')),
      ),
      GoRoute(
        path: Routes.profile,
        builder: (_, _) => const Scaffold(body: Text('Profile stub')),
      ),
    ],
  );

  Widget build() => AppLanguageScope(
    controller: _language,
    child: MaterialApp.router(
      theme: buildTheme(),
      locale: Locale(_language.value.code),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
    ),
  );
}

/// A 5-inch phone (Q5).
const smallPhone = Size(320, 568);

Future<AssessmentHarness> pumpAssessment(
  WidgetTester tester,
  Widget view, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = AssessmentHarness(view, language);
  await tester.pumpWidget(harness.build());
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return harness;
}

/// Every text on screen, buttons included, falls back to the bundled Sinhala
/// and Tamil fonts (L1). Icons are glyphs of the icon font, so they're skipped.
void expectScriptFonts(WidgetTester tester) {
  final texts = find.byWidgetPredicate(
    (w) => w is RichText && w.text.style?.fontFamily != 'MaterialIcons',
  );
  expect(texts, findsWidgets);
  for (final rich in tester.widgetList<RichText>(texts)) {
    expect(
      rich.text.style?.fontFamilyFallback,
      containsAll(scriptFonts),
      reason: rich.text.toPlainText(),
    );
  }
}

/// Every button, field and tappable row on screen is at least 48dp each way
/// (Q7).
void expectTapTargets(WidgetTester tester) {
  final targets = find.byWidgetPredicate(
    (w) =>
        w is ButtonStyleButton ||
        w is IconButton ||
        w is TextField ||
        w is InkWell,
  );
  expect(targets, findsWidgets);
  for (var i = 0; i < targets.evaluate().length; i++) {
    final size = tester.getSize(targets.at(i));
    final widget = targets.at(i).evaluate().single.widget;
    expect(
      size.width,
      greaterThanOrEqualTo(minTapTarget),
      reason: '$widget is $size',
    );
    expect(
      size.height,
      greaterThanOrEqualTo(minTapTarget),
      reason: '$widget is $size',
    );
  }
}

/// The [T] around the text [label], subclasses included (so
/// `OutlinedButton.icon` counts as an [OutlinedButton]).
T buttonWith<T extends Widget>(WidgetTester tester, String label) =>
    tester.widget<T>(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is T),
          )
          .first,
    );

/// Sinhala and Tamil run longer than English; these stand in for them.
const _si =
    '\u0D8B\u0DAB \u0D9A\u0DD2\u0DBA\u0DB1 \u0DAF\u0DBB\u0DD4\u0DC0\u0DCF';
const _ta =
    '\u0B95\u0BBE\u0BAF\u0BCD\u0B9A\u0BCD\u0B9A\u0BB2\u0BCD '
    '\u0B87\u0BB0\u0BC1\u0BAE\u0BB2\u0BCD';

String _long(String words, int times) => List.filled(times, words).join(' ');

/// [en], then Sinhala or Tamil words [times] over, so each text is unique.
LocalizedText longText(String en, {int times = 6}) => LocalizedText(
  en: en,
  si: '$en ${_long(_si, times)}',
  ta: '$en ${_long(_ta, times)}',
);

/// A presentation whose Sinhala and Tamil text runs to several lines.
Presentation longPresentation() {
  AnswerOption answer(String id) =>
      AnswerOption(id: id, label: longText('Answer $id', times: 4));
  return Presentation(
    id: 'long',
    reviewedBy: 'Sample reviewer (not clinical content)',
    label: longText('Long label', times: 3),
    hint: longText('Long hint', times: 4),
    questionCap: 4,
    differentials: const [],
    evidence: const [],
    questions: [
      Question(
        id: 'q_long',
        text: longText('A long question?', times: 8),
        label: longText('Long', times: 3),
        answers: [answer('a'), answer('b'), answer('c')],
        watchFor: [longText('A long warning sign', times: 4)],
      ),
      Question(
        id: 'q_other',
        text: longText('Another question?'),
        label: longText('Other', times: 3),
        answers: [answer('x'), answer('y')],
      ),
    ],
  );
}
