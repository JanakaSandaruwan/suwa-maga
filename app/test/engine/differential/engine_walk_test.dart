/// Checks the engine against the table itself, on two kinds of input.
///
/// - Every button-only interview a table allows, answer by answer: it ends
///   (termination), asks again after an uncertain answer (C6), and gives the
///   same questions and card each time (T4).
/// - Every set of answers at once, as extraction fills them from a typed or
///   spoken sentence (C5): the step taken is one the rules allow.
///
/// At every ending, an oracle computed from the table, not the engine, checks
/// that no cause is dropped without a row that rules it out, that no
/// screening question is skipped, and the band, service, test, warning signs
/// and possible causes. It checks the stop too (rule 5): an ending the cap
/// didn't cause leaves no answers the buttons could still get that would
/// have left no cause, nor, where the causes left differ in band or service,
/// any that would rule one out; and where the causes left share band and
/// service, a question asked is one whose answer some way to no cause needs.
/// On one band and service the cap ends the interview only when the buttons
/// could still get there. With emergency-band causes left on one service and
/// one likely test, the engine asks, or the cap ends it, only while answers
/// the buttons could still get would rule them all out, and otherwise stops
/// at once, though milder causes could still go (#89). With emergency causes
/// left on two services or two tests, the checks are those for causes that
/// differ in band or service, as before. At the cap, when answers that leave
/// no cause are left, the card weighs the not-covered card (rule 7, #52):
/// the more urgent band, the not-covered service and test if its band is
/// more urgent, its warning signs too, and no possible causes.
///
/// At every question it checks the order too (rule 6, #70): once no
/// screening question is left, while an open question leads to answers the
/// buttons could still give that rule out a remaining must-not-miss cause,
/// by its own answer or as a gate on the way, the question asked is one
/// that does.
///
/// Answers the buttons could get are a whole set, each question in it asked
/// only once its `ask_if` holds in the set: every gate, to any depth, gets
/// the one answer it needs (#55). The chain table has gates two deep and a
/// question behind two gates that share a gate of their own; the clash table
/// has two rows behind opposite answers to one gate.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/engine/card/content_card_builder.dart';
import 'package:suwa_maga/engine/differential/table_differential_engine.dart';

import '../../fakes/fakes.dart';
import 'table_fixtures.dart';

/// Test content shaped like a real table: screening, a screening question
/// gated on a question with no rows, an ask_if follow-up, a row needing two
/// answers, a points-only question, causes limited by age band and sex, and
/// two causes on one band and service, each ruled out by its own rows.
Presentation walkTable() => table(
  id: 'walk',
  cap: 6,
  showPossibleCauses: true,
  causes: [
    cause(
      'c_mnm',
      band: UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'Blood count',
      signs: ['Bleeding', 'Belly pain'],
    ),
    cause(
      'c_child',
      band: UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      service: 'paeds',
      ageBands: {AgeBand.under5},
      signs: ['Drowsy', 'Bleeding'],
    ),
    cause('c_viral', band: UrgencyBand.selfCare, signs: ['Fever past 3 days']),
    cause('c_flu', band: UrgencyBand.selfCare, signs: ['Body aches']),
    cause(
      'c_uti',
      band: UrgencyBand.seeDoctorSoon,
      test: 'Urine test',
      sexes: {Sex.female},
      signs: ['Back pain'],
    ),
    cause(
      'c_resp',
      band: UrgencyBand.seeDoctorSoon,
      service: 'chest',
      signs: ['Fast breathing'],
    ),
  ],
  questions: [
    question('s_breath', askFirst: true),
    question('q_days', answers: ['under_2', '2_to_4', 'over_4']),
    question('q_cough'),
    question('q_urine'),
    question('q_rash', askIf: {'q_days': 'over_4'}),
    question('q_ache'),
    question('q_contact'),
    question('q_vomit'),
    question('s_vomit_count', askFirst: true, askIf: {'q_vomit': 'yes'}),
  ],
  evidence: [
    row({'s_breath': 'no'}, supports: ['c_viral']),
    row({'q_days': 'under_2'}, supports: ['c_viral'], rulesOut: ['c_mnm']),
    row(
      {'q_days': 'over_4', 'q_rash': 'yes'},
      supports: ['c_mnm'],
      rulesOut: ['c_viral'],
    ),
    row({'q_days': '2_to_4', 'q_cough': 'yes'}, rulesOut: ['c_child']),
    row({'q_cough': 'no'}, rulesOut: ['c_resp']),
    row({'q_cough': 'yes'}, supports: ['c_resp']),
    row({'q_urine': 'no'}, rulesOut: ['c_uti']),
    row({'q_cough': 'no', 'q_urine': 'no'}, rulesOut: ['c_viral']),
    row({'q_contact': 'no'}, rulesOut: ['c_flu']),
    row({'q_ache': 'yes'}, supports: ['c_mnm', 'c_viral']),
  ],
);

/// Causes that all share one band and service, so rule 5's stop decides every
/// step. Three shapes the engine must not ask into, or stop short of:
/// - `q_x` is open, but its row against `s_b` needs `q_a: no`, which keeps
///   `s_a`: no way to no cause needs it.
/// - `q_r`'s row against `s_c` needs `q_follow: yes`, whose own row already
///   rules `s_c` out: `q_r` is only ever redundant.
/// - `s_c` goes only through `q_follow`, behind the gate `q_gate`; with
///   `q_gate: no` it can't go at all.
Presentation sharedTable() => table(
  id: 'shared',
  cap: 6,
  causes: [
    cause('s_a', band: UrgencyBand.selfCare),
    cause('s_b', band: UrgencyBand.selfCare),
    cause('s_c', band: UrgencyBand.selfCare),
  ],
  questions: [
    question('q_gate'),
    question('q_x'),
    question('q_r'),
    question('q_a'),
    question('q_b'),
    question('q_follow', askIf: {'q_gate': 'yes'}),
  ],
  evidence: [
    row({'q_a': 'yes'}, rulesOut: ['s_a']),
    row({'q_b': 'yes'}, rulesOut: ['s_b']),
    row({'q_x': 'yes', 'q_a': 'no'}, rulesOut: ['s_b']),
    row({'q_follow': 'yes'}, rulesOut: ['s_c']),
    row({'q_r': 'yes', 'q_follow': 'yes'}, rulesOut: ['s_c']),
  ],
);

