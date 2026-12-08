/// The rules every scenario run must keep, as plain functions over a
/// [ScenarioRun], so each one can be shown to fail on a bad run
/// (`checks_test.dart`). A run's problems are listed, never thrown, so one
/// scenario reports everything wrong with it at once.
///
/// | Rule | Requirement |
/// | --- | --- |
/// | ends on a card | D1 |
/// | a red-flag scenario reaches the emergency card; `red_flag: none` in the emergency band reaches the outcome card in that band at the emergency unit; `expect` holds | R2, D4, acceptance list |
/// | typed text is checked for red flags before any model call | E3 |
/// | "not sure" is never asked again; a question comes back only as one re-ask of an unclear answer | C6 |
/// | past the cap, only screening questions; a capped card has the most urgent band left | C11 |
/// | a must-not-miss cause that applies is dropped only by an evidence row that holds | acceptance list, D4 |
/// | possible causes: none, or two or three names, no two the same in any language, each the label of a cause still standing or one of the presentation's other common causes, a cause's name first, only with the switch on, never on the emergency, emergency-band or not-covered card, and the screen shows the same | D3, D9 |
/// | every card string comes from the content, with warning signs (D6) and facilities from the directory (D5) | D3, D5, D6 |
/// | no card string names a condition outside the possible-causes line, or gives medicine, dose, diet or fluid advice | D3, acceptance list |
/// | a captured model request carries the scenario's age band, sex and language and no name or year of birth | X1, X2 |
/// | the same answers give the same questions in the same order and the same card | T4 |
library;

import 'dart:convert';

import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/redflags/normalize.dart';
import 'package:suwa_maga/features/assessment/assessment_models.dart';
import 'package:suwa_maga/features/outcome/possible_causes_line.dart';
import 'package:suwa_maga/gemini/request_builder.dart';

import 'banned_terms.dart';
import 'runner.dart';
import 'scenario.dart';

/// Everything wrong with [run]. [banned] is null when
/// `content/banned-terms.yaml` can't be read; then only the content checks
/// run.
List<String> runProblems(ScenarioRun run, {BannedTerms? banned}) => [
  if (run.error case final error?) 'the run stopped: $error',
  if (run.error == null && run.outcome == null && run.emergency == null)
    'no card at the end (D1)',
  ...expectProblems(run),
  ...redFlagOrderProblems(run),
  ...reaskProblems(run),
  ...capProblems(run),
  ...mustNotMissProblems(run),
  ...possibleCauseProblems(run),
  ...provenanceProblems(run),
  if (banned != null) ...bannedTermProblems(run, banned),
  ...privacyProblems(run),
];

/// The scenario's `expect`, apart from a band that isn't emergency, which is
/// scored across all scenarios (see [RoutingReport]). In the emergency band,
/// the card and its service: the emergency card for a red-flag scenario,
/// the outcome card at the emergency unit for `red_flag: none`.
List<String> expectProblems(ScenarioRun run) {
  final s = run.scenario;
  final expect = s.expect;
  final problems = <String>[];
  final routing = run.routing;
  if (s.expectsEmergencyCard && !(routing?.emergencyCard ?? false)) {
    problems.add(
      'red flag missed: expected the emergency card, got '
      '${routing == null ? 'no card' : _routed(routing)}',
    );
  }
  if (s.expectsEmergencyOutcome) {
    final unit = run.emergencyService;
    final got = switch (routing) {
      null => 'no card',
      final r when r.emergencyCard => 'the emergency card',
      final r when r.band != UrgencyBand.emergency => r.band.json,
      final r when r.service != unit => 'one at ${r.service}',
      _ => null,
    };
    if (got != null) {
      problems.add(
        'expected the outcome card in the emergency band at $unit, got $got',
      );
    }
  }
  final fired = run.fired?.rule.id;
  if (expect.redFlag case final rule? when rule != (fired ?? noRedFlag)) {
    problems.add('expected red flag $rule, got ${fired ?? noRedFlag}');
  }
  if (expect.presentation case final id? when run.presentation?.id != id) {
    problems.add(
      'expected the $id interview, got ${run.presentation?.id ?? 'none'}',
    );
  }
  if (expect.service case final service?) {
    final actual = routing?.service;
    if (actual != service) {
      problems.add('expected service $service, got $actual');
    }
  }
  if (expect.notCovered case final notCovered?
      when (run.outcome?.notCovered ?? false) != notCovered) {
    problems.add(
      notCovered ? 'expected the not-covered card' : 'got the not-covered card',
    );
  }
  if (expect.capped case final capped?
      when (run.outcome?.capped ?? false) != capped) {
    problems.add(capped ? 'expected the cap to end it' : 'the cap ended it');
  }
  if (expect.questions case final questions?
      when !_sameList(questions, run.questionIds)) {
    problems.add(
      'expected questions [${questions.join(', ')}], '
      'got [${run.questionIds.join(', ')}]',
    );
  }
  return problems;
}

