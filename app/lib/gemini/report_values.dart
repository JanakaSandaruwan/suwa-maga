/// Blood test results as the app holds them: one standard number and unit
/// for each test, whatever unit the report printed (#164).
///
/// Plain Dart, with no model, network, clock or randomness: the same number
/// and unit always give the same result.
///
/// Nothing here is wired in: no screen, flow or provider uses it. #163 does
/// that.
library;

/// A unit a Sri Lankan report prints beside a result, and the units the app
/// keeps results in.
///
/// [json] is the value Gemini answers with (`report_schema.dart`); [symbol]
/// is how the unit is written for a person, and in a table request.
enum ReportUnit {
  /// Cells per cubic millimetre: `/cumm`, `/cu.mm`, `/mm3`.
  perCubicMillimetre('per_cumm', '/cumm'),

  /// Cells per microlitre, the same amount as a cubic millimetre.
  perMicrolitre('per_microlitre', '/uL'),

  /// Thousands of cells per microlitre: `x10^3/uL`, `K/uL`.
  thousandPerMicrolitre('thousand_per_microlitre', 'x10^3/uL'),

  /// Thousand millions of cells per litre, the same number as thousands per
  /// microlitre. The standard unit of both counts.
  billionPerLitre('ten_to_9_per_litre', 'x10^9/L'),

  /// Lakhs (hundred thousands) of cells per cubic millimetre. Platelets only.
  lakhPerCubicMillimetre('lakh_per_cumm', 'lakh/cumm'),

  /// Percent. The standard unit of packed cell volume.
  percent('percent', '%'),

  /// A fraction of one, printed as `L/L`: 0.46 is 46 percent.
  fraction('fraction', 'L/L'),

  /// Grams per decilitre. The standard unit of haemoglobin.
  gramPerDecilitre('g_per_dl', 'g/dL'),

  /// Grams per litre.
  gramPerLitre('g_per_l', 'g/L'),

  /// Any unit not listed for the test, or no unit printed beside the result.
  /// Gemini has to be able to say so, or the fixed list would make it choose
  /// a unit that is not on the report. A result with this unit is never
  /// used: see [standardValue].
  other('other', 'other');

  const ReportUnit(this.json, this.symbol);

  final String json;
  final String symbol;
}

/// A test the app reads from a report, with the unit its result is kept in,
/// the units a report may print it in, and the bounds a result must be
/// within.
///
/// **The bounds are not clinical limits.** [least] and [most] are an agent's
/// choice of what a living body can have, in the standard unit, set wide on
/// purpose (#164, 8 Dec 2026). The platelet count's [most] and its limit on
/// a number printed in lakhs ([mostAsRead]) are the orchestrator's, decided
/// on the review of #181 (9 Dec 2026). No clinician chose or read any of
/// them. They say nothing about what is normal, low or high, and nothing in
/// the app may use them for that. They exist for one job: a number read with
/// the wrong unit is usually wrong by a factor of a hundred or a thousand,
/// which puts it outside what any body has, and then it is refused and not
/// used. A refused result is only left out, and the patient is asked for it.
///
/// **What still passes.** A bound catches a wrong unit only when the wrong
/// reading falls outside it. These fall inside, and nothing in this file can
/// catch them:
///
/// - *A count per cell against a count in thousands.* A platelet number from
///   1000 to 2000 is inside the bounds as `/cumm` or `/uL` and as `x10^3/uL`
///   or `x10^9/L`: 1500 `/cumm` is 1.5, and the same number read with
///   `x10^3/uL` is 1500, a thousand times more. For white cells the same
///   holds from 100 to 1000.
/// - *Platelets in lakhs against a count in thousands.* A number from 1 to
///   10 is inside the bounds both ways. 1.5 lakh read with `x10^3/uL` is
///   1.5, a hundred times too low. A count of 5 `x10^3/uL` read with lakh is
///   500, a hundred times too high: that one hides a very low count.
/// - *Haemoglobin from 25 to 26:* inside the bounds as `g/dL` and as `g/L`.
/// - *A number filed under the wrong test.* 14.8, a haemoglobin, is inside
///   the bounds as a packed cell volume in percent; 46.2 `g/L` is a
///   haemoglobin of 4.62 `g/dL`; 245, a platelet count, is inside them as a
///   white cell count; and the two counts can change places.
/// - *A digit read wrong* that leaves the number inside the bounds: 32 for
///   92.
///
/// So the patient has to see each value before it is used (C7), which is
/// #163's: that confirm screen is the guard for everything in the list, and
/// the only one. Each [ReportValue] keeps the number and unit as read from
/// the paper beside the value the app will use, so the screen can show the
/// first for the patient to compare with the paper.
enum ReportTest {
  /// Kept in [ReportUnit.billionPerLitre]. With a lower bound of 1, a count
  /// printed per cubic millimetre is refused under 1000. A number printed in
  /// lakhs is refused over 10: without that limit a count of 45 thousand,
  /// written as 45 and read with lakh, would be used as 4500.
  plateletCount(
    'platelet_count',
    standardUnit: ReportUnit.billionPerLitre,
    inOneStandard: {
      ReportUnit.perCubicMillimetre: 1000,
      ReportUnit.perMicrolitre: 1000,
      ReportUnit.thousandPerMicrolitre: 1,
      ReportUnit.billionPerLitre: 1,
      ReportUnit.lakhPerCubicMillimetre: 0.01,
    },
    least: 1,
    most: 2000,
    mostAsRead: {ReportUnit.lakhPerCubicMillimetre: 10},
  ),

