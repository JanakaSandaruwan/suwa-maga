// The possible-causes line (D9) on the content's own tables: the real fever
// and cough tables in app/assets/content.json, not fixtures.
//
// For every age band and sex, it follows every interview the buttons allow
// on each table, with the real red-flag matcher, engine and card builder,
// and checks the line on every card reached:
//
// - two or three names, never one and never more;
// - no two names the same in any language;
// - none on a card in the emergency band or on the not-covered card;
// - the names are the ones the table itself calls for, worked out here from
//   the table and not from the engine: the causes still standing, most
//   urgent to tell apart first (must-not-miss, then points, then file
//   order), one name for each disease, so a second cause of a disease never
//   pushes another disease off the list; then the pathway's other common
//   causes, to three names in all;
// - a card with two names to show and no line is one the cap ended while
//   the not-covered card could still have followed (rule 7), and such a
//   card shows none. Whether it could is worked out here from the table's
//   rows, not from the engine. Being capped is not enough: a capped card
//   that does not weigh the not-covered card shows its names;
// - the outcome screen would show what the card carries.
//
// At every question on the way it also takes the card the question cap
// would give there, as when typed answers asked again have used the cap up
// (C11).
//
// Each table is walked three times: as it is; once more from a bundle read
// afresh, which must give the same (T4); and with the pathway's
// other_common_causes taken away, where the line shows the causes' names
// alone and nothing when fewer than two diseases are left. That last walk
// is compared with the first, which is kept.
//
// What an interview is here. A question that no evidence row and no ask_if
// names changes nothing the engine works out, so it gets one answer: the
// first that fires no red flag. Every other question gets each of its
// answers in turn, and "I am not sure". An answer that fires a red-flag rule
// ends on the emergency card, which has no possible causes at all (R2).
//
// With no bundle built, the tests are skipped, saying how to build it, as
// the scenario tests are.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';
import 'package:suwa_maga/engine/redflags/content_red_flag_matcher.dart';
import 'package:suwa_maga/features/outcome/possible_causes_line.dart';

import '../scenarios/support/checks.dart' show sameNameIn, standingCauses;
import '../scenarios/support/suite.dart' show repoRoot;

/// What one walk of a table found.
class Tally {
  /// Interviews a red-flag answer ended, on the emergency card.
  int emergencyCards = 0;

  /// Outcome cards in the emergency band.
  int emergencyBand = 0;
  int notCovered = 0;

  /// Outcome cards outside the emergency band, the not-covered card apart.
  int cards = 0;

  /// Of [cards], those that show the line, by how many names.
  final withNames = <int, int>{};

  /// Of the cards with a line, those with fewer than two names from the
  /// table's causes: an other common cause makes the second.
  int needOther = 0;

  /// Of [cards], those with no line because the presentation has the line
  /// switched off: all of them or none.
  int switchedOff = 0;

  /// Of [cards], those with no line because fewer than two names are left.
  int oneName = 0;

  /// Of [cards], those with no line though two names or more are left,
  /// because the cap ended the interview while the not-covered card could
  /// still have followed (rule 7). Nothing else excuses such a card.
  int weighedNotCovered = 0;

  /// Every list of names shown, in English, with how many cards show it.
  final shown = <String, int>{};

  /// FNV-1a (64-bit) of everything the triage decided at each ending, in
  /// order: who, the answers, and the card's band, service, likely test,
  /// warning signs and whether the cap ended it. The names are left out, so
  /// a change to the possible-causes line leaves this as it was, and a
  /// change to a question asked or to anything else on a card does not.
  int _hash = 0xcbf29ce484222325;

  void hash(String line) {
    for (final byte in utf8.encode('$line\n')) {
      _hash = (_hash ^ byte) * 0x100000001b3;
    }
  }

  String get digest =>
      BigInt.from(_hash).toUnsigned(64).toRadixString(16).padLeft(16, '0');

  int get withLine => withNames.values.fold(0, (a, b) => a + b);

  int get endings => emergencyCards + emergencyBand + notCovered + cards;

  String describe() =>
      '$endings endings: $emergencyCards on the emergency card, '
      '$emergencyBand outcome cards in the emergency band, $notCovered '
      'not-covered cards, $cards other outcome cards, of which $withLine '
      'show the possible-causes line '
      '(${[for (final n in withNames.keys.toList()..sort()) '$n names: ${withNames[n]}'].join(', ')}'
      '${withLine == 0 ? 'none' : ''}; $needOther only with an other common '
      'cause) and ${cards - withLine} show none '
      '(${switchedOff > 0 ? 'the line is switched off' : '$oneName with fewer than two names left, '
                '$weighedNotCovered where the cap weighed the not-covered card'}). '
      'Triage digest, names left out: $digest';
}