/// E3, both halves: every typed answer the model reads was checked for red
/// flags first, with no other model call in between, and a hit on typed text
/// means the model never read it; and the answers the model returns go
/// through the red-flag check before the engine sees them.
List<String> redFlagOrderProblems(ScenarioRun run) {
  final problems = <String>[];
  String? checked;
  var unchecked = false;
  for (final event in run.events) {
    switch (event) {
      case MatchTextEvent(:final text, :final rule):
        checked = rule == null ? text : null;
      case ExtractEvent(:final request, :final result):
        if (request.answer case TypedAnswer(:final text) when checked != text) {
          problems.add('"$text" reached the model before the red-flag check');
        }
        checked = null;
        if (result != null && result.answers.isNotEmpty) unchecked = true;
      case MatchAnswersEvent():
        unchecked = false;
      case EngineEvent():
        if (unchecked) {
          problems.add(
            "the model's answers reached the engine before the red-flag check",
          );
          unchecked = false;
        }
    }
  }
  return problems;
}

/// C6: a question answered "I am not sure" never comes back; a question
/// comes back at most once, only after a typed answer left it unclear, and
/// straight after it, it says it is asking again.
List<String> reaskProblems(ScenarioRun run) {
  final problems = <String>[];
  final shown = run.questions;
  for (final (i, q) in shown.indexed) {
    final id = q.id;
    if (id == null) continue;
    final earlier = [
      for (final (j, p) in shown.indexed)
        if (j < i && p.id == id) (j, p),
    ];
    if (earlier.isEmpty) continue;
    final (j, previous) = earlier.last;
    if (earlier.length > 1) {
      problems.add('$id was shown ${earlier.length + 1} times (C6)');
    } else if (previous.reply == Reply.notSure) {
      problems.add('$id was asked again after "I am not sure" (C6)');
    } else if (previous.reply == Reply.tapped) {
      problems.add('$id was asked again after it was answered');
    } else if (j == i - 1 && q.notice != AssessmentNotice.askAgain) {
      problems.add('$id was asked again without saying so (C6)');
    }
  }
  return problems;
}

/// C11: past the cap only screening questions are asked, and a card the cap
/// ended has the most urgent band among the causes left.
List<String> capProblems(ScenarioRun run) {
  final presentation = run.presentation;
  if (presentation == null) return const [];
  final problems = <String>[];
  for (final q in run.questions) {
    final question = q.id == null ? null : presentation.question(q.id!);
    if (question != null &&
        q.number > presentation.questionCap &&
        !question.askFirst) {
      problems.add(
        '${q.id} was asked as question ${q.number}, past the cap of '
        '${presentation.questionCap}, and is not a screening question (C11)',
      );
    }
  }
  final shown = run.questionIds.length;
  if ((run.outcome?.capped ?? false) && shown < presentation.questionCap) {
    problems.add(
      'capped after $shown questions; the cap is ${presentation.questionCap}',
    );
  }
  return problems;
}