  /// Kept in [ReportUnit.billionPerLitre]. With a lower bound of 0.1, a
  /// count printed per cubic millimetre is refused under 100.
  whiteCellCount(
    'white_cell_count',
    standardUnit: ReportUnit.billionPerLitre,
    inOneStandard: {
      ReportUnit.perCubicMillimetre: 1000,
      ReportUnit.perMicrolitre: 1000,
      ReportUnit.thousandPerMicrolitre: 1,
      ReportUnit.billionPerLitre: 1,
    },
    least: 0.1,
    most: 1000,
  ),

  /// Packed cell volume, also printed as haematocrit (PCV, HCT). Kept in
  /// [ReportUnit.percent].
  packedCellVolume(
    'packed_cell_volume',
    standardUnit: ReportUnit.percent,
    inOneStandard: {ReportUnit.percent: 1, ReportUnit.fraction: 0.01},
    least: 5,
    most: 80,
  ),

  /// Kept in [ReportUnit.gramPerDecilitre]. The lower bound is where it is
  /// for the unit slip: a result in grams per decilitre read as grams per
  /// litre comes out ten times too small, and for any result under 25 g/dL
  /// that lands under 2.5 and is refused. A true result under 2.5 g/dL is
  /// refused with it, and the patient is asked.
  haemoglobin(
    'haemoglobin',
    standardUnit: ReportUnit.gramPerDecilitre,
    inOneStandard: {
      ReportUnit.gramPerDecilitre: 1,
      ReportUnit.gramPerLitre: 10,
    },
    least: 2.5,
    most: 26,
  );

  const ReportTest(
    this.json, {
    required this.standardUnit,
    required this.inOneStandard,
    required this.least,
    required this.most,
    this.mostAsRead = const {},
  });

  /// The test's key in Gemini's reply and its name in a table request.
  final String json;

  /// The unit every result of this test is kept in.
  final ReportUnit standardUnit;

  /// The units a report may print this test in, each with how many of it
  /// make one of [standardUnit]: 1000 per cubic millimetre are 1 x10^9/L.
  final Map<ReportUnit, double> inOneStandard;

  /// The bounds, both included, in [standardUnit]. Not clinical limits: see
  /// the enum's comment.
  final double least;
  final double most;

  /// For a unit that has one, the most a result may be as it is read in
  /// that unit, before any conversion, the limit included. A second bound
  /// for a unit whose numbers are small, where [most] alone leaves too much
  /// room. Not a clinical limit either.
  final Map<ReportUnit, double> mostAsRead;

