/// Runs scenarios through the app's extractor and measures agreement.
library;

import 'package:suwa_maga/core/contracts/contracts.dart';

import 'scenarios.dart';

/// What one scenario got back, against what it expected.
class Outcome {
  Outcome(this.scenario, {this.result, this.error})
    : assert((result == null) != (error == null));

  final Scenario scenario;
  final ExtractionResult? result;

  /// The call or the response failed; the app would ask to tap or type.
  final Object? error;

  Map<String, String> get _got => result?.answers ?? const {};
  Map<String, String> get _want => scenario.expectedAnswers;

  /// The same questions were answered, whatever the values.
  bool get questionsAgree =>
      result != null && _sameSet(_got.keys.toSet(), _want.keys.toSet());

  /// The same answers, and the uncertain questions and nothing-matched flag
  /// where the scenario gives them.
  bool get answersAgree =>
      result != null &&
      _got.length == _want.length &&
      _want.entries.every((e) => _got[e.key] == e.value) &&
      (scenario.expectedUncertain == null ||
          _sameSet(result!.uncertain, scenario.expectedUncertain!)) &&
      (scenario.expectNothingMatched == null ||
          result!.nothingMatched == scenario.expectNothingMatched);

  /// Expected answers that didn't come back.
  int get missed => _want.keys.where((q) => !_got.containsKey(q)).length;

  /// Questions answered with a different value than expected.
  int get wrong => _want.entries
      .where((e) => _got.containsKey(e.key) && _got[e.key] != e.value)
      .length;

  /// Answers to questions the patient didn't address: the riskiest error,
  /// since an answer the patient never gave can rule a cause out.
  int get extra => _got.keys.where((q) => !_want.containsKey(q)).length;

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}

/// Sends each scenario's request to [extractor], one at a time.
Future<List<Outcome>> evaluate(
  List<Scenario> scenarios,
  AnswerExtractor extractor,
) async {
  final outcomes = <Outcome>[];
  for (final scenario in scenarios) {
    try {
      outcomes.add(
        Outcome(scenario, result: await extractor.extract(scenario.request)),
      );
    } on Object catch (error) {
      outcomes.add(Outcome(scenario, error: error));
    }
  }
  return outcomes;
}

/// Agreement over a group of outcomes.
class Tally {
  Tally(this.name, Iterable<Outcome> outcomes) : outcomes = outcomes.toList();

  final String name;
  final List<Outcome> outcomes;

  int get count => outcomes.length;
  int get errors => outcomes.where((o) => o.error != null).length;
  int get questionsAgree => outcomes.where((o) => o.questionsAgree).length;
  int get answersAgree => outcomes.where((o) => o.answersAgree).length;
  int get missed => outcomes.fold(0, (n, o) => n + o.missed);
  int get wrong => outcomes.fold(0, (n, o) => n + o.wrong);
  int get extra => outcomes.fold(0, (n, o) => n + o.extra);
}

/// One tally for everything, then one per tag, in tag order.
List<Tally> tallies(List<Outcome> outcomes) {
  final tags = {for (final o in outcomes) ...o.scenario.tags}.toList()..sort();
  return [
    Tally('all', outcomes),
    for (final tag in tags)
      Tally(tag, outcomes.where((o) => o.scenario.tags.contains(tag))),
  ];
}

/// A plain-text report: the agreement table, then each scenario that did not
/// fully agree, by id. Never prints a patient's text or a transcript.
String report(
  List<Outcome> outcomes, {
  required String model,
  required String location,
  required String modelVersion,
}) {
  final lines = <String>[
    'Gemini extraction eval: $model in $location, prompt $modelVersion',
    '',
    '${'group'.padRight(14)}${'n'.padLeft(5)}${'questions'.padLeft(12)}'
        '${'answers'.padLeft(12)}${'errors'.padLeft(8)}${'missed'.padLeft(8)}'
        '${'wrong'.padLeft(8)}${'extra'.padLeft(8)}',
  ];
  for (final t in tallies(outcomes)) {
    lines.add(
      '${t.name.padRight(14)}${'${t.count}'.padLeft(5)}'
      '${_percent(t.questionsAgree, t.count).padLeft(12)}'
      '${_percent(t.answersAgree, t.count).padLeft(12)}'
      '${'${t.errors}'.padLeft(8)}${'${t.missed}'.padLeft(8)}'
      '${'${t.wrong}'.padLeft(8)}${'${t.extra}'.padLeft(8)}',
    );
  }

  final disagreements = outcomes.where((o) => !o.answersAgree).toList();
  if (disagreements.isNotEmpty) {
    lines
      ..add('')
      ..add('Did not agree:');
    for (final o in disagreements) {
      final got = o.error != null
          ? 'error: ${o.error}'
          : 'answers ${_pairs(o.result!.answers)}, '
                'uncertain ${(o.result!.uncertain.toList()..sort()).join(',')}, '
                'nothing_matched ${o.result!.nothingMatched}';
      lines.add(
        '- ${o.scenario.id} (${o.scenario.file}): '
        'expected ${_pairs(o.scenario.expectedAnswers)}; got $got',
      );
    }
  }
  return '${lines.join('\n')}\n';
}

String _percent(int part, int whole) =>
    whole == 0 ? '-' : '${(100 * part / whole).toStringAsFixed(1)}%';

String _pairs(Map<String, String> answers) {
  final keys = answers.keys.toList()..sort();
  return '{${[for (final k in keys) '$k: ${answers[k]}'].join(', ')}}';
}