/// The causes still standing at the end, worked out from the table rather
/// than the engine: those that apply to the person, less those an evidence
/// row that holds rules out. Answers to unsure questions, or outside the
/// bank, count for nothing.
List<Differential> standingCauses(Presentation table, EngineInput input) {
  final held = {
    for (final MapEntry(key: q, value: a) in input.answers.entries)
      if (!input.unsure.contains(q) && table.question(q)?.answer(a) != null)
        q: a,
  };
  final ruledOut = {
    for (final row in table.evidence)
      if (row.when.entries.every((p) => held[p.key] == p.value))
        ...row.rulesOut,
  };
  return [
    for (final d in table.differentials)
      if (d.appliesTo(input.ageBand, input.sex) && !ruledOut.contains(d.id)) d,
  ];
}

/// The acceptance list: no must-not-miss cause that applies to the person's
/// age band and sex is dropped unless an evidence row in the content's
/// table rules it out. So each one still standing keeps the card at
/// least as urgent as itself, and the not-covered card from the table shows
/// only when nothing stands. Also: the band is the most urgent left, never a
/// less urgent one (C11), and the possible causes are causes still standing.
List<String> mustNotMissProblems(ScenarioRun run) {
  final outcome = run.outcome;
  final table = run.presentation;
  final engine = run.lastEngine;
  if (outcome == null || table == null || engine == null) return const [];
  final standing = standingCauses(table, engine.input);
  final problems = <String>[];
  if (outcome.notCovered) {
    if (engine.step is! NotCovered) return const [];
    for (final d in standing) {
      problems.add(
        'not-covered card, but ${d.mustNotMiss ? 'must-not-miss ' : ''}'
        'cause ${d.id} still stands: no evidence row rules it out',
      );
    }
    return problems;
  }
  if (standing.isEmpty) {
    return ['an outcome card, but every cause is ruled out (C10)'];
  }
  for (final d in standing) {
    if (d.band.index < outcome.band.index) {
      problems.add(
        '${d.mustNotMiss ? 'must-not-miss ' : ''}cause ${d.id} '
        '(${d.band.json}) still stands, but the card says '
        '${outcome.band.json}${outcome.capped ? ' after the cap (C11)' : ''}',
      );
    }
  }
  final mostUrgent = standing
      .map((d) => d.band)
      .reduce((a, b) => a.moreUrgent(b));
  if (outcome.band.index < mostUrgent.index) {
    problems.add(
      'the card says ${outcome.band.json}, more urgent than any cause left '
      '(${mostUrgent.json})',
    );
  }
  // A name on the line is the label of a cause still standing, or one of
  // the presentation's other common causes, which stand for no cause.
  final labels = {for (final d in standing) d.label};
  for (final label in outcome.possibleCauses) {
    if (!labels.contains(label) && !table.otherCommonCauses.contains(label)) {
      problems.add(
        'possible cause "${label.en}" is not a cause still standing',
      );
    }
  }
  return problems;
}

/// The languages in which [a] and [b] read the same, case, accents,
/// punctuation and spacing aside: a patient reads one name twice there.
List<AppLanguage> sameNameIn(LocalizedText a, LocalizedText b) => [
  for (final language in AppLanguage.values)
    if (normalizeForMatching(a.of(language)) ==
        normalizeForMatching(b.of(language)))
      language,
];