/// Gates more than one level deep (#55). Each cause goes only through a
/// question no answer yet opens, so the engine has to follow the whole chain:
/// - `k_self` goes through `f`, behind `g2`, behind `g1`: two levels.
/// - `k_today`, must-not-miss on another band, goes through `f2`, which
///   waits on two gates at once, `e1` and `e2`, both behind `e0: yes`: a
///   diamond, so `e0` is reached twice on `f2`'s way, with one answer.
/// The causes start on two bands and end on one, so both of rule 5's stops
/// meet the chains; the cap lets the buttons reach the not-covered card only
/// with every answer given at the first try. Rule 6 takes `k_today`'s chain
/// first, though `g1` comes first in the file (#70).
Presentation chainTable() => table(
  id: 'chain',
  cap: 7,
  causes: [
    cause('k_today', band: UrgencyBand.seeDoctorToday, mustNotMiss: true),
    cause('k_self', band: UrgencyBand.selfCare),
  ],
  questions: [
    question('g1'),
    question('g2', askIf: {'g1': 'yes'}),
    question('f', askIf: {'g2': 'yes'}),
    question('e0'),
    question('e1', askIf: {'e0': 'yes'}),
    question('e2', askIf: {'e0': 'yes'}),
    question('f2', askIf: {'e1': 'yes', 'e2': 'yes'}),
  ],
  evidence: [
    row({'f': 'yes'}, rulesOut: ['k_self']),
    row({'f2': 'yes'}, rulesOut: ['k_today']),
  ],
);

/// The case from the review of #61: three causes on one band and service,
/// two of them behind opposite answers to the gate `h`. No set of answers
/// the buttons could give rules out all three, so nothing is asked, and at
/// the cap the not-covered card isn't weighed.
Presentation clashTable() => table(
  id: 'clash',
  cap: 1,
  causes: [
    cause('x_a', band: UrgencyBand.selfCare),
    cause('x_b', band: UrgencyBand.selfCare),
    cause('x_c', band: UrgencyBand.selfCare),
  ],
  questions: [
    question('h'),
    question('q1', askIf: {'h': 'yes'}),
    question('q2', askIf: {'h': 'no'}),
    question('q3'),
  ],
  evidence: [
    row({'q1': 'yes'}, rulesOut: ['x_a']),
    row({'q2': 'yes'}, rulesOut: ['x_b']),
    row({'q3': 'yes'}, rulesOut: ['x_c']),
  ],
);

/// Emergency-band causes beside milder ones (#89). `w_em` goes only through
/// `f`, behind the gate `g`; `w_baby`, for under-5s only, through `q_age`.
/// Both have one service and one likely test, so once answers can no longer
/// rule out both the card is settled, though `q_today` and `q_soon` could
/// still rule out the milder causes. `w_today` is must-not-miss, so rule 6
/// weighs its question beside the way to `w_em`.
Presentation emergencyTable() => table(
  id: 'emergency',
  cap: 5,
  causes: [
    cause(
      'w_em',
      band: UrgencyBand.emergency,
      service: 'etu',
      mustNotMiss: true,
      test: 'Oxygen',
      signs: ['Blue lips'],
    ),
    cause(
      'w_baby',
      band: UrgencyBand.emergency,
      service: 'etu',
      mustNotMiss: true,
      test: 'Oxygen',
      ageBands: {AgeBand.under5},
      signs: ['Floppy'],
    ),
    cause(
      'w_today',
      band: UrgencyBand.seeDoctorToday,
      mustNotMiss: true,
      test: 'Blood count',
      signs: ['Worse'],
    ),
    cause(
      'w_soon',
      band: UrgencyBand.seeDoctorSoon,
      service: 'clinic',
      signs: ['Rash'],
    ),
  ],
  questions: [
    question('s_screen', askFirst: true),
    question('q_today'),
    question('q_soon'),
    question('g'),
    question('f', askIf: {'g': 'yes'}),
    question('q_age', answers: ['young', 'older']),
  ],
  evidence: [
    row({'s_screen': 'yes'}, supports: ['w_em']),
    row({'f': 'no'}, rulesOut: ['w_em']),
    row({'q_age': 'older'}, rulesOut: ['w_baby']),
    row({'q_today': 'no'}, rulesOut: ['w_today']),
    row({'q_soon': 'no'}, rulesOut: ['w_soon']),
  ],
);

/// Emergency-band causes that differ (#89): `y_oxygen` and `y_parasites`
/// are both at the emergency unit, each with its own likely test, and
/// `y_opd` is on the OPD. Must-not-miss and points decide which one leads,
/// and so the card's service and test, so the engine asks as before until
/// the ones left have one service and one test. The walk meets emergency
/// causes left on two services, on one service with two tests, and settled.
Presentation mixedEmergencyTable() => table(
  id: 'mixed',
  cap: 4,
  causes: [
    cause(
      'y_oxygen',
      band: UrgencyBand.emergency,
      service: 'etu',
      mustNotMiss: true,
      test: 'Oxygen',
      signs: ['Blue lips'],
    ),
    cause(
      'y_parasites',
      band: UrgencyBand.emergency,
      service: 'etu',
      mustNotMiss: true,
      test: 'Parasites',
      signs: ['Fits'],
    ),
    cause(
      'y_opd',
      band: UrgencyBand.emergency,
      service: 'opd',
      test: 'Oxygen',
      signs: ['Faint'],
    ),
    cause('y_soon', band: UrgencyBand.seeDoctorSoon, signs: ['Rash']),
  ],
  questions: [
    question('y_q1'),
    question('y_q2'),
    question('y_q3'),
    question('y_q4'),
  ],
  evidence: [
    row({'y_q1': 'no'}, rulesOut: ['y_oxygen']),
    row({'y_q1': 'yes'}, supports: ['y_oxygen']),
    row({'y_q2': 'no'}, rulesOut: ['y_parasites']),
    row({'y_q2': 'yes'}, supports: ['y_parasites']),
    row({'y_q3': 'no'}, rulesOut: ['y_opd']),
    row({'y_q4': 'no'}, rulesOut: ['y_soon']),
  ],
);