String _text(LocalizedText? t) => t == null ? '-' : '${t.en}|${t.si}|${t.ta}';

/// The names the table calls for on a card for [input], worked out from the
/// table: one name for each disease among the causes still standing, in the
/// order must-not-miss first, then most points, then file order; then the
/// other common causes; three at most.
List<LocalizedText> namesTheTableCallsFor(Presentation p, EngineInput input) {
  final standing = standingCauses(p, input);
  final held = {
    for (final MapEntry(key: q, value: a) in input.answers.entries)
      if (!input.unsure.contains(q) && p.question(q)?.answer(a) != null) q: a,
  };
  final points = <String, int>{};
  for (final row in p.evidence) {
    if (!row.when.entries.every((w) => held[w.key] == w.value)) continue;
    for (final id in row.supports.toSet()) {
      points[id] = (points[id] ?? 0) + 1;
    }
  }
  final ranked = standing.indexed.toList()
    ..sort((x, y) {
      final (i, a) = x;
      final (j, b) = y;
      if (a.mustNotMiss != b.mustNotMiss) return a.mustNotMiss ? -1 : 1;
      final byPoints = (points[b.id] ?? 0) - (points[a.id] ?? 0);
      return byPoints != 0 ? byPoints : i - j;
    });
  final names = <LocalizedText>[];
  for (final (_, cause) in ranked) {
    if (!names.contains(cause.label)) names.add(cause.label);
  }
  if (names.length > 3) names.length = 3;
  for (final other in p.otherCommonCauses) {
    if (names.length < 3 && !names.contains(other)) names.add(other);
  }
  return names;
}

/// Whether answers the buttons could still give after [input] would leave no
/// cause standing. Then the not-covered card could still have followed, and
/// a card the cap gives there weighs it and names nothing (rule 7, C10).
///
/// Worked out from the table, not from the engine: some set of rows that
/// rule causes out, agreeing with one another and with the answers held,
/// leaves no cause. A row's questions must still be askable by button: not
/// answered and not "not sure" already, and each with its own `ask_if`
/// given too, to any depth.
bool couldStillLeaveNoCause(Presentation p, EngineInput input) {
  final held = {
    for (final MapEntry(key: q, value: a) in input.answers.entries)
      if (!input.unsure.contains(q) && p.question(q)?.answer(a) != null) q: a,
  };
  final rows = [
    for (final row in p.evidence)
      if (row.rulesOut.isNotEmpty) row,
  ];

  // [given] with [pairs] answered too, and the `ask_if` of each question
  // that adds. Null when a pair is answered another way, or names a
  // question that can't be asked any more.
  Map<String, String>? give(
    Map<String, String> given,
    Map<String, String> pairs,
  ) {
    final next = {...given};
    final todo = [...pairs.entries];
    while (todo.isNotEmpty) {
      final MapEntry(key: id, value: answer) = todo.removeLast();
      if (next[id] case final has?) {
        if (has != answer) return null;
        continue;
      }
      if (input.unsure.contains(id) || input.answers.containsKey(id)) {
        return null;
      }
      final question = p.question(id);
      if (question == null || question.answer(answer) == null) return null;
      next[id] = answer;
      todo.addAll(question.askIf.entries);
    }
    return next;
  }

  bool leavesNone(Map<String, String> given) => standingCauses(
    p,
    EngineInput(
      presentationId: p.id,
      answers: given,
      ageBand: input.ageBand,
      sex: input.sex,
      questionsShown: input.questionsShown,
      unsure: input.unsure,
    ),
  ).isEmpty;

  bool from(int first, Map<String, String> given) {
    if (leavesNone(given)) return true;
    for (var i = first; i < rows.length; i++) {
      final next = give(given, rows[i].when);
      // Contradicted, or it holds already and adds nothing.
      if (next == null || next.length == given.length) continue;
      if (from(i + 1, next)) return true;
    }
    return false;
  }

  return from(0, held);
}