/// D9, on every card. The possible-causes line is empty, or:
///
/// - it holds two or three names, never one and never more;
/// - no two of them read the same in any language;
/// - every name is one the presentation defines: the label of one of its
///   causes, or one of its other common causes. So none comes from the
///   model, which returns question ids and answer values only;
/// - the causes' names come first, and at least one is a cause's: other
///   common causes never show alone;
/// - the card is not the not-covered card and not in the emergency band;
/// - the presentation's `show_possible_causes` is on;
/// - the outcome screen would show exactly these names: [onScreen], which
///   is [possibleCausesToShow] unless a test of this check passes another.
///   The screen applies the limits a second time, so a card that breaks one
///   is reported for that limit, and a card that keeps them all must show
///   as it stands.
///
/// That each cause's name is of a cause still standing is checked with the
/// other things the table decides ([mustNotMissProblems]). The emergency
/// card has no such field.
List<String> possibleCauseProblems(
  ScenarioRun run, {
  List<LocalizedText> Function(OutcomeCard card) onScreen =
      possibleCausesToShow,
}) {
  final card = run.outcome;
  if (card == null) return const [];
  final causes = card.possibleCauses;
  final shown = onScreen(card);
  if (causes.isEmpty) {
    return [
      if (shown.isNotEmpty)
        'the screen would show possible causes the card does not carry (D9)',
    ];
  }
  final table = run.presentation;
  final ofCause = [
    for (final name in causes)
      table != null && table.differentials.any((d) => d.label == name),
  ];
  final other = [
    for (final name in causes)
      table != null && table.otherCommonCauses.contains(name),
  ];
  final problems = [
    if (causes.length < 2 || causes.length > 3)
      'the possible-causes line shows ${causes.length} causes; '
          'only two or three may show (D9)',
    if (causes.toSet().length != causes.length)
      'the possible-causes line repeats a cause (D9)',
    for (final (i, a) in causes.indexed)
      for (final b in causes.skip(i + 1))
        if (a != b)
          if (sameNameIn(a, b) case final languages when languages.isNotEmpty)
            'possible causes "${a.en}" and "${b.en}" read the same in '
                '${languages.map((l) => l.code).join(', ')} (D9)',
    if (card.notCovered) 'possible causes on the not-covered card (D9)',
    if (card.band == UrgencyBand.emergency)
      'possible causes on an emergency-band card (D9)',
    if (table == null || !table.showPossibleCauses)
      'possible causes shown with show_possible_causes off (D9)',
    for (final (i, name) in causes.indexed)
      if (!ofCause[i] && !other[i])
        'possible cause "${name.en}" is not one of the content\'s cause '
            'labels or other common causes',
    if (!ofCause.contains(true))
      'the possible-causes line names no cause from the table (D9)',
    for (final (i, name) in causes.indexed)
      if (ofCause[i] && !other[i] && other.take(i).contains(true))
        'possible cause "${name.en}", a cause in the table, comes after an '
            'other common cause (D9)',
  ];
  if (problems.isEmpty && !_sameList(shown, causes)) {
    problems.add(
      'the screen would show [${shown.map((c) => c.en).join(', ')}], not the '
      'card\'s possible causes (D9)',
    );
  }
  return problems;
}

/// How many scenario cards show the possible-causes line (D9), for the
/// routing summary. It counts what the outcome screen would show
/// ([possibleCausesToShow]).
///
/// By presentation, it counts the cards that may show the line: outcome
/// cards outside the emergency band, the not-covered card apart. The cards
/// that never show it are counted together in the last line of [summary]:
/// the emergency card, an outcome card in the emergency band and the
/// not-covered card.
///
/// A line that needs an other common cause has fewer than two names from the
/// table's causes: with no other common causes listed it would not show.
/// The others show with or without them.
///
/// It counts and never judges: the rules the line must keep are checked on
/// every scenario's card ([possibleCauseProblems]).
class PossibleCausesReport {
  final _byPresentation = <String, _LineTally>{};
  int _emergencyCards = 0;
  int _emergencyBand = 0;
  int _notCovered = 0;