/// Causes of one disease under one name (D9, #158). Flu is three causes on
/// three bands, two of them for the youngest and the oldest only; `n_tb`,
/// `n_asthma` and `n_croup` each have a name of their own. So the walk meets
/// three causes of one disease left with nothing else, a second cause of a
/// disease passed over for the next disease, and three names from five
/// causes. With [otherCommonCauses], one disease left is named beside them.
Presentation namesTable({List<String> otherCommonCauses = const []}) => table(
  id: 'names',
  cap: 5,
  showPossibleCauses: true,
  causes: [
    cause('n_flu_mild', name: 'Flu', band: UrgencyBand.selfCare),
    cause(
      'n_flu_risk',
      name: 'Flu',
      band: UrgencyBand.seeDoctorSoon,
      signs: ['Worse'],
    ),
    cause(
      'n_flu_old',
      name: 'Flu',
      band: UrgencyBand.seeDoctorToday,
      ageBands: {AgeBand.under5, AgeBand.age65Plus},
      signs: ['Drowsy'],
    ),
    cause(
      'n_tb',
      band: UrgencyBand.seeDoctorSoon,
      mustNotMiss: true,
      test: 'X-ray',
    ),
    cause('n_asthma', band: UrgencyBand.seeDoctorToday, test: 'Oxygen'),
    cause('n_croup', band: UrgencyBand.seeDoctorSoon),
  ],
  questions: [
    question('n_q_tb'),
    question('n_q_wheeze'),
    question('n_q_noise'),
    question('n_q_risk'),
    question('n_q_fever'),
  ],
  evidence: [
    row({'n_q_tb': 'no'}, rulesOut: ['n_tb']),
    row({'n_q_wheeze': 'no'}, rulesOut: ['n_asthma']),
    row({'n_q_noise': 'no'}, rulesOut: ['n_croup']),
    row({'n_q_risk': 'no'}, rulesOut: ['n_flu_risk']),
    row({'n_q_risk': 'yes'}, supports: ['n_flu_risk']),
    row({'n_q_fever': 'yes'}, supports: ['n_flu_old', 'n_flu_risk']),
  ],
  otherCommonCauses: otherCommonCauses,
);

/// Screening questions and every question their `ask_if` leads back to.
/// Only these may be asked at or past the cap.
Set<String> screeningAndGates(Presentation p) {
  final ids = <String>{};
  void add(Question q) {
    if (!ids.add(q.id)) return;
    for (final gate in q.askIf.keys) {
      if (p.question(gate) case final g?) add(g);
    }
  }

  p.questions.where((q) => q.askFirst).forEach(add);
  return ids;
}

/// The causes that apply to the person and that no row holding in [answers]
/// rules out. Answers to [unsure] questions give no evidence.
List<Differential> causesLeft(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
) {
  bool holds(Map<String, String> pairs) => pairs.entries.every(
    (w) => !unsure.contains(w.key) && answers[w.key] == w.value,
  );
  final ruledOut = {
    for (final r in p.evidence)
      if (holds(r.when)) ...r.rulesOut,
  };
  return [
    for (final d in p.differentials)
      if (d.appliesTo(ageBand, sex) && !ruledOut.contains(d.id)) d,
  ];
}

/// Every cause in [causes] has the same band and service.
bool oneBandAndService(List<Differential> causes) =>
    {for (final d in causes) (d.band, d.service)}.length == 1;

/// Every set of answers that could still be added to [answers]: each
/// question that matters, neither answered nor unsure, left unanswered or
/// given one of its answers. The questions that matter are those in a row
/// that rules a cause out, or only those in [rows] if given, and every
/// question their `ask_if` leads back to.
Iterable<Map<String, String>> stillPossible(
  Presentation p,
  Map<String, String> answers,
  Set<String> unsure, {
  Iterable<Evidence>? rows,
}) sync* {
  final matter = <String>{};
  void add(String id) {
    final q = p.question(id);
    if (q == null || !matter.add(id)) return;
    q.askIf.keys.forEach(add);
  }

  for (final r in rows ?? p.evidence.where((r) => r.rulesOut.isNotEmpty)) {
    r.when.keys.forEach(add);
  }
  final free = [
    for (final q in p.questions)
      if (matter.contains(q.id) &&
          !answers.containsKey(q.id) &&
          !unsure.contains(q.id))
        q,
  ];
  Iterable<Map<String, String>> from(int i, Map<String, String> given) sync* {
    if (i == free.length) {
      yield given;
      return;
    }
    yield* from(i + 1, given);
    for (final a in free[i].answers) {
      yield* from(i + 1, {...given, free[i].id: a.id});
    }
  }

  yield* from(0, answers);
}

/// The questions [given] answers that [answers] doesn't.
Iterable<Question> addedTo(
  Presentation p,
  Map<String, String> answers,
  Map<String, String> given,
) => [
  for (final id in given.keys)
    if (!answers.containsKey(id)) p.question(id)!,
];

/// Whether the buttons could give [given] after [answers]: each question it
/// adds is asked only once its `ask_if` holds, so its gates are answered as
/// it needs, in [answers] or added in turn with their own gates, to any
/// depth. One map holds one answer per question, so two questions needing
/// one gate answered two ways can't both be added.
bool byButtonAfter(
  Presentation p,
  Map<String, String> answers,
  Map<String, String> given,
) => addedTo(
  p,
  answers,
  given,
).every((q) => q.askIf.entries.every((g) => given[g.key] == g.value));

/// Whether answers the buttons could still give ([byButtonAfter]) would
/// leave no cause, so the not-covered card could still follow.
bool couldLeaveNone(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
) => stillPossible(p, answers, unsure).any(
  (given) =>
      causesLeft(p, ageBand, sex, given, unsure).isEmpty &&
      byButtonAfter(p, answers, given),
);

/// Whether answers the buttons could still give would rule out a cause left.
bool couldRuleOutOne(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
) {
  final left = causesLeft(p, ageBand, sex, answers, unsure).length;
  return stillPossible(p, answers, unsure).any(
    (given) =>
        causesLeft(p, ageBand, sex, given, unsure).length < left &&
        byButtonAfter(p, answers, given),
  );
}

/// The ids of the emergency-band causes in [causes] when there are any and
/// all have one service and one likely test: the card's band, service and
/// test then change only if every one of them goes (#89). Empty otherwise.
Set<String> emergencyOnOneCard(List<Differential> causes) {
  final emergency = [
    for (final d in causes)
      if (d.band == UrgencyBand.emergency) d,
  ];
  final cards = {for (final d in emergency) (d.service, d.likelyTest)};
  if (cards.length != 1) return const {};
  return {for (final d in emergency) d.id};
}

/// Whether answers the buttons could still give would rule out every cause
/// in [ids]. Only the rows that rule one of them out, and the gates on the
/// way to their questions, can matter.
bool couldRuleOutAll(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
  Set<String> ids,
) =>
    stillPossible(
      p,
      answers,
      unsure,
      rows: p.evidence.where((r) => r.rulesOut.any(ids.contains)),
    ).any(
      (given) =>
          !causesLeft(
            p,
            ageBand,
            sex,
            given,
            unsure,
          ).any((d) => ids.contains(d.id)) &&
          byButtonAfter(p, answers, given),
    );

/// The questions not in [answers] that [f]'s `ask_if` leads back to, to any
/// depth: the gates the buttons must answer before they can ask [f]. A gate
/// already answered isn't followed further.
Set<String> gatesOnTheWay(
  Presentation p,
  Map<String, String> answers,
  Question f,
) {
  final gates = <String>{};
  void add(Question q) {
    for (final id in q.askIf.keys) {
      if (answers.containsKey(id) || !gates.add(id)) continue;
      if (p.question(id) case final gate?) add(gate);
    }
  }

  add(f);
  return gates;
}

