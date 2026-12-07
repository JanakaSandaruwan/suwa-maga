import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/assessment/voice_recorder.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import 'assessment_test_support.dart';

void main() {
  final presentations = sampleContent().presentations;
  final chosen = <String>[];
  final spoken = <SpokenAnswer>[];
  var somethingElse = 0;

  setUp(() {
    chosen.clear();
    spoken.clear();
    somethingElse = 0;
  });

  HomeModel model({
    List<Presentation>? shown,
    bool busy = false,
    bool voice = true,
    AssessmentNotice? notice,
    void Function(SpokenAnswer)? onSpoken,
  }) => HomeModel(
    presentations: shown ?? presentations,
    busy: busy,
    notice: notice,
    onChoose: (_, id) => chosen.add(id),
    onSomethingElse: (_) => somethingElse++,
    onSpoken: voice ? (_, clip) => (onSpoken ?? spoken.add)(clip) : null,
  );

  testWidgets('asks how the patient feels, with a choice per presentation '
      '(C1)', (tester) async {
    await pumpAssessment(tester, HomeView(model: model()));

    expect(find.text('How do you feel today?'), findsOneWidget);
    expect(
      find.text(
        'Pick what fits best. You can add more in your own words next.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sample fever'), findsOneWidget);
    expect(find.text('Sample hint'), findsOneWidget);
    expect(find.text('Something else'), findsOneWidget);
    expect(find.text('Tell us in your own words'), findsOneWidget);
    expect(
      find.text(
        'Suwa Maga is an AI assistant. It does not diagnose and it is not a '
        'doctor.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Sample fever'));
    await tester.tap(find.text('Something else'));

    expect(chosen, ['sample_fever']);
    expect(somethingElse, 1);
  });

  testWidgets('labels come from the content in the app language', (
    tester,
  ) async {
    await pumpAssessment(
      tester,
      HomeView(model: model()),
      language: AppLanguage.si,
    );

    expect(find.text('[si] Sample fever'), findsOneWidget);
    expect(find.text('[si] Sample hint'), findsOneWidget);
  });

  testWidgets('the full-width 1990 button is on top (E1)', (tester) async {
    await pumpAssessment(tester, HomeView(model: model()));

    expect(find.text('Call 1990 now'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(Call1990Button)).dy,
      lessThan(tester.getTopLeft(find.text('How do you feel today?')).dy),
    );
  });

  testWidgets('while the model reads an answer, the choices wait but the 1990 '
      'button does not (E3)', (tester) async {
    await pumpAssessment(
      tester,
      HomeView(model: model(busy: true)),
      settle: false,
    );

    expect(find.text('Reading your answer, please wait'), findsOneWidget);
    await tester.tap(find.text('Sample fever'));
    expect(chosen, isEmpty);
    expect(
      buttonWith<OutlinedButton>(tester, 'Tap to speak instead').enabled,
      isFalse,
    );
    expect(find.byType(Call1990Button).hitTestable(), findsOneWidget);
  });

  testWidgets('a notice from the flow shows its reviewed text', (tester) async {
    await pumpAssessment(
      tester,
      HomeView(model: model(notice: AssessmentNotice.tapOrType)),
    );

    expect(
      find.text(
        'I could not catch that just now. Please tap a choice, or type your '
        'answer.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the health tips link opens tips', (tester) async {
    await pumpAssessment(tester, HomeView(model: model()));

    await tester.tap(find.text('Health tips'));
    await tester.pumpAndSettle();

    expect(find.text('Tips stub'), findsOneWidget);
  });

  testWidgets('no speak button when the flow takes no voice', (tester) async {
    await pumpAssessment(tester, HomeView(model: model(voice: false)));

    expect(find.text('Tap to speak instead'), findsNothing);
  });

  group('voice (#15)', () {
    late Directory root;

    setUp(() => root = tempRoot());

    testWidgets('a spoken answer is sent as bytes, its file already deleted', (
      tester,
    ) async {
      final filesWhenSent = <List<FileSystemEntity>>[];
      await pumpAssessment(
        tester,
        HomeView(
          model: model(
            onSpoken: (clip) {
              filesWhenSent.add(leftIn(root));
              spoken.add(clip);
            },
          ),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(bytes: [3, 1]),
            tempRoot: root,
          ),
        ),
      );

      await tester.tap(find.text('Tap to speak instead'));
      await tester.pumpAndSettle();
      expect(leftIn(root), isNotEmpty);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(spoken.single.audio, [3, 1]);
      expect(filesWhenSent.single, isEmpty);
    });

    testWidgets('a failed or refused microphone asks the patient to tap a '
        'choice or type: home has choices to tap (C3, E3)', (tester) async {
      for (final (mic, notice) in [
        (
          FakeMicrophone(startError: Exception('busy')),
          'I could not record that. Please tap a choice, or type your answer.',
        ),
        (
          FakeMicrophone(allowed: false),
          'Suwa Maga cannot use the microphone. Please tap a choice, or type '
              'your answer.',
        ),
      ]) {
        await pumpAssessment(
          tester,
          HomeView(
            key: ValueKey(notice),
            model: model(),
            recorder: VoiceClipRecorder(microphone: mic, tempRoot: root),
          ),
        );

        await tester.tap(find.text('Tap to speak instead'));
        await tester.pumpAndSettle();

        expect(find.text(notice), findsOneWidget);
        expect(leftIn(root), isEmpty);
        expect(spoken, isEmpty);
      }
    });

    testWidgets('opening health tips mid-recording throws the take away: '
        'nothing is sent, even after 30 seconds', (tester) async {
      await pumpAssessment(
        tester,
        HomeView(
          model: model(),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
        ),
      );

      await tester.tap(find.text('Tap to speak instead'));
      await tester.pumpAndSettle();
      expect(leftIn(root), isNotEmpty);
      await tester.ensureVisible(find.text('Health tips'));
      await tester.tap(find.text('Health tips'));
      await tester.pumpAndSettle();

      expect(find.text('Tips stub'), findsOneWidget);
      expect(leftIn(root), isEmpty);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(spoken, isEmpty);
    });

    testWidgets('the app hidden mid-recording throws the take away', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        HomeView(
          model: model(),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
        ),
      );
      await tester.tap(find.text('Tap to speak instead'));
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();

      expect(leftIn(root), isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(spoken, isEmpty);
    });

    testWidgets('a take a killed app left behind is deleted when the screen '
        'is built', (tester) async {
      final old = Directory('${root.path}/suwa_voice_old')..createSync();
      File('${old.path}/answer.m4a').writeAsBytesSync([1, 2]);

      await pumpAssessment(
        tester,
        HomeView(
          model: model(),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
        ),
      );

      expect(old.existsSync(), isFalse);
    });

    testWidgets('choosing a presentation mid-recording throws the take away', (
      tester,
    ) async {
      await pumpAssessment(
        tester,
        HomeView(
          model: model(),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
        ),
      );

      await tester.tap(find.text('Tap to speak instead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sample fever'));
      await tester.pumpAndSettle();

      expect(chosen, ['sample_fever']);
      expect(spoken, isEmpty);
      expect(leftIn(root), isEmpty);
    });

    testWidgets('leaving the screen mid-recording leaves no file', (
      tester,
    ) async {
      final harness = await pumpAssessment(
        tester,
        HomeView(
          model: model(),
          recorder: VoiceClipRecorder(
            microphone: FakeMicrophone(),
            tempRoot: root,
          ),
        ),
      );

      await tester.tap(find.text('Tap to speak instead'));
      await tester.pumpAndSettle();
      expect(leftIn(root), isNotEmpty);
      harness.screen.value = const SizedBox();
      await tester.pump();

      expect(leftIn(root), isEmpty);
      expect(spoken, isEmpty);
    });
  });

  testWidgets('tap targets are at least 48dp (Q7)', (tester) async {
    await pumpAssessment(tester, HomeView(model: model()));

    expectTapTargets(tester);
  });

  for (final language in [AppLanguage.si, AppLanguage.ta]) {
    testWidgets('long ${language.name} labels wrap on a 5-inch phone', (
      tester,
    ) async {
      final long = longPresentation();
      await pumpAssessment(
        tester,
        HomeView(model: model(shown: [long, long])),
        language: language,
        size: smallPhone,
      );

      expect(tester.takeException(), isNull);
      final label = find.text(long.label.of(language)).first;
      expect(tester.getSize(label).height, greaterThan(40), reason: 'wraps');
      await tester.scrollUntilVisible(
        find.text(
          lookupAppLocalizations(Locale(language.code)).home_something_else,
        ),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expectTapTargets(tester);
      expectScriptFonts(tester);
    });
  }
}