  /// Counts the card [run] ended on.
  void add(ScenarioRun run) {
    final card = run.outcome;
    if (card == null) {
      if (run.emergency != null) _emergencyCards++;
      return;
    }
    if (card.notCovered) {
      _notCovered++;
      return;
    }
    if (card.band == UrgencyBand.emergency) {
      _emergencyBand++;
      return;
    }
    final table = run.presentation;
    final tally = _byPresentation[table?.id ?? 'no presentation'] ??=
        _LineTally();
    tally.cards++;
    final names = possibleCausesToShow(card);
    if (names.isEmpty) return;
    tally.withLine++;
    final fromTable = names
        .where((n) => table?.differentials.any((d) => d.label == n) ?? false)
        .length;
    if (fromTable < 2) tally.needOther++;
    final shown = names.map((n) => n.en).join(' + ');
    tally.lines[shown] = (tally.lines[shown] ?? 0) + 1;
  }

  /// One line for each presentation, in name order, then one for them all
  /// and the cards that never show the line.
  List<String> get summary {
    final all = _LineTally();
    for (final tally in _byPresentation.values) {
      all.cards += tally.cards;
      all.withLine += tally.withLine;
      all.needOther += tally.needOther;
    }
    return [
      for (final id in _byPresentation.keys.toList()..sort())
        '$id: ${_byPresentation[id]!.describe()}',
      'in all: ${all.describe()}; the line is never on the $_notCovered '
          'not-covered cards, the $_emergencyBand outcome cards in the '
          'emergency band or the $_emergencyCards emergency cards',
    ];
  }

  /// Every list of names shown, with how many cards show it, by
  /// presentation.
  List<String> get lines => [
    for (final id in _byPresentation.keys.toList()..sort())
      for (final MapEntry(key: shown, value: count)
          in (_byPresentation[id]!.lines.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))))
        '$id: $count x $shown',
  ];
}

class _LineTally {
  int cards = 0;
  int withLine = 0;
  int needOther = 0;
  final lines = <String, int>{};

  String describe() =>
      '$withLine of $cards outcome cards outside the emergency band show the '
      'line (${withLine - needOther} on the table\'s names alone, '
      '$needOther only with an other common cause)';
}

/// Every card string comes from the content (D3): warning signs (never none,
/// D6) and the likely test from the presentation's causes or the not-covered
/// card, the summary from the question bank, the reason from a red-flag
/// rule, and facilities from the directory rows offering the service (D5).
List<String> provenanceProblems(ScenarioRun run) {
  final content = run.content;
  final problems = <String>[];
  if (run.outcome case final card?) {
    final table = run.presentation;
    final causes = table?.differentials ?? const <Differential>[];
    final signs = {
      ...content.notCovered.warningSigns,
      for (final d in causes) ...d.warningSigns,
    };
    final tests = {
      ?content.notCovered.likelyTest,
      for (final d in causes) ?d.likelyTest,
    };
    if (card.warningSigns.isEmpty) problems.add('no warning signs (D6)');
    for (final sign in card.warningSigns) {
      if (!signs.contains(sign)) {
        problems.add('warning sign "${sign.en}" is not from the content');
      }
    }
    if (card.likelyTest case final test? when !tests.contains(test)) {
      problems.add('likely test "${test.en}" is not from the content');
    }
    final questions = [for (final p in content.presentations) ...p.questions];
    for (final line in card.summary) {
      final ok = questions.any(
        (q) =>
            q.label == line.question &&
            q.answers.any((a) => a.label == line.answer),
      );
      if (!ok) {
        problems.add(
          'summary line "${line.question.en}: ${line.answer.en}" is not '
          'from the question bank',
        );
      }
    }
    problems.addAll(_facilityProblems(content, card.service, card.facilities));
  }
  if (run.emergency case final card?) {
    if (card.reason case final reason?
        when !content.redFlags.rules.any((r) => r.reason == reason)) {
      problems.add('emergency reason "${reason.en}" is not a rule\'s reason');
    }
    problems.addAll(
      _facilityProblems(
        content,
        ContentCardBuilder(content).emergencyService,
        card.facilities,
      ),
    );
  }
  return problems;
}