  /// The units a report may print this test in.
  Iterable<ReportUnit> get units => inOneStandard.keys;
}

/// The result of the dengue NS1 antigen test, the one yes or no test the app
/// reads. A report that does not have the test, or has it with a result
/// that is neither (equivocal, borderline, invalid), is no value at all:
/// null wherever this type is used.
enum DengueNs1 {
  positive('positive'),
  negative('negative');

  const DengueNs1(this.json);

  /// The result's value in Gemini's reply and in a table request.
  final String json;

  /// The test's key in Gemini's reply and its name in a table request.
  static const test = 'dengue_ns1';

  /// What Gemini answers when the test is not on the report, when it cannot
  /// read the result, or when the result is neither positive nor negative.
  static const absent = 'absent';
}

/// Why a result was not used.
enum ReportRefusal {
  /// The unit is [ReportUnit.other], or not one this test is printed in.
  unitNotKnown,

  /// Not a number that can be counted with: infinite, or not a number.
  notANumber,

  /// Outside [ReportTest.least] to [ReportTest.most] once converted, or over
  /// the test's limit for the unit it was read in ([ReportTest.mostAsRead]):
  /// no body has that much or that little, so the number or its unit was
  /// read wrong.
  outOfBounds,
}

/// A result [standardValue] refused. The caller asks the patient for that
/// test instead; nothing is guessed or corrected.
class ReportValueRefused implements Exception {
  const ReportValueRefused(this.test, this.reason);

  final ReportTest test;
  final ReportRefusal reason;

  @override
  String toString() => 'ReportValueRefused(${test.json}: ${reason.name})';
}

/// One result in its test's standard unit, inside the test's bounds, with
/// the number and unit it was read or typed as kept beside it.
///
/// [standardValue] is the only thing that makes one: there is no public
/// constructor, so a number that was not converted and checked cannot be
/// handed on, to a table request or anywhere else.
///
/// It holds two pairs, for two jobs:
/// - [number] and [unit], the standard value: what the app uses, and all
///   that a table request sends;
/// - [numberAsRead] and [unitAsRead], what is on the paper: for the confirm
///   screen (C7), so the patient can compare it with the paper. Never sent.
final class ReportValue {
  ReportValue._(
    this.test,
    this.number, {
    required this.numberAsRead,
    required this.unitAsRead,
  });

  final ReportTest test;

  /// The result in [unit], to at most three decimal places.
  final double number;

  /// The test's standard unit, always.
  ReportUnit get unit => test.standardUnit;

  /// The number as it was read from the paper, or as the patient typed it,
  /// before any conversion: 92000 for a paper that says "92,000 /cumm", where
  /// [number] is 92.
  ///
  /// A number, not the paper's own characters: a comma that groups digits is
  /// gone, and so is a zero after the last decimal ("14.80" is 14.8).
  ///
  /// For the confirm screen only. `RequestBuilder.buildTable` sends [written]
  /// and [unit], and nothing reads this to send it.
  final num numberAsRead;

  /// The unit read beside [numberAsRead], or the one the patient chose when
  /// typing it: one of [ReportTest.units], never [ReportUnit.other]. For the
  /// confirm screen only, like [numberAsRead].
  final ReportUnit unitAsRead;

  /// [number] as it is written, in a table request and by the probe: a whole
  /// number without its `.0`.
  num get written => _written(number);

  /// [numberAsRead] as it is written, for the confirm screen: a whole number
  /// without its `.0`.
  num get writtenAsRead => _written(numberAsRead);

  @override
  String toString() =>
      '${test.json} $written ${unit.symbol} '
      '(as read: $writtenAsRead ${unitAsRead.symbol})';

  static num _written(num number) =>
      number == number.truncateToDouble() ? number.toInt() : number;
}