/// The screening questions the buttons could still ask (rule 3): neither
/// answered nor unsure, and each pair of their `ask_if` answered as it needs
/// or, unanswered, a gate whose own `ask_if` could still hold in turn. A gate
/// is followed once per path, so a chain that loops ends.
List<String> screeningLeft(
  Presentation p,
  Map<String, String> answers,
  Set<String> unsure,
) {
  bool reachable(Map<String, String> askIf, Set<String> path) =>
      askIf.entries.every((pair) {
        if (unsure.contains(pair.key)) return false;
        if (answers[pair.key] case final given?) return given == pair.value;
        final gate = p.question(pair.key);
        return gate != null &&
            !path.contains(gate.id) &&
            reachable(gate.askIf, {...path, gate.id});
      });
  return [
    for (final q in p.questions)
      if (q.askFirst &&
          !answers.containsKey(q.id) &&
          !unsure.contains(q.id) &&
          reachable(q.askIf, {q.id}))
        q.id,
  ];
}

/// Rule 6's first tier, from the table (#70): the questions the buttons can
/// ask now that answers they could still give rule out a remaining
/// must-not-miss cause through. Such a question is in a row that rules one
/// out and holds in those answers, or is a gate on the way to a question in
/// it, at any depth. Each row is tried on its own questions and their gates,
/// so the search stays small.
Set<String> mustNotMissTier(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
) {
  final mustNotMiss = {
    for (final d in causesLeft(p, ageBand, sex, answers, unsure))
      if (d.mustNotMiss) d.id,
  };
  final toward = <String>{};
  for (final r in p.evidence.where(
    (r) => r.rulesOut.any(mustNotMiss.contains),
  )) {
    final reachable = stillPossible(p, answers, unsure, rows: [r]).any(
      (given) =>
          r.when.entries.every(
            (w) => !unsure.contains(w.key) && given[w.key] == w.value,
          ) &&
          byButtonAfter(p, answers, given),
    );
    if (!reachable) continue;
    for (final f in addedTo(p, answers, r.when)) {
      toward
        ..add(f.id)
        ..addAll(gatesOnTheWay(p, answers, f));
    }
  }
  return {
    for (final id in toward)
      if (p.question(id) case final q?
          when q.askIf.entries.every((e) => answers[e.key] == e.value))
        id,
  };
}

/// Whether some answers still possible that the buttons could give leave no
/// cause and need an answer to [id]: without it, or without a question it
/// is a gate for, at any depth, a cause would stay.
bool neededToLeaveNone(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
  String id,
) {
  bool leavesOne(Map<String, String> given) =>
      causesLeft(p, ageBand, sex, given, unsure).isNotEmpty;
  for (final given in stillPossible(p, answers, unsure)) {
    if (!given.containsKey(id) || leavesOne(given)) continue;
    if (!byButtonAfter(p, answers, given)) continue;
    if (leavesOne({...given}..remove(id))) return true;
    for (final f in addedTo(p, answers, given)) {
      if (f.id != id &&
          gatesOnTheWay(p, answers, f).contains(id) &&
          leavesOne({...given}..remove(f.id))) {
        return true;
      }
    }
  }
  return false;
}

/// Where one interview ended, and what was said on the way.
typedef Ending = ({
  List<String> log,
  Map<String, String> answers,
  Set<String> unsure,
  int shown,
  EngineStep step,
});

/// Every button-only interview [engine] allows on [p]: at each question the
/// patient taps each answer in turn, or is uncertain. An uncertain answer is
/// left out and the screen counted, as the flow does; uncertain again, the
/// question is unsure. Checks each question asked on the way.
List<Ending> walk(
  DifferentialEngine engine,
  Presentation p, {
  required AgeBand ageBand,
  required Sex sex,
}) {
  final screening = screeningAndGates(p);
  // Each question is asked at most twice, and only screening questions and
  // their gates go past the cap.
  final maxScreens = p.questionCap + 2 * screening.length;
  final endings = <Ending>[];

  void visit(
    Map<String, String> answers,
    Set<String> unsure,
    int shown,
    String? reasking,
    List<String> log,
  ) {
    final s = engine.next(
      EngineInput(
        presentationId: p.id,
        answers: answers,
        ageBand: ageBand,
        sex: sex,
        questionsShown: shown,
        unsure: unsure,
      ),
    );
    final where = '${ageBand.json} ${sex.json} after $log';

    if (reasking != null) {
      // C6: after an uncertain answer, the same question again, unless the
      // re-ask used up the cap.
      final again = s is AskQuestion && s.questionId == reasking;
      final capped = s is EngineOutcome && s.capped;
      expect(again || capped, isTrue, reason: 'no re-ask: $where');
    }

    if (s is! AskQuestion) {
      endings.add((
        log: log,
        answers: answers,
        unsure: unsure,
        shown: shown,
        step: s,
      ));
      return;
    }

    final id = s.questionId;
    final q = p.question(id);
    expect(q, isNotNull, reason: 'unknown question $id: $where');
    expect(shown, lessThan(maxScreens), reason: 'no end in sight: $where');
    checkAsked(p, ageBand, sex, answers, unsure, shown, id, where);

    for (final a in q!.answers) {
      visit(
        {...answers, id: a.id},
        unsure,
        shown + 1,
        null,
        [...log, '$id=${a.id}'],
      );
    }
    if (reasking == id) {
      visit(answers, {...unsure, id}, shown + 1, null, [...log, '$id unsure']);
    } else {
      visit(answers, unsure, shown + 1, id, [...log, '$id uncertain']);
    }
  }

  visit(const {}, const {}, 0, null, const []);
  return endings;
}