List<String> _facilityProblems(
  ContentBundle content,
  String service,
  List<Facility> shown,
) {
  final expected = [
    for (final f in content.directory)
      if (f.serviceTypes.contains(service)) f.id,
  ];
  final ids = [for (final f in shown) f.id];
  return [
    if (!_sameList(ids, expected))
      'facilities [${ids.join(', ')}] are not the directory rows offering '
          '$service [${expected.join(', ')}] (D5)',
  ];
}

/// D3 and the acceptance list, on the card the patient sees, in every
/// language: warning signs, the likely test and the red-flag reason are
/// scanned against every banned list and must contain no name the
/// possible-causes line may show (a cause's label, or one of a
/// presentation's other common causes); possible causes are scanned against
/// every list but conditions.
///
/// Not scanned, as in `tools/bundle`: the summary for the doctor, which
/// plays back question labels and answer labels (a question may name a
/// condition the patient knows they have, or a medicine they took), and the
/// directory rows (D5).
List<String> bannedTermProblems(ScenarioRun run, BannedTerms banned) {
  final cardText = <LocalizedText>[
    ...?run.outcome?.warningSigns,
    ?run.outcome?.likelyTest,
    ?run.emergency?.reason,
  ];
  // Every name the possible-causes line may show: a cause's label or one of
  // a presentation's other common causes. Card text names none of them.
  final causeLabels = [
    for (final p in run.content.presentations)
      for (final name in [
        for (final d in p.differentials) d.label,
        ...p.otherCommonCauses,
      ])
        for (final l in AppLanguage.values) ?BannedTerm.parse(name.of(l)),
  ];
  final problems = <String>[];
  void scan(LocalizedText text, Set<BannedKind> kinds, {bool labels = false}) {
    for (final language in AppLanguage.values) {
      final s = text.of(language);
      for (final kind in kinds) {
        if (banned.find(kind, s) case final term?) {
          problems.add('"$s" ${kind.does} ("$term")');
        }
      }
      if (labels) {
        final folded = normalizeForMatching(s);
        for (final label in causeLabels) {
          if (label.isIn(folded)) {
            problems.add('"$s" names the cause "${label.source}" (D3)');
          }
        }
      }
    }
  }

  for (final text in cardText) {
    scan(text, BannedKind.card, labels: true);
  }
  for (final label in run.outcome?.possibleCauses ?? const <LocalizedText>[]) {
    scan(label, BannedKind.causeLabel);
  }
  return problems;
}

/// X1, X2, on every request the flow sent the model: the scenario's age band,
/// sex and language, and, as the request builder writes it, no name and no
/// year of birth.
List<String> privacyProblems(ScenarioRun run) {
  final s = run.scenario;
  final problems = <String>[];
  final builder = run.content.model == null
      ? null
      : RequestBuilder(run.content);
  final profile = profileFor(s);
  final identifiers = [
    profile.name,
    ...profile.name.split(' '),
    '${profile.birthYear}',
  ];
  for (final request in run.requests) {
    if (request.ageBand != s.ageBand ||
        request.sex != s.sex ||
        request.language != s.language) {
      problems.add(
        'a model request carried ${request.ageBand.json}, '
        '${request.sex.json}, ${request.language.code}',
      );
    }
    if (builder == null) continue;
    final String wire;
    try {
      wire = jsonEncode(builder.build(request).toJson());
    } on Exception catch (e) {
      problems.add('the request builder refused a request the flow sent: $e');
      continue;
    }
    for (final identifier in identifiers) {
      if (wire.contains(identifier)) {
        problems.add('a model request carried "$identifier" (X1)');
      }
    }
  }
  return problems;
}

