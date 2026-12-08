import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/gemini/table_banned_terms.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('a term', () {
    test('in Latin letters matches whole words, whatever the case, accents '
        'or punctuation', () {
      final banned = TableBannedTerms(terms: ['tb', 'flu']);

      expect(banned.find('a TB test'), 'tb');
      expect(banned.find('T.B.'), isNull, reason: 'two words once folded');
      expect(banned.find('(tb)'), 'tb');
      expect(banned.find('Is it the Flú?'), 'flu');
      expect(banned.find('tablet'), isNull);
      expect(banned.find('football outbreak'), isNull);
      expect(banned.find('fluid in the leg'), isNull);
      expect(banned.find('influenza'), isNull);
    });

    test('ending in * matches the start of a word, not the middle', () {
      final banned = TableBannedTerms(terms: ['antibiotic*', 'dose*']);

      expect(banned.find('needs Antibiotics'), 'antibiotic*');
      expect(banned.find('one antibiotic'), 'antibiotic*');
      expect(banned.find('two doses'), 'dose*');
      expect(banned.find('an overdose'), isNull);
    });

    test('of several words matches across punctuation and extra spaces', () {
      final banned = TableBannedTerms(terms: ['drink plenty', 'rat fever']);

      expect(banned.find('Drink   plenty of water'), 'drink plenty');
      expect(banned.find('drink, plenty'), 'drink plenty');
      expect(banned.find('Rat-fever'), 'rat fever');
      expect(banned.find('not able to drink'), isNull);
    });

    test('in Sinhala or Tamil matches anywhere, spaces ignored', () {
      final banned = TableBannedTerms(terms: ['මී උණ', 'மாத்திரை']);

      expect(banned.find('මීඋණ රෝගය'), 'මී උණ');
      expect(banned.find('ඔබට මී උණක් තිබේද?'), 'මී උණ');
      expect(banned.find('மாத்திரைகள் எடுத்தீர்களா?'), 'மாத்திரை');
      expect(banned.find('ඔබට උණ තිබේද?'), isNull);
    });
  });

  test('a pattern matches the lower-case text, punctuation kept', () {
    final banned = TableBannedTerms(
      patterns: [r'\d+\s*%', r'\d+(\.\d+)?\s*(mg|mcg|ml|g)\b'],
    );

    expect(banned.find('an 80% chance'), r'\d+\s*%');
    expect(banned.find('80 percent'), isNull);
    expect(banned.find('take 500MG'), r'\d+(\.\d+)?\s*(mg|mcg|ml|g)\b');
    expect(banned.find('2.5 ml'), r'\d+(\.\d+)?\s*(mg|mcg|ml|g)\b');
    expect(banned.find('for 5 days'), isNull);
  });

  test('find gives the term as the list writes it, never the text', () {
    final banned = TableBannedTerms(terms: ['  Paracetamol ']);

    expect(banned.find('PARACETAMOL twice'), '  Paracetamol ');
  });

  test('a list with nothing in it finds nothing', () {
    expect(TableBannedTerms().find('paracetamol 500mg'), isNull);
  });

  test('refuses a term that could never match, rather than passing for an '
      'empty list', () {
    for (final term in ['', '   ', '*', '...', '-*']) {
      expect(
        () => TableBannedTerms(terms: ['flu', term]),
        throwsArgumentError,
        reason: '"$term"',
      );
    }
  });

  test('refuses a pattern that is not a regular expression', () {
    expect(() => TableBannedTerms(patterns: [r'\d+(']), throwsFormatException);
  });

  test('takes every list of the real content/banned-terms.yaml (D3), so '
      '#161 can pass them in as they are', () {
    // Relative to `app/`, where `flutter test` runs.
    final yaml = jsonDecode(
      jsonEncode(
        loadYaml(File('../content/banned-terms.yaml').readAsStringSync()),
      ),
    ) as Map<String, Object?>;

    expect(yaml, isNotEmpty);
    for (final MapEntry(key: kind, value: lists) in yaml.entries) {
      final map = lists! as Map<String, Object?>;
      final terms = [...?(map['terms'] as List<Object?>?)].cast<String>();
      final patterns = [...?(map['patterns'] as List<Object?>?)].cast<String>();

      final banned = TableBannedTerms(terms: terms, patterns: patterns);

      expect(terms, isNotEmpty, reason: kind);
      expect(
        banned.find(terms.first.replaceAll('*', '')),
        terms.first,
        reason: 'the first term of $kind finds itself',
      );
    }
  });
}
