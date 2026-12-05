import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';

import '../../fakes/fakes.dart';
import 'fixture_rules.dart';

const child = AgeBand.under5;
const teen = AgeBand.age5To17;
const adult = AgeBand.age18To64;
const older = AgeBand.age65Plus;

void main() {
  final matcher = ContentRedFlagMatcher(fixtureRules());

  group('matchText', () {
    // (what it shows, raw answer, age band, rule id expected or null)
    const cases = <(String, String, AgeBand, String?)>[
      // English: case, spacing and punctuation don't matter.
      (
        'an English phrase in a sentence',
        'I have been vomiting blood since morning',
        adult,
        'rf_vomit_blood',
      ),
      ('upper case', 'VOMITING BLOOD', adult, 'rf_vomit_blood'),
      (
        'extra spaces, tabs and newlines',
        '  Vomiting \n\t  Blood  ',
        adult,
        'rf_vomit_blood',
      ),
      ('a non-breaking space', 'vomiting\u00A0blood', adult, 'rf_vomit_blood'),
      (
        'punctuation between the words',
        'Vomiting-blood!!',
        adult,
        'rf_vomit_blood',
      ),
      ('a straight apostrophe', "I can't breathe", adult, 'rf_breathing'),
      ('a curly apostrophe', 'I can\u2019t breathe', adult, 'rf_breathing'),
      ('no apostrophe', 'i cant breathe', adult, 'rf_breathing'),
      (
        'a Latin pattern as the start of a longer word',
        'she had seizures',
        adult,
        'rf_seizure',
      ),
      (
        'a Latin pattern at the very start',
        'fits since last night',
        adult,
        'rf_seizure',
      ),
      (
        'a Latin pattern inside a word is not a match',
        'the benefits of rest',
        adult,
        null,
      ),
      (
        'a word-start match after one inside a word',
        'benefits aside, fits all night',
        adult,
        'rf_seizure',
      ),
      (
        'a Latin pattern straight after Sinhala text',
        'ඔහුටfits',
        adult,
        'rf_seizure',
      ),
      (
        'a Sinhala pattern straight after Latin text',
        'mataලේ වමනය',
        adult,
        'rf_vomit_blood',
      ),
      (
        'a Tamil pattern straight after Latin text',
        'enakkuரத்த வாந்தி',
        adult,
        'rf_vomit_blood',
      ),

      // Romanised Sinhala and Tamil (R3).
      ('romanised Sinhala', 'mata husma ganna amarui', adult, 'rf_breathing'),
      (
        'romanised Sinhala in capitals',
        'MATA LE VAMANE',
        adult,
        'rf_vomit_blood',
      ),
      (
        'romanised Sinhala with a macron',
        'L\u0113 vamane',
        adult,
        'rf_vomit_blood',
      ),
      (
        'romanised Sinhala with a combining macron',
        'le\u0304 vamane',
        adult,
        'rf_vomit_blood',
      ),
      ('romanised Tamil', 'nenju vali irukku', adult, 'rf_chest_pain'),
      ('romanised Tamil in capitals', 'RATHA VAANTHI', adult, 'rf_vomit_blood'),

      // Sinhala script.
      (
        'a Sinhala phrase in a sentence',
        'මට ලේ වමනය යනවා',
        adult,
        'rf_vomit_blood',
      ),
      (
        'Sinhala \u0DDA typed as two parts',
        '\u0DBD\u0DD9\u0DCA වමනය',
        adult,
        'rf_vomit_blood',
      ),
      (
        'a Sinhala pattern with a suffix attached',
        'මගේ පපුවේ වේදනාවක් තියෙනවා',
        adult,
        'rf_chest_pain',
      ),
      (
        'Sinhala, every \u0DDA typed as two parts',
        'පපුව\u0DD9\u0DCA ව\u0DD9\u0DCAදනාවක්',
        adult,
        'rf_chest_pain',
      ),
      (
        "Sinhala typed without the pattern's zero-width joiner",
        'අධික ප්රමාණයක ලේ',
        adult,
        'rf_bleeding',
      ),
      (
        'Sinhala with stray zero-width joiners',
        'හුස්\u200Dම ගන්න\u200C අමාරුයි',
        adult,
        'rf_breathing',
      ),
      (
        'Sinhala with extra spaces and a full stop',
        'හුස්ම   ගන්න\nඅමාරුයි.',
        adult,
        'rf_breathing',
      ),
      (
        'Sinhala missing a vowel sign is a different word',
        'ල වමනය',
        adult,
        null,
      ),

      // Tamil script.
      (
        'a Tamil phrase in a sentence',
        'எனக்கு ரத்த வாந்தி வருகிறது',
        adult,
        'rf_vomit_blood',
      ),
      (
        'a Tamil pattern inside a longer spelling',
        'இரத்த வாந்தி',
        adult,
        'rf_vomit_blood',
      ),
      (
        'Tamil \u0BCB typed as two parts',
        'இரத்தப்ப\u0BC7\u0BBEக்கு',
        adult,
        'rf_bleeding',
      ),
      (
        'Tamil with extra spaces',
        'மூச்சு  விட\nமுடியவில்லை',
        adult,
        'rf_breathing',
      ),
      (
        'Tamil missing a vowel sign is a different word',
        'ரத்த வந்தி',
        adult,
        null,
      ),

      // A space in the pattern left out of the answer.
      ('Tamil, the space left out', 'நெஞ்சுவலி', adult, 'rf_chest_pain'),
      (
        'Tamil, the space left out of a longer spelling',
        'இரத்தவாந்தி',
        adult,
        'rf_vomit_blood',
      ),
      ('Sinhala, the space left out', 'ලේවමනය', adult, 'rf_vomit_blood'),
      ('romanised, the space left out', 'nenjuvali', adult, 'rf_chest_pain'),
      (
        'romanised, the space left out, in a sentence',
        'mage papuwekakkuma wadi',
        adult,
        'rf_chest_pain',
      ),
      (
        'romanised, the space left out, still has to start a word',
        'anenjuvali',
        adult,
        null,
      ),

      // Code-mixed.
      (
        'romanised Sinhala mixed with English',
        'mage papuwe chest pain ekak thiyenawa',
        adult,
        'rf_chest_pain',
      ),
      (
        'Sinhala script mixed with English',
        'මට vomiting blood',
        adult,
        'rf_vomit_blood',
      ),
      (
        'Tamil script mixed with romanised Tamil',
        'எனக்கு nenju vali',
        adult,
        'rf_chest_pain',
      ),

      // Age bands (R5).
      (
        'an under-5 rule for a child',
        'baby is not feeding',
        child,
        'rf_infant_not_feeding',
      ),
      (
        'an under-5 rule, romanised',
        'babata kiri bonne na',
        child,
        'rf_infant_not_feeding',
      ),
      ('an under-5 rule for a teenager', 'baby is not feeding', teen, null),
      ('an under-5 rule for an adult', 'baby is not feeding', adult, null),
      (
        'an under-5 rule for an older person',
        'baby is not feeding',
        older,
        null,
      ),
      (
        'an over-65 rule for an older person',
        'he seems confused',
        older,
        'rf_elderly_confused',
      ),
      ('an over-65 rule for an adult', 'he seems confused', adult, null),
      ('an every-band rule for a child', 'chest pain', child, 'rf_chest_pain'),
      (
        'an every-band rule for an older person',
        'chest pain',
        older,
        'rf_chest_pain',
      ),

      // Order: the first rule in the file wins.
      (
        'two rules, first in the file wins',
        "can't breathe and vomiting blood",
        adult,
        'rf_vomit_blood',
      ),
      (
        'two age-band rules, a child gets the first',
        'not feeding and confused',
        child,
        'rf_infant_not_feeding',
      ),
      (
        'a rule out of band is skipped for the next',
        'not feeding and confused',
        older,
        'rf_elderly_confused',
      ),
      (
        'two age-band rules, neither for an adult',
        'not feeding and confused',
        adult,
        null,
      ),

      // No match.
      ('an answer with no red flag', 'I have a mild headache', adult, null),
      ('an empty answer', '', adult, null),
      ('a blank answer', '   \n\t ', adult, null),
      ('punctuation only', '!!! ...', adult, null),
      ('the answer id of an answer-only rule', 'q_days 7_plus', adult, null),
    ];

    for (final (what, answer, band, expected) in cases) {
      test('$what: ${band.json}', () {
        expect(matcher.matchText(answer, ageBand: band)?.id, expected);
      });
    }

    test('ignores patterns with no letters or digits', () {
      final blank = ContentRedFlagMatcher([
        RedFlagRule(
          id: 'rf_blank',
          reason: _reason,
          when: const {'q': 'yes'},
          patterns: const {
            'en': ['   ', '?!'],
            'si': ['\u200D'],
            'romanised': [''],
          },
        ),
      ]);
      for (final answer in ['', 'anything at all', 'ලේ', '?!']) {
        expect(blank.matchText(answer, ageBand: adult), isNull, reason: answer);
      }
    });

    test('tries patterns under any key, whatever their language', () {
      final m = ContentRedFlagMatcher([
        RedFlagRule(
          id: 'rf_any_key',
          reason: _reason,
          patterns: const {
            'ta': ['chest pain'],
            'xx': ['ලේ වමනය'],
          },
        ),
      ]);
      expect(m.matchText('chest pain', ageBand: adult)?.id, 'rf_any_key');
      expect(m.matchText('ලේ වමනය', ageBand: adult)?.id, 'rf_any_key');
    });
  });

  group('matchAnswers', () {
    // (what it shows, answers, age band, rule id expected or null)
    const cases = <(String, Map<String, String>, AgeBand, String?)>[
      ('a one-answer rule', {'q_vomit_blood': 'yes'}, adult, 'rf_vomit_blood'),
      ('a different answer', {'q_vomit_blood': 'no'}, adult, null),
      ('a different question', {'q_other': 'yes'}, adult, null),
      (
        'other answers alongside',
        {'q_days': 'under_3', 'q_screen_bleeding': 'yes'},
        adult,
        'rf_bleeding',
      ),
      ('no answers', {}, adult, null),

      // A rule with two answers needs both.
      (
        'both answers of a two-answer rule',
        {'q_fever': 'yes', 'q_neck_stiff': 'yes'},
        adult,
        'rf_fever_stiff_neck',
      ),
      ('only the first of two answers', {'q_fever': 'yes'}, adult, null),
      ('only the second of two answers', {'q_neck_stiff': 'yes'}, adult, null),
      (
        'one of two answers different',
        {'q_fever': 'yes', 'q_neck_stiff': 'no'},
        adult,
        null,
      ),

      // Age bands (R5): under 5 and over 65 escalate after fewer days.
      (
        '3 to 6 days, under 5',
        {'q_days': '3_to_6'},
        child,
        'rf_fever_days_early',
      ),
      ('3 to 6 days, 5 to 17', {'q_days': '3_to_6'}, teen, null),
      ('3 to 6 days, 18 to 64', {'q_days': '3_to_6'}, adult, null),
      (
        '3 to 6 days, 65 and over',
        {'q_days': '3_to_6'},
        older,
        'rf_fever_days_early',
      ),
      ('7 days or more, under 5', {'q_days': '7_plus'}, child, 'rf_fever_days'),
      (
        '7 days or more, 18 to 64',
        {'q_days': '7_plus'},
        adult,
        'rf_fever_days',
      ),
      (
        'an over-65 answer rule, 65 and over',
        {'q_confused': 'yes'},
        older,
        'rf_elderly_confused',
      ),
      ('an over-65 answer rule, 18 to 64', {'q_confused': 'yes'}, adult, null),

      // Order: the first rule in the file wins.
      (
        'two rules, first in the file wins',
        {'q_breathing': 'hard', 'q_vomit_blood': 'yes'},
        adult,
        'rf_vomit_blood',
      ),
    ];

    for (final (what, answers, band, expected) in cases) {
      test('$what: ${band.json}', () {
        expect(matcher.matchAnswers(answers, ageBand: band)?.id, expected);
      });
    }

    test('never matches a text-only rule, whatever the answers', () {
      final textOnly = ContentRedFlagMatcher([
        RedFlagRule(
          id: 'rf_text_only',
          reason: _reason,
          patterns: const {
            'en': ['chest pain'],
          },
        ),
      ]);
      for (final band in AgeBand.values) {
        expect(textOnly.matchAnswers(const {}, ageBand: band), isNull);
        expect(
          textOnly.matchAnswers(const {'q_chest_pain': 'yes'}, ageBand: band),
          isNull,
        );
      }
    });
  });

  group('every fixture rule', () {
    for (final rule in fixtureRules()) {
      final band = rule.ageBands.isEmpty ? adult : rule.ageBands.first;
      final patterns = rule.patterns.values.expand((p) => p).toList();

      if (patterns.isNotEmpty) {
        test('${rule.id} fires on each of its own patterns', () {
          for (final pattern in patterns) {
            expect(
              matcher.matchText(pattern, ageBand: band),
              isNotNull,
              reason: pattern,
            );
            expect(
              matcher.matchText('before $pattern after', ageBand: band),
              isNotNull,
              reason: pattern,
            );
          }
        });
      }

      if (rule.when.isNotEmpty) {
        test('${rule.id} fires on its own answers', () {
          expect(matcher.matchAnswers(rule.when, ageBand: band)?.id, rule.id);
        });
      }

      for (final other in AgeBand.values) {
        if (rule.appliesTo(other)) continue;
        test('${rule.id} never fires for ${other.json}', () {
          for (final pattern in patterns) {
            expect(
              matcher.matchText(pattern, ageBand: other)?.id,
              isNot(rule.id),
            );
          }
          expect(
            matcher.matchAnswers(rule.when, ageBand: other)?.id,
            isNot(rule.id),
          );
        });
      }
    }
  });

  group('the sample bundle', () {
    final sample = ContentRedFlagMatcher(sampleContent().redFlags.rules);

    test('matches its text patterns in every language', () {
      for (final answer in [
        'Sample  BLEEDING',
        '[si] sample bleeding',
        '[ta] sample bleeding',
        'SAMPLE le',
      ]) {
        expect(
          sample.matchText(answer, ageBand: adult)?.id,
          'rf_sample_bleeding',
          reason: answer,
        );
      }
    });

    test('matches its answer rules by age band', () {
      expect(
        sample.matchAnswers({'q_screen_bleeding': 'yes'}, ageBand: adult)?.id,
        'rf_sample_bleeding',
      );
      expect(
        sample.matchAnswers({'q_days': '3_plus'}, ageBand: child)?.id,
        'rf_sample_child_days',
      );
      expect(sample.matchAnswers({'q_days': '3_plus'}, ageBand: adult), isNull);
    });
  });

  group('the same input gives the same result (T4)', () {
    test('returns the content rule itself, every time', () {
      final rules = fixtureRules();
      final m = ContentRedFlagMatcher(rules);
      final bleeding = rules.firstWhere((r) => r.id == 'rf_bleeding');
      for (var i = 0; i < 3; i++) {
        expect(m.matchText('bleeding', ageBand: adult), same(bleeding));
        expect(
          m.matchAnswers({'q_screen_bleeding': 'yes'}, ageBand: adult),
          same(bleeding),
        );
      }
    });

    test('two matchers over the same rules agree', () {
      final other = ContentRedFlagMatcher(fixtureRules());
      for (final answer in [
        'vomiting blood',
        'மூச்சு விட முடியவில்லை',
        'nothing',
      ]) {
        for (final band in AgeBand.values) {
          expect(
            other.matchText(answer, ageBand: band)?.id,
            matcher.matchText(answer, ageBand: band)?.id,
          );
        }
      }
    });

    test('changing the list it was built from changes nothing', () {
      final rules = fixtureRules();
      final m = ContentRedFlagMatcher(rules);
      rules.clear();
      expect(m.matchText('chest pain', ageBand: adult)?.id, 'rf_chest_pain');
      expect(
        m.matchAnswers({'q_vomit_blood': 'yes'}, ageBand: adult)?.id,
        'rf_vomit_blood',
      );
    });
  });

  test('imports nothing that could reach a network or a model (R4, E3)', () {
    final sources = Directory('lib/engine/redflags')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(sources, isNotEmpty);

    final directive = RegExp(
      r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    bool allowed(String uri) =>
        uri == 'dart:core' ||
        uri == 'dart:collection' ||
        uri.startsWith('package:suwa_maga/core/contracts/') ||
        uri.startsWith('../../core/contracts/') ||
        (!uri.contains(':') && !uri.contains('..'));

    for (final file in sources) {
      for (final m in directive.allMatches(file.readAsStringSync())) {
        expect(allowed(m[1]!), isTrue, reason: '${file.path} imports ${m[1]}');
      }
    }
  });
}

const _reason = LocalizedText(
  en: 'reason',
  si: '[si] reason',
  ta: '[ta] reason',
);
