import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga_bundle/bundle.dart';
import 'package:yaml/yaml.dart';

BannedTerms terms(Map<String, Object?> lists, {Report? report}) {
  report ??= Report();
  final doc = {
    for (final kind in BannedKind.values)
      kind.key: lists[kind.key] ?? {'terms': <Object?>[]},
  };
  final banned = BannedTerms.read(doc, const Loc('banned-terms.yaml'), report);
  expect(report.errors, isEmpty);
  return banned!;
}

void main() {
  group('a banned term', () {
    late BannedTerms medicines;
    setUpAll(() {
      medicines = terms({
        'medicines': {
          'terms': ['paracetamol', 'antibiotic*', 'tb', 'பனடோல்'],
        },
        'doses': {
          'patterns': [r'\d+\s*mg\b'],
        },
      });
    });
    String? medicine(String text) => medicines.find(BannedKind.medicines, text);

    test(
      'in Latin letters matches whole words, whatever the case or accents',
      () {
        expect(medicine('Take PARACETAMOL'), 'paracetamol');
        expect(medicine('Take Paracétamol'), 'paracetamol');
        expect(medicine('a TB test'), 'tb');
        expect(medicine('a tablet'), isNull);
        expect(medicine('paracetamols'), isNull);
      },
    );

    test('ending in * matches the start of a word', () {
      expect(medicine('antibiotics'), 'antibiotic*');
      expect(medicine('no-antibiotic'), 'antibiotic*');
      expect(medicine('nonantibiotic'), isNull);
    });

    test('in Sinhala or Tamil matches anywhere, spaces ignored', () {
      expect(
        medicine('\u0BAA\u0BA9\u0B9F\u0BCB\u0BB2\u0BCD\u0B95\u0BB3\u0BCD'),
        '\u0BAA\u0BA9\u0B9F\u0BCB\u0BB2\u0BCD',
      );
      expect(
        medicine('\u0BAA\u0BA9 \u0B9F\u0BCB\u0BB2\u0BCD'),
        '\u0BAA\u0BA9\u0B9F\u0BCB\u0BB2\u0BCD',
      );
      // The vowel sign typed as two parts.
      expect(
        medicine('\u0BAA\u0BA9\u0B9F\u0BC7\u0BBE\u0BB2\u0BCD'),
        '\u0BAA\u0BA9\u0B9F\u0BCB\u0BB2\u0BCD',
      );
    });

    test('pattern matches the lower-case text, punctuation kept', () {
      expect(medicines.find(BannedKind.doses, 'Give 500MG'), '500mg');
      expect(medicines.find(BannedKind.doses, 'fever for 5 days'), isNull);
    });
  });

  group('the list', () {
    test('fails on a term with no letter or digit', () {
      final report = Report();
      BannedTerms.read(
        {
          for (final kind in BannedKind.values)
            kind.key: {'terms': <Object?>[]},
          'medicines': {
            'terms': ['?!'],
          },
        },
        const Loc('banned-terms.yaml'),
        report,
      );
      expect(report.errors.single.toString(), contains('can never match'));
    });

    test(
      'fails when a list is missing, so no check is turned off in silence',
      () {
        final report = Report();
        BannedTerms.read(
          {
            'conditions': {'terms': <Object?>[]},
          },
          const Loc('banned-terms.yaml'),
          report,
        );
        expect(report.errors.map((d) => '$d'), [
          for (final key in [
            'conclusions',
            'medicines',
            'doses',
            'diet_and_fluids',
          ])
            allOf(contains(key), contains('missing')),
        ]);
      },
    );

    test('fails on a pattern that is not a regular expression', () {
      final report = Report();
      BannedTerms.read(
        {
          for (final kind in BannedKind.values)
            kind.key: {'terms': <Object?>[]},
          'doses': {
            'patterns': ['(mg'],
          },
        },
        const Loc('banned-terms.yaml'),
        report,
      );
      expect(
        report.errors.single.toString(),
        contains('not a valid regular expression'),
      );
    });
  });

  group('content/banned-terms.yaml', () {
    late BannedTerms banned;

    setUpAll(() {
      final report = Report();
      final text = File('../../content/banned-terms.yaml').readAsStringSync();
      final doc = plain(loadYaml(text), const Loc('banned-terms.yaml'), report);
      banned = BannedTerms.read(doc, const Loc('banned-terms.yaml'), report)!;
      expect(report.all, isEmpty);
    });

    List<BannedKind> kindsIn(String text) => [
      for (final kind in BannedKind.values)
        if (banned.find(kind, text) != null) kind,
    ];

    test('catches advice', () {
      expect(kindsIn('Take paracetamol 500 mg'), [
        BannedKind.medicines,
        BannedKind.doses,
      ]);
      expect(kindsIn('Give 2 tablets twice a day'), [BannedKind.doses]);
      expect(kindsIn('Drink plenty of fluids'), [BannedKind.dietAndFluids]);
      expect(kindsIn('Give ORS or king coconut water'), [
        BannedKind.dietAndFluids,
      ]);
      expect(kindsIn('This is dengue'), [BannedKind.conditions]);
      expect(kindsIn('You are suffering from a chest infection'), [
        BannedKind.conclusions,
      ]);
      expect(kindsIn('An 80% chance'), [BannedKind.conclusions]);
    });

    test('lets plain warning signs and tests through', () {
      for (final text in [
        'Not able to drink or breastfeed',
        'Vomiting everything, or more than 3 times in a day',
        'Bleeding from the gums or nose',
        'Fast or difficult breathing',
        'Drowsy, confused or hard to wake',
        'Passing very little urine',
        'Fever for more than 2 days',
        'Cold, clammy hands and feet',
        'Unable to keep fluids down',
        'Watery stools',
        'Full blood count (FBC)',
        'Chest X-ray',
      ]) {
        expect(kindsIn(text), isEmpty, reason: text);
      }
    });
  });
}