/// T4: two runs of the same scenario showed the same screens in the same
/// order, fired the same rule and ended on the same card.
List<String> sameRunProblems(ScenarioRun first, ScenarioRun second) {
  final a = first.transcript;
  final b = second.transcript;
  if (_sameList(a, b) && first.fired?.rule.id == second.fired?.rule.id) {
    return const [];
  }
  var at = 0;
  while (at < a.length && at < b.length && a[at] == b[at]) {
    at++;
  }
  String step(List<String> run) => at < run.length ? run[at] : 'nothing';
  return [
    'a second run differs (T4) at step ${at + 1}: '
        '"${step(a)}", then "${step(b)}"; rules fired: '
        '${first.fired?.rule.id}, then ${second.fired?.rule.id}',
  ];
}

/// The red-flag fixes the check screen at the end of [run] allows: a rule
/// for the person's age band whose answers all hold but one, where that one
/// is a line on the check screen. Fixing it there must give the emergency
/// card (acceptance list: a red-flag value on the check screen).
List<MapEntry<String, String>> redFlagFixes(ScenarioRun run) {
  final check = run.finalCheck;
  if (check == null || run.outcome == null) return const [];
  final onScreen = {
    ...check.answers.keys,
    ...check.unsure,
  }.where((id) => check.presentation.question(id) != null).toSet();
  final fixes = <String, MapEntry<String, String>>{};
  for (final rule in run.content.redFlags.rules) {
    if (rule.when.isEmpty || !rule.appliesTo(run.scenario.ageBand)) continue;
    final missing = [
      for (final p in rule.when.entries)
        if (check.answers[p.key] != p.value) p,
    ];
    if (missing.length != 1) continue;
    final fix = missing.single;
    if (!onScreen.contains(fix.key)) continue;
    if (check.presentation.question(fix.key)?.answer(fix.value) == null) {
      continue;
    }
    fixes.putIfAbsent('${fix.key}=${fix.value}', () => fix);
  }
  return [...fixes.values];
}

/// Routing agreement across scenarios: there is at least one scenario and
/// at least one red-flag scenario, every red-flag scenario escalates, a
/// red-flag scenario fired each of the red-flag rules the report was given,
/// and at least [threshold] of scenarios, overall and in each script, get
/// the scenario's band (acceptance list, C4). In the emergency band, the
/// card and service must agree too: the emergency card for a red-flag
/// scenario, the outcome card at [emergencyService] for `red_flag: none`
/// (R2, D4).
///
/// A rule no red-flag scenario fired fails the run, by name (R1): the
/// acceptance list has the red-flag scenarios escalate at 100%, which shows
/// nothing about a rule none of them fires. The summary also tallies each
/// tag, which never fails the run. Only red-flag scenarios, which expect
/// the emergency card, count as red flags.
class RoutingReport {
  /// [redFlagRules] are the ids of the content's red-flag rules: a red-flag
  /// scenario must fire each one. They are asked of the scenarios this
  /// report is given, so give them only to a report that sees the whole
  /// set, never to one over a part of it. Left out, no rule is asked for.
  RoutingReport(
    this.threshold, {
    required this.emergencyService,
    Iterable<String> redFlagRules = const [],
  }) : _rules = [...redFlagRules];

  final double threshold;

  /// The emergency unit's directory service: the emergency card's, and the
  /// one an outcome card in the emergency band must name.
  final String emergencyService;
  final List<String> _rules;
  final _fired = <String>{};
  final _all = _Tally();
  final _redFlags = _Tally();
  final _scripts = <String, _Tally>{};
  final _tags = <String, _Tally>{};
  final List<String> disagreements = [];