/// [number] of [test], printed or typed with [unit], as one [ReportValue] in
/// the test's standard unit.
///
/// The number is divided by how many of [unit] make one standard unit
/// ([ReportTest.inOneStandard]), checked against the bounds, and then
/// rounded to three decimal places. The rounding takes off what binary
/// arithmetic adds (0.57 times 100 is 56.99999999999999), not anything a
/// report prints: no report gives these tests to more places. The bounds
/// are checked before the rounding, so a number just outside one is not
/// rounded onto it: 0.9996 is refused as a platelet count, not used as 1.
///
/// Throws [ReportValueRefused], and never returns a guess, when:
/// - [unit] is [ReportUnit.other] or not a unit of this test;
/// - [number] is infinite or not a number;
/// - [number] is over the test's limit for that unit
///   ([ReportTest.mostAsRead]): 45 lakh is not a platelet count;
/// - the converted number is outside the test's bounds. 92000 per cubic
///   millimetre and 68 thousand per microlitre are platelet counts, 92 and 68
///   in the standard unit; 68 per cubic millimetre is 0.068, which no body
///   has, so the unit or the number was read wrong and it is refused.
///
/// The value keeps [number] and [unit] as they were given
/// ([ReportValue.numberAsRead], [ReportValue.unitAsRead]).
///
/// The same function takes a number the patient typed, with the unit they
/// chose: a typed value goes through the same bounds as a read one, and
/// keeps what was typed the same way.
ReportValue standardValue(ReportTest test, num number, ReportUnit unit) {
  final inOne = test.inOneStandard[unit];
  if (inOne == null) {
    throw ReportValueRefused(test, ReportRefusal.unitNotKnown);
  }
  if (!number.isFinite) {
    throw ReportValueRefused(test, ReportRefusal.notANumber);
  }
  final mostAsRead = test.mostAsRead[unit];
  if (mostAsRead != null && number > mostAsRead) {
    throw ReportValueRefused(test, ReportRefusal.outOfBounds);
  }
  final converted = number / inOne;
  if (!converted.isFinite || converted < test.least || converted > test.most) {
    throw ReportValueRefused(test, ReportRefusal.outOfBounds);
  }
  return ReportValue._(
    test,
    (converted * 1000).roundToDouble() / 1000,
    numberAsRead: number,
    unitAsRead: unit,
  );
}

/// What a report gave: the results that can be used, the dengue NS1 result
/// if it has one, and the tests whose result was refused.
///
/// This is what a report reader returns and what a table request carries
/// (`TableRequest.testValues`). It can say a test, a number, a unit and a
/// yes or no, and nothing else: it has no text of its own, so no name, date,
/// hospital or report number can be put in it.
final class ReportValues {
  /// [values] holds at most one result for a test, and no test that is also
  /// in [refused]; otherwise this throws [ArgumentError].
  ReportValues({
    Iterable<ReportValue> values = const [],
    this.ns1,
    Map<ReportTest, ReportRefusal> refused = const {},
  }) : values = List.unmodifiable(
         values.toList()..sort((a, b) => a.test.index - b.test.index),
       ),
       refused = Map.unmodifiable(refused) {
    final tests = <ReportTest>{};
    for (final value in this.values) {
      if (!tests.add(value.test) || this.refused.containsKey(value.test)) {
        throw ArgumentError.value(
          value.test.json,
          'values',
          'A test has two results, or a result and a refusal',
        );
      }
    }
  }

  /// The usable results, in the order of [ReportTest], one for a test at
  /// most.
  final List<ReportValue> values;

  /// The dengue NS1 result, or null when the report does not have the test.
  final DengueNs1? ns1;

  /// The tests that were on the report with a result that was not used, and
  /// why. The caller asks the patient for these.
  final Map<ReportTest, ReportRefusal> refused;

  /// The usable result of [test], or null.
  ReportValue? of(ReportTest test) {
    for (final value in values) {
      if (value.test == test) return value;
    }
    return null;
  }

  /// Whether there is nothing to use: no result and no NS1 result.
  bool get isEmpty => values.isEmpty && ns1 == null;
}