/// A question the engine asks must be one the rules allow: unanswered, not
/// unsure, its `ask_if` holding, never a points-only question, and past the
/// cap only a screening question or one of its gates. With every cause left
/// on one band and service, only if some answers that leave no cause need
/// its answer. With emergency-band causes left on one service and one
/// likely test, only while answers could still rule them all out (#89).
/// Once no screening question is left, it is in rule 6's first tier
/// ([mustNotMissTier]) whenever an open question is.
void checkAsked(
  Presentation p,
  AgeBand ageBand,
  Sex sex,
  Map<String, String> answers,
  Set<String> unsure,
  int shown,
  String id,
  String where,
) {
  final q = p.question(id)!;
  expect(answers.containsKey(id), isFalse, reason: 'asked again: $where');
  expect(unsure.contains(id), isFalse, reason: 'unsure asked: $where');
  expect(
    q.askIf.entries.every((e) => answers[e.key] == e.value),
    isTrue,
    reason: 'ask_if of $id: $where',
  );
  if (!screeningAndGates(p).contains(id)) {
    expect(shown, lessThan(p.questionCap), reason: 'past the cap: $where');
    final rulesOut = p.evidence.any(
      (r) => r.when.containsKey(id) && r.rulesOut.isNotEmpty,
    );
    final gates = p.questions.any((f) => f.askIf.containsKey(id));
    expect(rulesOut || gates, isTrue, reason: 'points only: $where');
    final left = causesLeft(p, ageBand, sex, answers, unsure);
    if (oneBandAndService(left)) {
      expect(
        neededToLeaveNone(p, ageBand, sex, answers, unsure, id),
        isTrue,
        reason: 'asked though no way to no cause needs it: $where',
      );
    }
    final emergency = emergencyOnOneCard(left);
    if (emergency.isNotEmpty) {
      expect(
        couldRuleOutAll(p, ageBand, sex, answers, unsure, emergency),
        isTrue,
        reason: 'asked though the emergency card is settled: $where',
      );
    }
  }

  // Rule 6 (#70): once no screening question is left, an open question
  // towards a remaining must-not-miss cause, itself or as a gate on the way,
  // comes before any other.
  if (screeningLeft(p, answers, unsure).isEmpty) {
    final tier = mustNotMissTier(p, ageBand, sex, answers, unsure);
    if (!tier.contains(id)) {
      // On one band and service only a question some way to no cause needs
      // is open (rule 5).
      final shared = oneBandAndService(
        causesLeft(p, ageBand, sex, answers, unsure),
      );
      final passedOver = [
        for (final t in tier)
          if (!shared || neededToLeaveNone(p, ageBand, sex, answers, unsure, t))
            t,
      ];
      expect(
        passedOver,
        isEmpty,
        reason:
            'asked $id before $passedOver, towards a must-not-miss cause: '
            '$where',
      );
    }
  }
}

/// Checks an ending against the table and the not-covered content directly,
/// without the engine: the causes left are those that apply and that no
/// holding row rules out.
void checkEnding(
  Presentation p,
  NotCoveredContent notCovered,
  AgeBand ageBand,
  Sex sex,
  Ending e,
) {
  final where = '${ageBand.json} ${sex.json} after ${e.log}';
  bool holds(Map<String, String> pairs) => pairs.entries.every(
    (w) => !e.unsure.contains(w.key) && e.answers[w.key] == w.value,
  );
  final ruledOut = <String>{};
  final points = <String, int>{};
  for (final r in p.evidence.where((r) => holds(r.when))) {
    ruledOut.addAll(r.rulesOut);
    for (final id in r.supports.toSet()) {
      points[id] = (points[id] ?? 0) + 1;
    }
  }
  final left = [
    for (final d in p.differentials)
      if (d.appliesTo(ageBand, sex) && !ruledOut.contains(d.id)) d,
  ];

  expect(
    screeningLeft(p, e.answers, e.unsure),
    isEmpty,
    reason: 'screening skipped: $where',
  );

  switch (e.step) {
    case NotCovered():
      expect(left, isEmpty, reason: 'not covered with causes left: $where');
    case final EngineOutcome o:
      expect(left, isNotEmpty, reason: where);
      // Answers the buttons could still give would leave no cause, so the
      // not-covered card could still follow.
      final couldStillByButton = couldLeaveNone(
        p,
        ageBand,
        sex,
        e.answers,
        e.unsure,
      );

      // Rule 5: the buttons stop short of no cause only at the cap. On one
      // band and service, the only change left is to no cause, so the cap
      // ends the interview there only if the buttons could still get there.
      // With emergency causes left on one service and one likely test, the
      // only change left to the band, service or test is to rule them all
      // out, so the same holds for that (#89). Otherwise they stop before
      // the cap only once no answer they could still get would rule out a
      // cause.
      final emergency = emergencyOnOneCard(left);
      final couldClearEmergency =
          emergency.isNotEmpty &&
          couldRuleOutAll(p, ageBand, sex, e.answers, e.unsure, emergency);
      if (o.capped) {
        expect(e.shown, greaterThanOrEqualTo(p.questionCap), reason: where);
        if (oneBandAndService(left)) {
          expect(
            couldStillByButton,
            isTrue,
            reason: 'capped with nothing left to change: $where',
          );
        }
        if (emergency.isNotEmpty) {
          expect(
            couldClearEmergency,
            isTrue,
            reason: 'capped with the emergency card settled: $where',
          );
        }
      } else {
        expect(
          couldStillByButton,
          isFalse,
          reason: 'stopped short of none: $where',
        );
        if (emergency.isNotEmpty) {
          expect(
            couldClearEmergency,
            isFalse,
            reason: 'stopped while the emergency causes could still go: $where',
          );
        } else if (!oneBandAndService(left)) {
          expect(
            couldRuleOutOne(p, ageBand, sex, e.answers, e.unsure),
            isFalse,
            reason: 'stopped while a cause could still go: $where',
          );
        }
      }

      // Rule 7. At the cap, when no cause could still be left, the
      // not-covered card is weighed too (#52).
      final weighed = o.capped && couldStillByButton;
      final causesBand = left
          .map((d) => d.band)
          .reduce((a, b) => a.moreUrgent(b));
      final band = weighed
          ? causesBand.moreUrgent(notCovered.band)
          : causesBand;
      expect(o.band, band, reason: 'band: $where');

      // Must-not-miss first, then points, then file order.
      final ranked = left.indexed.toList()
        ..sort((x, y) {
          final (i, a) = x;
          final (j, b) = y;
          if (a.mustNotMiss != b.mustNotMiss) return a.mustNotMiss ? -1 : 1;
          final byPoints = (points[b.id] ?? 0) - (points[a.id] ?? 0);
          return byPoints != 0 ? byPoints : i - j;
        });
      final lead = ranked
          .map((x) => x.$2)
          .firstWhere((d) => d.band == causesBand);
      // Only a not-covered band strictly more urgent brings its service and
      // test.
      final fromNotCovered = band != causesBand;
      expect(
        o.service,
        fromNotCovered ? notCovered.service : lead.service,
        reason: 'service: $where',
      );
      expect(
        o.likelyTest,
        fromNotCovered ? notCovered.likelyTest : lead.likelyTest,
        reason: 'test: $where',
      );

      // Every cause left, must-not-miss ones above all, is still on the card,
      // and the not-covered card when weighed: all their warning signs, once
      // each.
      final signs = {
        for (final d in left) ...d.warningSigns,
        if (weighed) ...notCovered.warningSigns,
      };
      expect(o.warningSigns.toSet(), signs, reason: 'signs: $where');
      expect(o.warningSigns, hasLength(signs.length), reason: where);

      // The possible causes (D9): in that order, the first cause of each
      // name, three at most. None when fewer than two names would show: the
      // names of the causes left and the table's other common causes, which
      // are counted and never returned. None when the not-covered card is
      // weighed.
      final names = <LocalizedText>{};
      final firstOfEachName = [
        for (final (_, d) in ranked)
          if (names.add(d.label)) d.id,
      ];
      final otherNames = p.otherCommonCauses.toSet().difference(names);
      expect(
        o.possibleCauseIds,
        weighed || names.length + otherNames.length < 2
            ? isEmpty
            : firstOfEachName.take(3).toList(),
        reason: 'possible causes: $where',
      );
    case AskQuestion():
      fail('an interview ended on a question: $where');
  }
}