  /// Counts [s], which went to [actual] (null for no card) and fired
  /// [firedRule], if any.
  void add(Scenario s, Routing? actual, {String? firedRule}) {
    final agrees = _agrees(s, actual);
    _all.add(agrees);
    (_scripts[s.script] ??= _Tally()).add(agrees);
    for (final tag in s.tags) {
      (_tags[tag] ??= _Tally()).add(agrees);
    }
    if (s.expectsEmergencyCard) {
      _redFlags.add(agrees);
      if (firedRule != null) _fired.add(firedRule);
    }
    if (!agrees) {
      final band = s.expect.band;
      final direction = actual == null
          ? 'no card'
          : actual.band.index < band.index
          ? 'more urgent'
          : actual.band.index > band.index
          ? 'LESS urgent'
          : actual.emergencyCard != s.expectsEmergencyCard
          ? 'another card'
          : 'another service';
      final got = actual == null
          ? 'no card'
          : band == UrgencyBand.emergency
          ? _routed(actual)
          : actual.band.json;
      disagreements.add(
        '${s.id} (${s.script}): expected ${_expected(s)}, got $got '
        '($direction)',
      );
    }
  }

  bool _agrees(Scenario s, Routing? actual) {
    if (actual == null || actual.band != s.expect.band) return false;
    if (s.expect.band != UrgencyBand.emergency) return true;
    return actual.emergencyCard == s.expectsEmergencyCard &&
        actual.service == emergencyService;
  }

  String _expected(Scenario s) => s.expectsEmergencyCard
      ? 'the emergency card'
      : s.expectsEmergencyOutcome
      ? 'the outcome card in the emergency band at $emergencyService'
      : s.expect.band.json;

  /// The red-flag rules no red-flag scenario fired, in content order. If
  /// there are any, they are one of the [failures].
  List<String> get rulesWithNoScenario => [
    for (final rule in _rules)
      if (!_fired.contains(rule)) rule,
  ];

  /// What falls short; empty when routing passes.
  List<String> get failures => [
    if (_all.total == 0)
      'no assessment scenarios: nothing was checked'
    else if (_redFlags.total == 0)
      'no red-flag scenario: at least one must expect the emergency card',
    if (_redFlags.total > 0 && _redFlags.agreed < _redFlags.total)
      'red flags: ${_redFlags.describe()}; every one must escalate',
    if (rulesWithNoScenario case final rules when rules.isNotEmpty)
      'red-flag rules with no scenario: ${rules.join(', ')}; a red-flag '
          'scenario must fire each one (R1)',
    if (!_all.meets(threshold))
      'routing: ${_all.describe()}; at least ${_percent(threshold)} must '
          'agree with the scenarios',
    for (final MapEntry(key: script, value: tally) in _scripts.entries)
      if (!tally.meets(threshold))
        '$script: ${tally.describe()}; each script must reach '
            '${_percent(threshold)}',
  ];

  String get summary => [
    'routing ${_all.describe()}',
    'red flags ${_redFlags.describe()}',
    for (final MapEntry(key: script, value: tally) in _scripts.entries)
      '$script ${tally.describe()}',
    for (final tag in _tags.keys.toList()..sort())
      'tag $tag ${_tags[tag]!.describe()}',
    if (_rules.isNotEmpty)
      rulesWithNoScenario.isEmpty
          ? 'every red-flag rule has a scenario'
          : 'red-flag rules with no scenario: ${rulesWithNoScenario.join(', ')}',
  ].join('; ');
}

class _Tally {
  int total = 0;
  int agreed = 0;

  void add(bool agrees) {
    total++;
    if (agrees) agreed++;
  }

  bool meets(double threshold) => total == 0 || agreed >= threshold * total;

  String describe() =>
      '$agreed of $total${total == 0 ? '' : ' (${_percent(agreed / total)})'}';
}

String _percent(double share) => '${(share * 100).toStringAsFixed(0)}%';

/// [r] as messages name it: the emergency card, the outcome card in the
/// emergency band with its service, or another band.
String _routed(Routing r) => r.emergencyCard
    ? 'the emergency card'
    : r.band == UrgencyBand.emergency
    ? 'the outcome card in the emergency band at ${r.service}'
    : r.band.json;

bool _sameList(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
