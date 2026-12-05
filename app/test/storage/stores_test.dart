import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/storage/stores.dart';

const _profile = Profile(
  name: 'Kamala Wijesinghe',
  birthYear: 1987,
  sex: Sex.female,
  pregnant: true,
);

AssessmentSession _session(String id, DateTime startedAt) => AssessmentSession(
  id: id,
  startedAt: startedAt,
  presentationId: 'fever',
  answers: const {'q_days': '3_plus', 'q_rash': 'no'},
  band: UrgencyBand.seeDoctorToday,
);

/// The app closes and opens again: the stores' cache is gone, and only what
/// was written to the phone is left.
void relaunch() => SharedPreferences.resetStatic();

Future<Map<String, Object>> savedOnPhone() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final key in prefs.getKeys()) key: prefs.get(key)!};
}

void main() {
  final reported = <FlutterErrorDetails>[];
  late FlutterExceptionHandler? onError;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    reported.clear();
    onError = FlutterError.onError;
    FlutterError.onError = reported.add;
  });
  tearDown(() => FlutterError.onError = onError);

  test('the app gets the on-device stores', () {
    expect(createLanguageStore(), isA<OnDeviceLanguageStore>());
    expect(createProfileStore(), isA<OnDeviceProfileStore>());
    expect(createSessionStore(), isA<OnDeviceSessionStore>());
  });

  group('language (L3)', () {
    test('nothing is saved before the first choice (L2)', () async {
      expect(await createLanguageStore().load(), isNull);
    });

    test('a choice survives a relaunch', () async {
      await createLanguageStore().save(AppLanguage.ta);
      relaunch();

      expect(await createLanguageStore().load(), AppLanguage.ta);
      expect(await savedOnPhone(), {OnDeviceLanguageStore.key: 'ta'});
    });

    test(
      'an unknown value counts as no choice, so the app asks again',
      () async {
        SharedPreferences.setMockInitialValues({
          OnDeviceLanguageStore.key: 'fr',
        });

        expect(await createLanguageStore().load(), isNull);
        expect(reported, hasLength(1));
      },
    );
  });

  group('profile (P1–P4)', () {
    test('there is none before it is completed (A3)', () async {
      expect(await createProfileStore().load(), isNull);
    });

    for (final pregnant in [true, false, null]) {
      test('it survives a relaunch, pregnancy $pregnant', () async {
        final profile = Profile(
          name: _profile.name,
          birthYear: _profile.birthYear,
          sex: pregnant == null ? Sex.male : Sex.female,
          pregnant: pregnant,
        );
        await createProfileStore().save(profile);
        relaunch();

        final loaded = (await createProfileStore().load())!;
        expect(loaded.name, profile.name);
        expect(loaded.birthYear, profile.birthYear);
        expect(loaded.sex, profile.sex);
        expect(loaded.pregnant, pregnant);
      });
    }

    test('an edit replaces it: one account, one profile (P1, P3)', () async {
      await createProfileStore().save(_profile);
      await createProfileStore().save(
        const Profile(name: 'Kamala', birthYear: 1988, sex: Sex.female),
      );

      final loaded = (await createProfileStore().load())!;
      expect(loaded.name, 'Kamala');
      expect(loaded.birthYear, 1988);
      expect(loaded.pregnant, isNull);
      expect((await savedOnPhone()).keys, [OnDeviceProfileStore.key]);
    });

    test('it holds the name, year of birth, sex and pregnancy, and nothing '
        'else: no NIC, address or email (A2, P2)', () async {
      await createProfileStore().save(_profile);

      final saved = jsonDecode(
        (await savedOnPhone())[OnDeviceProfileStore.key]! as String,
      );
      expect(saved, {
        'name': 'Kamala Wijesinghe',
        'birth_year': 1987,
        'sex': 'female',
        'pregnant': true,
      });
    });

    for (final (name, value) in [
      ('not JSON', '{name: Kamala'),
      ('a list', '["Kamala"]'),
      (
        'a year as text',
        '{"name":"Kamala","birth_year":"1987","sex":"female"}',
      ),
      ('an unknown sex', '{"name":"Kamala","birth_year":1987,"sex":"x"}'),
      (
        'pregnancy as text',
        '{"name":"Kamala","birth_year":1987,"sex":"female","pregnant":"yes"}',
      ),
    ]) {
      test(
        '$name counts as no profile, and the report quotes none of it',
        () async {
          SharedPreferences.setMockInitialValues({
            OnDeviceProfileStore.key: value,
          });

          expect(await createProfileStore().load(), isNull);
          expect(reported, hasLength(1));
          final report = reported.single.toString();
          expect(report, contains(OnDeviceProfileStore.key));
          expect(report, isNot(contains('Kamala')));
        },
      );
    }
  });

  group('sessions (X3)', () {
    test('kept newest first, across a relaunch', () async {
      final store = createSessionStore();
      await store.save(_session('a', DateTime.utc(2026, 12, 1, 8)));
      await store.save(_session('c', DateTime.utc(2026, 12, 3, 8)));
      await store.save(_session('b', DateTime.utc(2026, 12, 2, 8)));
      relaunch();

      final sessions = await createSessionStore().list();
      expect([for (final s in sessions) s.id], ['c', 'b', 'a']);
      final b = sessions[1];
      expect(b.startedAt, DateTime.utc(2026, 12, 2, 8));
      expect(b.presentationId, 'fever');
      expect(b.answers, {'q_days': '3_plus', 'q_rash': 'no'});
      expect(b.band, UrgencyBand.seeDoctorToday);
      expect(b.redFlagRuleId, isNull);
    });

    test('saving the same id again replaces it', () async {
      final store = createSessionStore();
      await store.save(_session('a', DateTime.utc(2026, 12, 1)));
      await store.save(
        AssessmentSession(
          id: 'a',
          startedAt: DateTime.utc(2026, 12, 1),
          redFlagRuleId: 'rf_breathing',
          band: UrgencyBand.emergency,
        ),
      );

      final sessions = await store.list();
      expect(sessions, hasLength(1));
      expect(sessions.single.redFlagRuleId, 'rf_breathing');
      expect(sessions.single.band, UrgencyBand.emergency);
      expect(sessions.single.presentationId, isNull);
      expect(sessions.single.answers, isEmpty);
    });

    test('clear removes them all from the phone', () async {
      final store = createSessionStore();
      await store.save(_session('a', DateTime.utc(2026, 12, 1)));

      await store.clear();

      expect(await store.list(), isEmpty);
      expect(await savedOnPhone(), isEmpty);
    });

    test('unreadable sessions count as none, and the next save starts '
        'afresh', () async {
      SharedPreferences.setMockInitialValues({
        OnDeviceSessionStore.key: '[{"id": 7}]',
      });
      final store = createSessionStore();

      expect(await store.list(), isEmpty);
      await store.save(_session('a', DateTime.utc(2026, 12, 1)));
      expect([for (final s in await store.list()) s.id], ['a']);
    });
  });
}