/// Every set of answers extraction could fill at once: each question
/// unanswered or given one of its answers.
Iterable<Map<String, String>> answerSets(Presentation p) sync* {
  Iterable<Map<String, String>> from(int i) sync* {
    if (i == p.questions.length) {
      yield const {};
      return;
    }
    final q = p.questions[i];
    for (final rest in from(i + 1)) {
      yield rest;
      for (final a in q.answers) {
        yield {q.id: a.id, ...rest};
      }
    }
  }

  yield* from(0);
}

void main() {
  final tables = <String, (ContentBundle Function(), String)>{
    'walk table': (() => bundle([walkTable()]), 'walk'),
    'shared table': (() => bundle([sharedTable()]), 'shared'),
    'chain table': (() => bundle([chainTable()]), 'chain'),
    'clash table': (() => bundle([clashTable()]), 'clash'),
    'emergency table': (() => bundle([emergencyTable()]), 'emergency'),
    'mixed emergency table': (() => bundle([mixedEmergencyTable()]), 'mixed'),
    'names table': (() => bundle([namesTable()]), 'names'),
    'names table with other common causes': (
      () => bundle([
        namesTable(otherCommonCauses: ['Allergy', 'Smoke']),
      ]),
      'names',
    ),
    'sample bundle': (sampleContent, 'sample_fever'),
  };

  for (final MapEntry(key: name, value: (content, id)) in tables.entries) {
    group(name, () {
      final p = content().presentation(id)!;
      final notCovered = content().notCovered;

      test('every button-only interview ends, asks again after an uncertain '
          'answer, and gives the card the table calls for', () {
        final engine = TableDifferentialEngine(content());
        for (final ageBand in AgeBand.values) {
          for (final sex in Sex.values) {
            final endings = walk(engine, p, ageBand: ageBand, sex: sex);
            expect(endings, isNotEmpty);
            for (final e in endings) {
              checkEnding(p, notCovered, ageBand, sex, e);
            }
          }
        }
      });

      test('every set of answers filled at once gives a step the rules allow '
          '(C5)', () {
        final engine = TableDifferentialEngine(content());
        const people = [
          (AgeBand.under5, Sex.female),
          (AgeBand.age18To64, Sex.male),
          (AgeBand.age65Plus, Sex.female),
        ];
        for (final (ageBand, sex) in people) {
          for (final answers in answerSets(p)) {
            for (final shown in [0, p.questionCap]) {
              final s = engine.next(
                EngineInput(
                  presentationId: p.id,
                  answers: answers,
                  ageBand: ageBand,
                  sex: sex,
                  questionsShown: shown,
                ),
              );
              final log = ['filled $answers, $shown shown'];
              if (s case AskQuestion(:final questionId)) {
                final where = '${ageBand.json} ${sex.json} $log';
                checkAsked(
                  p,
                  ageBand,
                  sex,
                  answers,
                  const {},
                  shown,
                  questionId,
                  where,
                );
              } else {
                checkEnding(p, notCovered, ageBand, sex, (
                  log: log,
                  answers: answers,
                  unsure: const {},
                  shown: shown,
                  step: s,
                ));
              }
            }
          }
        }
      });

      test('the same answers give the same questions and the same card '
          '(T4)', () {
        List<String> transcript() {
          // A fresh bundle, engine and card builder each time: nothing
          // carries over between runs.
          final bundle = content();
          final engine = TableDifferentialEngine(bundle);
          final cards = ContentCardBuilder(bundle);
          final presentation = bundle.presentation(id)!;
          return [
            for (final ageBand in AgeBand.values)
              for (final sex in Sex.values)
                for (final e in walk(
                  engine,
                  presentation,
                  ageBand: ageBand,
                  sex: sex,
                )) ...[
                  '${ageBand.json} ${sex.json} ${e.log}',
                  describeStep(e.step),
                  ...switch (e.step) {
                    final EngineOutcome o => describeCard(
                      cards.outcome(
                        presentation: presentation,
                        result: o,
                        answers: e.answers,
                      ),
                    ),
                    _ => describeCard(
                      cards.notCovered(
                        presentation: presentation,
                        answers: e.answers,
                      ),
                    ),
                  },
                ],
          ];
        }

        final first = transcript();
        expect(first, isNotEmpty);
        expect(transcript(), first);
      });

      test('the order answers arrive in makes no difference (T4)', () {
        final engine = TableDifferentialEngine(content());
        for (final e in walk(
          engine,
          p,
          ageBand: AgeBand.under5,
          sex: Sex.female,
        )) {
          final reversed = Map.fromEntries(e.answers.entries.toList().reversed);
          final again = engine.next(
            EngineInput(
              presentationId: p.id,
              answers: reversed,
              ageBand: AgeBand.under5,
              sex: Sex.female,
              questionsShown: e.shown,
              unsure: e.unsure,
            ),
          );
          expect(describeStep(again), describeStep(e.step), reason: '${e.log}');
        }
      });
    });
  }

  test('the walk reaches every kind of ending, so the checks above bite', () {
    final p = walkTable();
    final engine = TableDifferentialEngine(bundle([p]));
    final kinds = <String>{};
    final asked = <String>{};
    for (final ageBand in AgeBand.values) {
      for (final sex in Sex.values) {
        for (final e in walk(engine, p, ageBand: ageBand, sex: sex)) {
          asked.addAll(e.log.map((l) => l.split(RegExp('[= ]')).first));
          // Rule 5: the last answer took the interview past one band and
          // service to the not-covered card.
          if (e.step is NotCovered &&
              e.log.isNotEmpty &&
              e.log.last.contains('=')) {
            final last = e.log.last.split('=').first;
            final before = causesLeft(
              p,
              ageBand,
              sex,
              {...e.answers}..remove(last),
              e.unsure,
            );
            if (before.isNotEmpty && oneBandAndService(before)) {
              kinds.add('not covered past one band and service');
            }
          }
          kinds.add(switch (e.step) {
            NotCovered() => 'not covered',
            EngineOutcome(capped: true) => 'capped',
            EngineOutcome(:final possibleCauseIds)
                when possibleCauseIds.length == 3 =>
              'three causes',
            EngineOutcome(:final possibleCauseIds)
                when possibleCauseIds.isEmpty =>
              'one cause',
            _ => 'other',
          });
          // Rule 7 at the cap: whether the not-covered card was weighed, and
          // whether its band won.
          if (e.step case EngineOutcome(capped: true, :final band)) {
            final left = causesLeft(p, ageBand, sex, e.answers, e.unsure);
            final causesBand = left
                .map((d) => d.band)
                .reduce((a, b) => a.moreUrgent(b));
            if (!couldLeaveNone(p, ageBand, sex, e.answers, e.unsure)) {
              kinds.add('capped, no way to no cause');
            } else if (band != causesBand) {
              kinds.add('capped on the not-covered band');
            } else {
              kinds.add('capped, not-covered band no more urgent');
            }
          }
        }
      }
    }
    expect(
      kinds,
      containsAll([
        'not covered',
        'not covered past one band and service',
        'capped',
        'capped, no way to no cause',
        'capped on the not-covered band',
        'capped, not-covered band no more urgent',
        'three causes',
        'one cause',
      ]),
    );
    expect(
      asked,
      containsAll([
        's_breath',
        'q_days',
        'q_rash',
        'q_urine',
        'q_vomit',
        's_vomit_count',
      ]),
    );
    // A question that can only add points is never asked.
    expect(asked, isNot(contains('q_ache')));
  });

  test('on the names table the walk meets one disease left in several causes, '
      'a cause passed over for its name, and one cause named beside an other '
      'common cause, so the checks on possible causes bite (D9)', () {
    Set<String> kindsOf(Presentation p) {
      final engine = TableDifferentialEngine(bundle([p]));
      final kinds = <String>{};
      for (final ageBand in AgeBand.values) {
        for (final e in walk(engine, p, ageBand: ageBand, sex: Sex.female)) {
          final o = e.step;
          if (o is! EngineOutcome) continue;
          final left = causesLeft(p, ageBand, Sex.female, e.answers, e.unsure);
          final names = {for (final d in left) d.label};
          final ids = o.possibleCauseIds;
          if (o.capped && ids.isEmpty && names.length > 1) {
            kinds.add('weighed at the cap, no ids');
          } else if (names.length == 1 && left.length > 1) {
            kinds.add(
              'one disease left in ${left.length} causes: ${ids.length} ids',
            );
          } else if (names.length == 1) {
            kinds.add('one cause left: ${ids.length} ids');
          }
          if (ids.isNotEmpty && names.length < left.length) {
            kinds.add('a cause passed over for its name');
          }
          if (ids.length == 3 && left.length > 3) kinds.add('three of more');
          // Never two ids of one name.
          expect(
            {for (final id in ids) p.differential(id)!.label},
            hasLength(ids.length),
            reason: '${e.log}',
          );
        }
      }
      return kinds;
    }

    expect(
      kindsOf(namesTable()),
      containsAll([
        'one disease left in 2 causes: 0 ids',
        'one disease left in 3 causes: 0 ids',
        'one cause left: 0 ids',
        'a cause passed over for its name',
        'three of more',
      ]),
    );
    final withOthers = kindsOf(
      namesTable(otherCommonCauses: ['Allergy', 'Smoke']),
    );
    expect(
      withOthers,
      containsAll([
        'one disease left in 2 causes: 1 ids',
        'one disease left in 3 causes: 1 ids',
        'one cause left: 1 ids',
        'a cause passed over for its name',
        'three of more',
      ]),
    );
    expect(withOthers.where((kind) => kind.endsWith(': 0 ids')), isEmpty);
  });

  test('on one band and service, the walk follows the gate to the not-covered '
      'card and never asks a question no way there needs', () {
    final p = sharedTable();
    final engine = TableDifferentialEngine(bundle([p]));
    final asked = <String>{};
    var notCovered = false;
    for (final e in walk(
      engine,
      p,
      ageBand: AgeBand.age18To64,
      sex: Sex.female,
    )) {
      asked.addAll(e.log.map((l) => l.split(RegExp('[= ]')).first));
      notCovered |= e.step is NotCovered;
    }
    expect(asked, containsAll(['q_gate', 'q_follow', 'q_a', 'q_b']));
    expect(asked, isNot(contains('q_x')));
    expect(asked, isNot(contains('q_r')));
    expect(notCovered, isTrue);
  });

  test('the walk follows gates two deep, and a question behind two gates on '
      'one shared gate, all the way to the not-covered card (#55)', () {
    final p = chainTable();
    final engine = TableDifferentialEngine(bundle([p]));
    // Nothing on the way to f or f2 is answered yet, so only following the
    // whole chain finds a question to ask: f2's first, towards the
    // must-not-miss k_today (#70).
    expect(asked(step(p)), 'e0');
    final kinds = <String>{};
    final asks = <String>{};
    for (final e in walk(
      engine,
      p,
      ageBand: AgeBand.age18To64,
      sex: Sex.female,
    )) {
      asks.addAll(e.log.map((l) => l.split(RegExp('[= ]')).first));
      if (e.step is NotCovered) kinds.add('not covered');
      if (e.step case EngineOutcome(capped: true)) {
        // A no or unsure anywhere on f2's chain, asked first (#70), keeps
        // k_today for good: the cap weighs the not-covered card only while
        // every chain left is still open.
        kinds.add(
          couldLeaveNone(p, AgeBand.age18To64, Sex.female, e.answers, e.unsure)
              ? 'capped, weighed'
              : 'capped, a chain closed',
        );
      }
    }
    expect(asks, containsAll(['g1', 'g2', 'f', 'e0', 'e1', 'e2', 'f2']));
    expect(
      kinds,
      containsAll(['not covered', 'capped, weighed', 'capped, a chain closed']),
    );
  });

  test('rule 6 asks the gates on the way to a must-not-miss rule-out before '
      'the chain towards a milder cause, and the oracle sees them (#70)', () {
    final p = chainTable();
    const adult = AgeBand.age18To64;
    const woman = Sex.female;
    // The oracle's first tier holds the gates on f2's way as they open, and
    // never the chain towards k_self, which stays open beside them.
    expect(mustNotMissTier(p, adult, woman, const {}, const {}), {'e0'});
    expect(mustNotMissTier(p, adult, woman, const {'e0': 'yes'}, const {}), {
      'e1',
      'e2',
    });
    expect(
      mustNotMissTier(p, adult, woman, const {'e0': 'no'}, const {}),
      isEmpty,
    );
    expect(mustNotMissTier(p, adult, woman, const {}, const {'e0'}), isEmpty);

    // Every answer yes, at the first try: f2's chain, then f's.
    final order = <String>[];
    final answers = <String, String>{};
    for (
      var s = step(p);
      s is AskQuestion;
      s = step(p, answers: answers, shown: order.length)
    ) {
      order.add(s.questionId);
      answers[s.questionId] = 'yes';
    }
    expect(order, ['e0', 'e1', 'e2', 'f2', 'g1', 'g2', 'f']);
    // With f2's way closed, f's chain is all that is left to ask.
    expect(asked(step(p, answers: {'e0': 'no'})), 'g1');
  });

  test('the walk on the emergency table stops once the emergency card is '
      'settled, and asks on once the emergency causes are gone (#89)', () {
    final p = emergencyTable();
    final engine = TableDifferentialEngine(bundle([p]));

    // Every answer yes at the first try, for an adult and an under-5: f
    // keeps w_em, and the card is settled. Neither q_soon nor, for the
    // under-5, q_age is asked: their answers can't change it.
    for (final ageBand in [AgeBand.age18To64, AgeBand.under5]) {
      final order = <String>[];
      final answers = <String, String>{};
      var s = step(p, ageBand: ageBand);
      while (s is AskQuestion) {
        order.add(s.questionId);
        answers[s.questionId] = s.questionId == 'q_age' ? 'young' : 'yes';
        s = step(p, answers: answers, shown: order.length, ageBand: ageBand);
      }
      expect(order, ['s_screen', 'q_today', 'g', 'f'], reason: ageBand.json);
      final o = outcomeOf(s);
      expect(o.band, UrgencyBand.emergency, reason: ageBand.json);
      expect(o.service, 'etu', reason: ageBand.json);
      expect(o.likelyTest?.en, 'Oxygen', reason: ageBand.json);
      expect(o.capped, isFalse, reason: ageBand.json);
    }

    final kinds = <String>{};
    final asks = <String>{};
    for (final ageBand in AgeBand.values) {
      for (final sex in Sex.values) {
        for (final e in walk(engine, p, ageBand: ageBand, sex: sex)) {
          asks.addAll(e.log.map((l) => l.split(RegExp('[= ]')).first));
          final left = causesLeft(p, ageBand, sex, e.answers, e.unsure);
          switch (e.step) {
            case NotCovered():
              kinds.add('not covered');
            case EngineOutcome(band: UrgencyBand.emergency, capped: true):
              kinds.add('capped on the emergency band');
            case EngineOutcome(band: UrgencyBand.emergency):
              if (couldRuleOutOne(p, ageBand, sex, e.answers, e.unsure)) {
                kinds.add('settled, a milder cause could still go');
              }
              if (!left.any((d) => d.id == 'w_em')) {
                kinds.add('settled by the under-5 cause alone');
              }
            case EngineOutcome():
              kinds.add('emergency causes gone, a milder card');
            case AskQuestion():
              break;
          }
        }
      }
    }
    expect(
      kinds,
      containsAll([
        'not covered',
        'capped on the emergency band',
        'settled, a milder cause could still go',
        'settled by the under-5 cause alone',
        'emergency causes gone, a milder card',
      ]),
    );
    expect(
      asks,
      containsAll(['s_screen', 'q_today', 'q_soon', 'g', 'f', 'q_age']),
    );
  });

  test('emergency causes on two services, or on one service with two tests, '
      'ask as before; one service and one test left settles the card '
      '(#89)', () {
    final p = mixedEmergencyTable();
    const adult = AgeBand.age18To64;
    const woman = Sex.female;
    Set<String> card(Map<String, String> answers) =>
        emergencyOnOneCard(causesLeft(p, adult, woman, answers, const {}));

    // y_oxygen and y_parasites can't go, y_opd can: two services.
    const twoServices = {'y_q1': 'yes', 'y_q2': 'yes'};
    expect(card(twoServices), isEmpty);
    expect(asked(step(p, answers: twoServices)), 'y_q3');
    // y_opd gone: one service, two tests, neither can go. Asks as before.
    const twoTests = {...twoServices, 'y_q3': 'no'};
    expect(card(twoTests), isEmpty);
    expect(asked(step(p, answers: twoTests)), 'y_q4');
    // One emergency cause left that can't go: settled, though y_q4 is open.
    for (final (answers, service, likelyTest) in [
      ({'y_q1': 'yes', 'y_q2': 'no', 'y_q3': 'no'}, 'etu', 'Oxygen'),
      ({'y_q1': 'no', 'y_q2': 'yes', 'y_q3': 'no'}, 'etu', 'Parasites'),
      ({'y_q1': 'no', 'y_q2': 'no', 'y_q3': 'yes'}, 'opd', 'Oxygen'),
    ]) {
      expect(card(answers), hasLength(1), reason: '$answers');
      final o = outcomeOf(step(p, answers: answers));
      expect(o.band, UrgencyBand.emergency, reason: '$answers');
      expect(o.service, service, reason: '$answers');
      expect(o.likelyTest?.en, likelyTest, reason: '$answers');
      expect(o.capped, isFalse, reason: '$answers');
    }
  });

  test('the oracle never lets two rows agree on opposite answers to one '
      'gate, so the clash table asks nothing and weighs nothing (#55)', () {
    final clash = clashTable();
    // The same table without the clash: q2 waits on h: yes too.
    final noClash = table(
      id: clash.id,
      cap: clash.questionCap,
      causes: clash.differentials,
      questions: [
        for (final q in clash.questions)
          q.id == 'q2' ? question('q2', askIf: {'h': 'yes'}) : q,
      ],
      evidence: clash.evidence,
    );
    const adult = AgeBand.age18To64;
    const woman = Sex.female;
    for (final (p, reachable) in [(clash, false), (noClash, true)]) {
      expect(couldLeaveNone(p, adult, woman, const {}, const {}), reachable);
      for (final id in ['h', 'q3']) {
        expect(
          neededToLeaveNone(p, adult, woman, const {}, const {}, id),
          reachable,
          reason: id,
        );
      }
    }
    // So with the clash, the cap leaves the card on the causes' own band.
    for (final shown in [0, clash.questionCap]) {
      final o = outcomeOf(step(clash, shown: shown));
      expect(o.band, UrgencyBand.selfCare);
      expect(en(o.warningSigns), ['Sign x_a', 'Sign x_b', 'Sign x_c']);
    }
    expect(asked(step(noClash)), 'h');
  });
}
