import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/language_scope.dart';
import 'package:suwa_maga/app/routes.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import '../emergency/harness.dart' show FakeUrlOpener;

export '../emergency/harness.dart' show FakeUrlOpener;

/// The phone size the tips and directory must fit (Q5).
const phone = Size(360, 640);

/// The fixture bundle with its tips and directory replaced.
ContentBundle sampleWith({
  List<TipTopic>? tipTopics,
  List<Tip>? tips,
  List<Facility>? directory,
}) {
  final sample = sampleContent();
  return ContentBundle(
    contentVersion: sample.contentVersion,
    redFlags: sample.redFlags,
    presentations: sample.presentations,
    notCovered: sample.notCovered,
    tipTopics: tipTopics ?? sample.tipTopics,
    tips: tips ?? sample.tips,
    directory: directory ?? sample.directory,
    model: sample.model,
  );
}

/// Sample text: English, with the language marked in si and ta, as in the
/// fixture.
LocalizedText sample(String en) =>
    LocalizedText(en: en, si: '[si] $en', ta: '[ta] $en');

/// [en] in English; in si and ta, [en] then words of that script [times]
/// over, as long Sinhala and Tamil run.
LocalizedText long(String en, {int times = 8}) => LocalizedText(
  en: en,
  si: '[si] $en ${List.filled(times, _si).join(' ')}',
  ta: '[ta] $en ${List.filled(times, _ta).join(' ')}',
);

const _si = 'උණ කියන දරුවා';
const _ta =
    'காய்ச்சல் '
    'இருமல்';

/// Assets holding only [files], standing in for the app's own. Counts the
/// [reads], and when [gate] is set, a read waits for it.
class FakeAssets extends CachingAssetBundle {
  FakeAssets(this.files, {this.gate});

  final Map<String, String> files;
  final Completer<void>? gate;
  int reads = 0;

  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(
    Uint8List.fromList((await loadString(key)).codeUnits),
  );

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    reads++;
    await gate?.future;
    final text = files[key];
    if (text == null) throw FlutterError('Unable to load asset: $key');
    return text;
  }
}

/// Shows [screen] as the app does: theme, strings in [language], the
/// language scope, a router with stubs for the routes the shell links to,
/// and a fake opener so nothing is dialled or opened for real. [assets]
/// replaces the app's asset bundle.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
  double textScale = 1,
  UrlOpener? opener,
  AssetBundle? assets,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (_, _) => screen),
      for (final route in [Routes.home, Routes.language])
        GoRoute(
          path: route,
          builder: (_, _) => Scaffold(body: Text('stub $route')),
        ),
    ],
  );
  addTearDown(router.dispose);
  final languages = AppLanguageController(initial: language);
  addTearDown(languages.dispose);

  Widget app = MaterialApp.router(
    theme: buildTheme(),
    locale: Locale(language.code),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: router,
  );
  if (assets != null) app = DefaultAssetBundle(bundle: assets, child: app);
  await tester.pumpWidget(
    AppLanguageScope(
      controller: languages,
      child: UrlOpenerScope(opener: opener ?? FakeUrlOpener(), child: app),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls the screen to its end, checking nothing overflows on the way.
Future<void> scrollToEnd(WidgetTester tester) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

/// Every button, chip and tappable row on screen is at least 48dp each way
/// (Q7).
void expectTapTargets(WidgetTester tester) {
  final targets = find.byWidgetPredicate(
    (w) => w is ButtonStyleButton || w is RawChip || w is InkWell,
  );
  expect(targets, findsWidgets);
  for (final element in targets.evaluate()) {
    final size = element.size!;
    expect(
      size.width,
      greaterThanOrEqualTo(minTapTarget),
      reason: '${element.widget} is $size',
    );
    expect(
      size.height,
      greaterThanOrEqualTo(minTapTarget),
      reason: '${element.widget} is $size',
    );
  }
}