/// Walks every interview the buttons allow on [p] in [content], for every
/// age band and sex, checking the possible-causes line on every card.
Tally walkTable(ContentBundle content, Presentation p) {
  final engine = TableDifferentialEngine(content);
  final cards = ContentCardBuilder(content);
  final matcher = ContentRedFlagMatcher(content.redFlags.rules);
  final tally = Tally();

  // The questions whose answers the engine reads: named by an evidence row
  // or by another question's ask_if.
  final read = {
    for (final row in p.evidence) ...row.when.keys,
    for (final q in p.questions) ...q.askIf.keys,
  };

  for (final ageBand in AgeBand.values) {
    for (final sex in Sex.values) {
      EngineInput input(
        Map<String, String> answers,
        Set<String> unsure,
        int shown,
      ) => EngineInput(
        presentationId: p.id,
        answers: answers,
        ageBand: ageBand,
        sex: sex,
        questionsShown: shown,
        unsure: unsure,
      );

      void ending(EngineInput at, EngineStep step, List<String> log) {
        final where = '${p.id} ${ageBand.json} ${sex.json} after $log';
        final card = switch (step) {
          final EngineOutcome o => cards.outcome(
            presentation: p,
            result: o,
            answers: at.answers,
          ),
          NotCovered() => cards.notCovered(
            presentation: p,
            answers: at.answers,
          ),
          AskQuestion() => fail('an interview ended on a question: $where'),
        };
        tally.hash(
          '${ageBand.json} ${sex.json} ${log.join(',')} => '
          '${card.notCovered ? 'not covered ' : ''}${card.band.json} '
          '${card.service} ${_text(card.likelyTest)} '
          '${card.warningSigns.map(_text).join('+')} '
          '${card.capped ? 'capped' : ''}',
        );

        final names = possibleCausesToShow(card);
        expect(
          names,
          card.possibleCauses,
          reason: 'the screen and the card builder disagree: $where',
        );
        if (card.notCovered || card.band == UrgencyBand.emergency) {
          card.notCovered ? tally.notCovered++ : tally.emergencyBand++;
          expect(names, isEmpty, reason: 'names on such a card: $where');
          return;
        }
        tally.cards++;

        final called = namesTheTableCallsFor(p, at);
        // Rule 7: the cap ended the interview while answers the buttons
        // could still give would have left no cause, so the card weighs the
        // not-covered card, which names nothing.
        final weighs = card.capped && couldStillLeaveNoCause(p, at);
        if (names.isEmpty) {
          // No line: the switch is off, fewer than two names are left, or
          // the card weighs the not-covered card. A capped card that does
          // not weigh it shows its names like any other.
          if (!p.showPossibleCauses) {
            tally.switchedOff++;
          } else if (called.length < 2) {
            tally.oneName++;
          } else {
            expect(
              weighs,
              isTrue,
              reason: 'no line, though the table calls for $called: $where',
            );
            tally.weighedNotCovered++;
          }
          return;
        }
        expect(p.showPossibleCauses, isTrue, reason: 'switch off: $where');
        expect(
          weighs,
          isFalse,
          reason: 'names on a card that weighs the not-covered card: $where',
        );
        expect(names.length, inInclusiveRange(2, 3), reason: where);
        for (final (i, a) in names.indexed) {
          for (final b in names.skip(i + 1)) {
            expect(
              sameNameIn(a, b),
              isEmpty,
              reason: '"${a.en}" and "${b.en}" read the same: $where',
            );
          }
        }
        expect(names, called, reason: 'not the names the table calls: $where');

        tally.withNames[names.length] =
            (tally.withNames[names.length] ?? 0) + 1;
        final fromTable = names
            .where((n) => p.differentials.any((d) => d.label == n))
            .length;
        expect(fromTable, greaterThan(0), reason: 'no cause named: $where');
        if (fromTable < 2) tally.needOther++;
        tally.shown.update(
          names.map((n) => n.en).join(' + '),
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }

      void visit(
        Map<String, String> answers,
        Set<String> unsure,
        int shown,
        List<String> log,
      ) {
        if (matcher.matchAnswers(answers, ageBand: ageBand) != null) {
          tally.emergencyCards++;
          tally.hash(
            '${ageBand.json} ${sex.json} ${log.join(',')} => red flag',
          );
          return;
        }
        final at = input(answers, unsure, shown);
        final step = engine.next(at);
        if (step is! AskQuestion) {
          ending(at, step, log);
          return;
        }
        final q = p.question(step.questionId)!;
        expect(
          shown,
          lessThan(p.questionCap),
          reason: 'the buttons reached the cap: ${p.id} after $log',
        );
        // The card the cap would give here. Screening questions are asked
        // even past the cap, so it may still be a question.
        final capped = input(answers, unsure, p.questionCap);
        if (engine.next(capped) case final EngineStep end
            when end is! AskQuestion) {
          ending(capped, end, [...log, 'the cap']);
        }

        if (!read.contains(q.id)) {
          for (final a in q.answers) {
            final next = {...answers, q.id: a.id};
            if (matcher.matchAnswers(next, ageBand: ageBand) != null) continue;
            visit(next, unsure, shown + 1, [...log, '${q.id}=${a.id}']);
            return;
          }
          // Every answer fires a rule: "I am not sure" is the way on.
          visit(
            answers,
            {...unsure, q.id},
            shown + 1,
            [...log, '${q.id} not sure'],
          );
          return;
        }
        for (final a in q.answers) {
          visit(
            {...answers, q.id: a.id},
            unsure,
            shown + 1,
            [...log, '${q.id}=${a.id}'],
          );
        }
        visit(
          answers,
          {...unsure, q.id},
          shown + 1,
          [...log, '${q.id} not sure'],
        );
      }

      visit(const {}, const {}, 0, const []);
    }
  }
  return tally;
}

/// [content] with no other common causes in any presentation: every other
/// field as it is.
ContentBundle withoutOtherCommonCauses(ContentBundle content) => ContentBundle(
  contentVersion: content.contentVersion,
  redFlags: content.redFlags,
  presentations: [
    for (final p in content.presentations)
      Presentation(
        id: p.id,
        reviewedBy: p.reviewedBy,
        label: p.label,
        hint: p.hint,
        questionCap: p.questionCap,
        differentials: p.differentials,
        questions: p.questions,
        evidence: p.evidence,
        showPossibleCauses: p.showPossibleCauses,
      ),
  ],
  notCovered: content.notCovered,
  tipTopics: content.tipTopics,
  tips: content.tips,
  directory: content.directory,
  model: content.model,
);

void main() {
  const name = 'content tables';
  final repo = repoRoot();
  final file = File('${repo.path}/app/assets/content.json');
  if (!file.existsSync()) {
    test(
      '$name: the possible-causes line on every card',
      () {},
      skip:
          'There is no app/assets/content.json: nobody has built the content '
          'bundle here. To run this, build it: cd tools/bundle && dart run '
          'bin/bundle.dart.',
    );
    return;
  }
  final content = ContentBundle.fromJson(
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
  );
  final bare = withoutOtherCommonCauses(content);

  // Each table's walk as the content is, made once and kept: the test that
  // takes the other common causes away compares with it, and makes it only
  // if it runs on its own.
  final walked = <String, Tally>{};
  Tally asItIs(Presentation p) => walked[p.id] ??= walkTable(content, p);

  test('$name: no two names of a presentation read the same in one language '
      'unless they are one name in all three (D9)', () {
    for (final p in content.presentations) {
      final names = <LocalizedText>{
        for (final d in p.differentials) d.label,
        ...p.otherCommonCauses,
      }.toList();
      for (final (i, a) in names.indexed) {
        for (final b in names.skip(i + 1)) {
          expect(
            sameNameIn(a, b),
            isEmpty,
            reason: '${p.id}: "${a.en}" and "${b.en}"',
          );
        }
      }
      for (final other in p.otherCommonCauses) {
        expect(
          p.differentials.where((d) => d.label == other),
          isEmpty,
          reason: '${p.id}: "${other.en}" is a cause in the table',
        );
      }
    }
  });

  for (final p in content.presentations) {
    // Minutes of work on the real tables, well inside the default limit on
    // a laptop; a slow machine gets room.
    test('$name: ${p.id}: on every card the buttons can reach, the '
        'possible-causes line shows two or three different names, the ones '
        'the table calls for, or none, and never in the emergency band or '
        'on the not-covered card (D9)', () {
      final tally = asItIs(p);
      debugPrint('$name: ${p.id}: ${tally.describe()}');
      for (final shown in tally.shown.keys.toList()..sort()) {
        debugPrint('$name: ${p.id}: ${tally.shown[shown]} x $shown');
      }
      expect(tally.cards, greaterThan(0));
      expect(tally.emergencyCards, greaterThan(0));
      if (p.showPossibleCauses) {
        expect(tally.withLine, greaterThan(0), reason: 'the line never shows');
      } else {
        expect(tally.withLine, 0);
      }

      // The same walk again, from a bundle read afresh: the same questions,
      // cards and names (T4).
      final again = walkTable(
        ContentBundle.fromJson(
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
        ),
        p,
      );
      expect(again.describe(), tally.describe());
      expect(again.shown, tally.shown);
    }, timeout: const Timeout(Duration(minutes: 10)));

    test('$name: ${p.id}: with its other common causes taken away, the line '
        'shows the causes\' names alone, and no question, band, service, '
        'test or warning sign changes (D9)', () {
      final without = walkTable(bare, bare.presentation(p.id)!);
      debugPrint(
        '$name: ${p.id}, no other common causes: ${without.describe()}',
      );
      expect(without.needOther, 0);
      final withThem = asItIs(p);
      // The other common causes change the names and nothing else: the same
      // triage, the same cards, and a line on every card that has two names
      // from the table itself. The cards that lose the line are the ones
      // with one such name.
      expect(without.digest, withThem.digest);
      expect(without.endings, withThem.endings);
      expect(without.cards, withThem.cards);
      expect(without.withLine, withThem.withLine - withThem.needOther);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
