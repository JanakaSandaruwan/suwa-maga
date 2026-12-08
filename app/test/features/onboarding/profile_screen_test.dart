import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/assessment/home_screen.dart';
import 'package:suwa_maga/features/emergency/call_1990_button.dart';
import 'package:suwa_maga/features/onboarding/profile_screen.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';
import 'onboarding_test_support.dart';

void main() {
  /// Opens the app signed in, so it starts on the profile (A3), or on home
  /// if [profile] is saved; then opens the profile.
  Future<InMemoryProfileStore> openProfile(
    WidgetTester tester, {
    Profile? profile,
    InMemoryProfileStore? store,
  }) async {
    final profiles = store ?? InMemoryProfileStore(profile);
    await launch(
      tester,
      onboarding: fakeOnboarding(signedIn: signedIn, profiles: profiles),
    );
    if (profile != null) {
      GoRouter.of(tester.element(find.byType(HomeScreen))).push('/profile');
      await tester.pumpAndSettle();
    }
    expect(find.byType(ProfileScreen), findsOneWidget);
    return profiles;
  }

  Future<void> answerName(WidgetTester tester, String name) async {
    expect(find.text(english.profile_name_title), findsOneWidget);
    await typeIn(tester, name);
    await tapText(tester, english.profile_next);
  }

  Future<void> answerBirthYear(WidgetTester tester, int year) async {
    expect(find.text(english.profile_birth_year_title), findsOneWidget);
    await typeIn(tester, '$year');
    await tapText(tester, english.profile_next);
  }

  /// The question on screen and the 1990 button with it (E1), with at most
  /// one field (UX principle 1).
  void expectOneQuestion(WidgetTester tester, String title) {
    expect(find.text(title), findsOneWidget);
    expect(find.byType(TextField).evaluate().length, lessThanOrEqualTo(1));
    expect(find.byType(Call1990Button), findsOneWidget);
  }

  testWidgets('a new profile asks one question per screen, then saves and '
      'goes home (A3, P2)', (tester) async {
    final store = await openProfile(tester);

    expectOneQuestion(tester, english.profile_name_title);
    expect(find.text(english.profile_stays_on_phone), findsOneWidget);
    await answerName(tester, '  Kamala Wijesinghe ');

    expectOneQuestion(tester, english.profile_birth_year_title);
    await answerBirthYear(tester, thisYear - 30);

    expectOneQuestion(tester, english.profile_sex_title);
    expect(
      tester.getSize(buttonLabelled(english.profile_female)).height,
      greaterThanOrEqualTo(minTapTarget),
      reason: 'Q7',
    );
    await tapText(tester, english.profile_female);

    expectOneQuestion(tester, english.profile_pregnant_title);
    expect(store.profile, isNull, reason: 'nothing saved before the end');
    await tapText(tester, english.profile_yes);

    expect(find.byType(HomeScreen), findsOneWidget);
    final saved = store.profile!;
    expect(saved.name, 'Kamala Wijesinghe');
    expect(saved.birthYear, thisYear - 30);
    expect(saved.sex, Sex.female);
    expect(saved.pregnant, isTrue);
  });

  for (final (who, sex, age) in [
    ('a man', Sex.male, 30),
    ('a girl of 11', Sex.female, 11),
    ('a woman of 56', Sex.female, 56),
  ]) {
    testWidgets('$who is not asked about pregnancy', (tester) async {
      final store = await openProfile(tester);

      await answerName(tester, 'Nimal');
      await answerBirthYear(tester, thisYear - age);
      await tapText(
        tester,
        sex == Sex.male ? english.profile_male : english.profile_female,
      );

      expect(find.text(english.profile_pregnant_title), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(store.profile!.sex, sex);
      expect(store.profile!.pregnant, isNull);
    });
  }

  testWidgets('an empty name is asked again', (tester) async {
    await openProfile(tester);

    await answerName(tester, '   ');

    expect(find.text(english.profile_name_missing), findsOneWidget);
    expect(find.text(english.profile_name_title), findsOneWidget);
  });

  for (final typed in ['', '19', '1800', '${DateTime.now().year + 1}']) {
    testWidgets('a year of birth of "$typed" is asked again', (tester) async {
      await openProfile(tester);
      await answerName(tester, 'Nimal');

      await typeIn(tester, typed);
      await tapText(tester, english.profile_next);

      expect(
        find.text(
          english.profile_birth_year_invalid('${thisYear - 120}', '$thisYear'),
        ),
        findsOneWidget,
      );
      expect(find.text(english.profile_birth_year_title), findsOneWidget);
    });
  }

  testWidgets('Back, on screen or Android, goes to the question before, with '
      'the answer kept', (tester) async {
    await openProfile(tester);
    await answerName(tester, 'Nimal');
    await answerBirthYear(tester, 1980);

    await tapText(tester, english.common_back);
    expect(find.text(english.profile_birth_year_title), findsOneWidget);
    expect(find.text('1980'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(english.profile_name_title), findsOneWidget);
    expect(find.text('Nimal'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsOneWidget);
    // The first question has no Back.
    expect(find.text(english.common_back), findsNothing);
  });

  testWidgets('if it cannot be saved, it says so and stays', (tester) async {
    await openProfile(tester, store: BrokenProfileStore());
    await answerName(tester, 'Nimal');
    await answerBirthYear(tester, 1980);

    await tapText(tester, english.profile_male);

    expect(find.text(english.profile_save_failed), findsOneWidget);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(Call1990Button), findsOneWidget);
  });

  testWidgets('if the saved one cannot be read, it is asked again', (
    tester,
  ) async {
    await openProfile(tester, store: UnreadableProfileStore());

    expect(find.text(english.profile_name_title), findsOneWidget);
  });

  group('once saved (P3)', () {
    testWidgets('it shows each answer, and Done goes back', (tester) async {
      await openProfile(tester, profile: manOf40());

      expect(find.text(english.profile_title), findsWidgets);
      expect(find.text(english.profile_edit_hint), findsOneWidget);
      expect(find.text('Sunil Perera'), findsOneWidget);
      expect(find.text('${thisYear - 40}'), findsOneWidget);
      expect(find.text(english.profile_male), findsOneWidget);
      expect(find.text(english.profile_row_pregnant), findsNothing);
      expect(find.byType(Call1990Button), findsOneWidget);

      await tapText(tester, english.profile_done);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a tap on a line changes that answer alone', (tester) async {
      final store = await openProfile(tester, profile: manOf40());

      await tapText(tester, english.profile_row_name);
      expectOneQuestion(tester, english.profile_name_title);
      await typeIn(tester, 'Sunil');
      await tapText(tester, english.profile_save);

      expect(find.text(english.profile_edit_hint), findsOneWidget);
      expect(find.text('Sunil'), findsOneWidget);
      expect(store.profile!.name, 'Sunil');
      expect(store.profile!.birthYear, thisYear - 40);
      expect(store.profile!.sex, Sex.male);
    });

    testWidgets('a change of sex that makes pregnancy relevant asks it', (
      tester,
    ) async {
      final store = await openProfile(tester, profile: manOf40());

      await tapText(tester, english.profile_row_sex);
      await tapText(tester, english.profile_female);

      expectOneQuestion(tester, english.profile_pregnant_title);
      await tapText(tester, english.profile_no);

      expect(store.profile!.sex, Sex.female);
      expect(store.profile!.pregnant, isFalse);
      expect(find.text(english.profile_row_pregnant), findsOneWidget);
    });

    testWidgets('a change of year that makes pregnancy irrelevant drops it', (
      tester,
    ) async {
      final store = await openProfile(
        tester,
        profile: Profile(
          name: 'Kamala',
          birthYear: thisYear - 30,
          sex: Sex.female,
          pregnant: true,
        ),
      );
      expect(find.text(english.profile_row_pregnant), findsOneWidget);

      await tapText(tester, english.profile_row_birth_year);
      await typeIn(tester, '${thisYear - 70}');
      await tapText(tester, english.profile_save);

      expect(store.profile!.birthYear, thisYear - 70);
      expect(store.profile!.pregnant, isNull);
      expect(find.text(english.profile_row_pregnant), findsNothing);
    });

    testWidgets('Back while changing an answer keeps the saved one', (
      tester,
    ) async {
      final store = await openProfile(tester, profile: manOf40());

      await tapText(tester, english.profile_row_name);
      await typeIn(tester, 'Someone else');
      await tapText(tester, english.common_back);

      expect(find.text('Sunil Perera'), findsOneWidget);
      expect(store.profile!.name, 'Sunil Perera');
    });
  });

  // The Sinhala and Tamil strings run longer than the English (L1). Every
  // step and every message of the profile, on a small phone (Q5), at normal
  // and at double text size. The text is drawn in the test font, one square
  // an em wide per character, so the lines here are longer than a phone's;
  // language/real_font_fit_test.dart measures the title and the button
  // labels in the bundled fonts.
  group('layout in Sinhala and Tamil (L1, Q5)', () {
    for (final language in [AppLanguage.si, AppLanguage.ta]) {
      final strings = lookupAppLocalizations(Locale(language.code));
      for (final textScale in [1.0, 2.0]) {
        final setting = '${language.name} at 360x640, text at ${textScale}x';

        testWidgets('a new profile\'s four questions, and what each says '
            'when its answer is missing or wrong, fit ($setting)', (
          tester,
        ) async {
          usePhone(tester, textScale: textScale);
          final store = InMemoryProfileStore();
          await launch(
            tester,
            onboarding: fakeOnboarding(signedIn: signedIn, profiles: store),
            languages: InMemoryLanguageStore(language),
          );
          expect(find.byType(ProfileScreen), findsOneWidget);
          expect(find.text(strings.profile_title), findsOneWidget);
          // E1: the full-width 1990 button, above every step.
          expect(find.text(strings.common_call_1990_now), findsOneWidget);

          // The name, first left empty.
          await scrollTo(tester, find.text(strings.profile_name_title));
          await scrollTo(tester, find.text(strings.profile_stays_on_phone));
          await expectFitsPhone(tester, reason: 'name');
          await scrollToAndTap(tester, strings.profile_next);
          await scrollTo(tester, find.text(strings.profile_name_missing));
          await expectFitsPhone(tester, reason: 'name missing');
          await scrollToAndType(tester, 'Kamala Wijesinghe');
          await scrollToAndTap(tester, strings.profile_next);

          // The year of birth, first one the app does not accept.
          await scrollTo(tester, find.text(strings.profile_birth_year_title));
          await expectFitsPhone(tester, reason: 'year of birth');
          await scrollToAndType(tester, '1800');
          await scrollToAndTap(tester, strings.profile_next);
          await scrollTo(
            tester,
            find.text(
              strings.profile_birth_year_invalid(
                '${thisYear - 120}',
                '$thisYear',
              ),
            ),
          );
          await expectFitsPhone(tester, reason: 'year of birth not accepted');
          await scrollTo(tester, find.text(strings.common_back));
          await scrollToAndType(tester, '${thisYear - 30}');
          await scrollToAndTap(tester, strings.profile_next);

          // Female or male.
          await scrollTo(tester, find.text(strings.profile_sex_title));
          await scrollTo(tester, find.text(strings.profile_male));
          await expectFitsPhone(tester, reason: 'sex');
          await scrollToAndTap(tester, strings.profile_female);

          // Pregnant, asked of a woman of 30.
          await scrollTo(tester, find.text(strings.profile_pregnant_title));
          await scrollTo(tester, find.text(strings.profile_no));
          await expectFitsPhone(tester, reason: 'pregnant');
          await scrollToAndTap(tester, strings.profile_yes);

          expect(find.byType(HomeScreen), findsOneWidget);
          expect(store.profile!.name, 'Kamala Wijesinghe');
          expect(store.profile!.pregnant, isTrue);
        });

        testWidgets('the saved profile, opened over home beside a back '
            'arrow, and one answer being changed fit ($setting)', (
          tester,
        ) async {
          usePhone(tester, textScale: textScale);
          // Four lines: a woman of 30 has the pregnancy line too. It cannot
          // save, to draw that message as well.
          final store = BrokenProfileStore()
            ..profile = Profile(
              name: 'Kamala Wijesinghe',
              birthYear: thisYear - 30,
              sex: Sex.female,
              pregnant: false,
            );
          await launch(
            tester,
            onboarding: fakeOnboarding(signedIn: signedIn, profiles: store),
            languages: InMemoryLanguageStore(language),
          );
          GoRouter.of(tester.element(find.byType(HomeScreen))).push('/profile');
          await tester.pumpAndSettle();
          expect(find.byType(ProfileScreen), findsOneWidget);

          // The title is in the app bar, beside the back arrow and the
          // language button, and again as the heading of the summary.
          expect(find.byType(BackButton), findsOneWidget);
          expect(find.text(strings.profile_title), findsNWidgets(2));
          expect(find.text(strings.profile_edit_hint), findsOneWidget);
          for (final label in [
            strings.profile_row_name,
            strings.profile_row_birth_year,
            strings.profile_row_sex,
            strings.profile_row_pregnant,
            strings.profile_done,
          ]) {
            await scrollTo(tester, find.text(label));
          }
          await expectFitsPhone(tester, reason: 'summary');

          // One answer being changed: Save, and Back under it.
          await scrollToAndTap(tester, strings.profile_row_name);
          await scrollTo(tester, find.text(strings.profile_name_title));
          await scrollTo(tester, find.text(strings.common_back));
          await expectFitsPhone(tester, reason: 'changing the name');
          await scrollToAndTap(tester, strings.profile_save);
          await scrollTo(tester, find.text(strings.profile_save_failed));
          await expectFitsPhone(tester, reason: 'could not be saved');
        });
      }
    }
  });
}
