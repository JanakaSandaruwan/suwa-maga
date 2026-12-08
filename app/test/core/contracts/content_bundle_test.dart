import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';

import '../../fakes/fakes.dart';

Map<String, Object?> sampleJson() =>
    jsonDecode(sampleContentJson()) as Map<String, Object?>;

Map<String, Object?> presentationJson(Map<String, Object?> bundle) =>
    (bundle['presentations'] as List).first as Map<String, Object?>;

void main() {
  group('ContentBundle.fromJson', () {
    test('reads the sample bundle', () {
      final bundle = sampleContent();

      expect(bundle.contentVersion, 'sample-1');
      expect(bundle.redFlags.rules.map((r) => r.id), [
        'rf_sample_bleeding',
        'rf_sample_child_days',
      ]);
      expect(bundle.redFlags.rules.first.when, {'q_screen_bleeding': 'yes'});
      expect(bundle.redFlags.rules.first.patterns['romanised'], ['sample le']);
      expect(bundle.redFlags.rules.last.ageBands, {AgeBand.under5});

      final p = bundle.presentation('sample_fever')!;
      expect(p.showPossibleCauses, isFalse);
      expect(p.questionCap, 4);
      expect(p.differentials.map((d) => d.id), [
        'cause_a',
        'cause_b',
        'cause_c',
      ]);
      expect(p.differential('cause_a')!.mustNotMiss, isTrue);
      expect(p.differential('cause_a')!.band, UrgencyBand.seeDoctorToday);
      expect(p.differential('cause_b')!.likelyTest, isNull);
      expect(p.question('q_screen_bleeding')!.askFirst, isTrue);
      expect(p.question('q_rash')!.askIf, {'q_days': '3_plus'});
      expect(p.question('q_days')!.answer('under_3')!.synonyms['romanised'], [
        'deka',
      ]);
      expect(p.question('q_days')!.label.of(AppLanguage.si), '[si] How long');
      expect(p.evidence.last.when, {'q_days': '3_plus', 'q_rash': 'yes'});
      expect(p.evidence.first.rulesOut, ['cause_a']);

      expect(bundle.notCovered.band, UrgencyBand.seeDoctorSoon);
      expect(bundle.notCovered.warningSigns, isNotEmpty);
      expect(bundle.tips.single.published, DateTime(2026, 11, 14));
      expect(bundle.directory.first.synthetic, isTrue);
      expect(bundle.directory.first.lastUpdated, DateTime(2026, 12, 1));
      expect(bundle.directory.last.mapsUrl, isNull);
      expect(bundle.model!.version, 'sample-0');
    });

    test('rejects text missing a language (L1)', () {
      final json = sampleJson();
      final label = presentationJson(json)['label'] as Map<String, Object?>;
      label.remove('ta');

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects a presentation with no reviewer (T2)', () {
      for (final reviewer in [null, '', '  ']) {
        final json = sampleJson();
        presentationJson(json)['reviewed_by'] = reviewer;

        expect(
          () => ContentBundle.fromJson(json),
          throwsFormatException,
          reason: '$reviewer',
        );
      }
    });

    test('rejects red flags with no reviewer (T2)', () {
      final json = sampleJson();
      (json['redflags'] as Map<String, Object?>).remove('reviewed_by');

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects an unknown band', () {
      final json = sampleJson();
      final cause =
          (presentationJson(json)['differentials'] as List).first
              as Map<String, Object?>;
      cause['band'] = 'whenever';

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects blank text (L1)', () {
      final json = sampleJson();
      final hint = presentationJson(json)['hint'] as Map<String, Object?>;
      hint['si'] = '  ';

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects an evidence row with no condition', () {
      for (final when in [null, <String, Object?>{}]) {
        final json = sampleJson();
        final row =
            (presentationJson(json)['evidence'] as List).first
                as Map<String, Object?>;
        row['when'] = when;

        expect(
          () => ContentBundle.fromJson(json),
          throwsFormatException,
          reason: '$when',
        );
      }
    });

    test('rejects a red flag with neither answers nor patterns', () {
      final json = sampleJson();
      final rule =
          ((json['redflags'] as Map)['rules'] as List).first
              as Map<String, Object?>;
      rule
        ..remove('when')
        ..['patterns'] = {'en': <String>[], 'si': <String>[]};

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('accepts a text-only red flag with an empty when', () {
      final json = sampleJson();
      final rule =
          ((json['redflags'] as Map)['rules'] as List).first
              as Map<String, Object?>;
      rule.remove('when');

      expect(ContentBundle.fromJson(json).redFlags.rules.first.when, isEmpty);
    });

    test('rejects a maps_url that is not a string', () {
      final json = sampleJson();
      final row = (json['directory'] as List).first as Map<String, Object?>;
      row['maps_url'] = 42;

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects a not-covered card with no reviewer (T2)', () {
      final json = sampleJson();
      (json['not_covered'] as Map<String, Object?>).remove('reviewed_by');

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('rejects a bundle with no not-covered card (C10)', () {
      final json = sampleJson()..remove('not_covered');

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });

    test('treats missing optional sections as empty', () {
      final json = sampleJson()
        ..remove('tips')
        ..remove('tip_topics')
        ..remove('directory')
        ..remove('model');

      final bundle = ContentBundle.fromJson(json);

      expect(bundle.tips, isEmpty);
      expect(bundle.directory, isEmpty);
      expect(bundle.model, isNull);
    });

    test('a presentation has no other common causes unless it lists them '
        '(D9)', () {
      final p = sampleContent().presentation('sample_fever')!;

      expect(p.otherCommonCauses, isEmpty);
    });

    test('reads other_common_causes in the order written (D9)', () {
      final json = sampleJson();
      presentationJson(json)['other_common_causes'] = [
        {'en': 'Other one', 'si': '[si] Other one', 'ta': '[ta] Other one'},
        {'en': 'Other two', 'si': '[si] Other two', 'ta': '[ta] Other two'},
      ];

      final p = ContentBundle.fromJson(json).presentation('sample_fever')!;

      expect(p.otherCommonCauses.map((name) => name.en), [
        'Other one',
        'Other two',
      ]);
      expect(p.otherCommonCauses.first.of(AppLanguage.ta), '[ta] Other one');
      // Names only: they add no cause to the table.
      expect(p.differentials.map((d) => d.id), [
        'cause_a',
        'cause_b',
        'cause_c',
      ]);
    });

    test('rejects an other common cause missing a language (L1)', () {
      final json = sampleJson();
      presentationJson(json)['other_common_causes'] = [
        {'en': 'Other one', 'si': '[si] Other one'},
      ];

      expect(() => ContentBundle.fromJson(json), throwsFormatException);
    });
  });

  group('applies_to', () {
    test('an empty set means everyone', () {
      final p = sampleContent().presentation('sample_fever')!;

      expect(
        p.differential('cause_a')!.appliesTo(AgeBand.age65Plus, Sex.male),
        isTrue,
      );
      expect(
        p.differential('cause_c')!.appliesTo(AgeBand.under5, Sex.female),
        isTrue,
      );
      expect(
        p.differential('cause_c')!.appliesTo(AgeBand.age18To64, Sex.female),
        isFalse,
      );
    });

    test('red-flag age bands', () {
      final rules = sampleContent().redFlags.rules;

      expect(rules.first.appliesTo(AgeBand.age65Plus), isTrue);
      expect(rules.last.appliesTo(AgeBand.under5), isTrue);
      expect(rules.last.appliesTo(AgeBand.age5To17), isFalse);
    });
  });

  group('common types', () {
    test('bands order from most urgent', () {
      expect(
        UrgencyBand.selfCare.moreUrgent(UrgencyBand.seeDoctorToday),
        UrgencyBand.seeDoctorToday,
      );
      expect(
        UrgencyBand.emergency.moreUrgent(UrgencyBand.seeDoctorSoon),
        UrgencyBand.emergency,
      );
      expect(UrgencyBand.values.first, UrgencyBand.emergency);
    });

    test('enum JSON names round-trip', () {
      for (final b in AgeBand.values) {
        expect(AgeBand.fromJson(b.json), b);
      }
      for (final b in UrgencyBand.values) {
        expect(UrgencyBand.fromJson(b.json), b);
      }
      for (final s in Sex.values) {
        expect(Sex.fromJson(s.json), s);
      }
      for (final l in AppLanguage.values) {
        expect(AppLanguage.fromCode(l.code), l);
      }
      expect(() => AgeBand.fromJson('adult'), throwsFormatException);
    });

    test('LocalizedText picks the language', () {
      const text = LocalizedText(en: 'a', si: 'b', ta: 'c');

      expect(AppLanguage.values.map(text.of), ['a', 'b', 'c']);
    });
  });
}
