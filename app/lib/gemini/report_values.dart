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
/// purpose (#164, 8 Dec 2026). No clinician chose or read them. They say
/// nothing about what is normal, low or high, and nothing in the app may use
/// them for that. They exist for one job: a number read with the wrong unit
/// is usually wrong by a factor of a hundred or a thousand, which puts it
/// outside what any body has, and then it is refused and not used.
///
/// What they do not catch: a wrong unit that leaves the number inside the
/// bounds. A platelet count printed as 1.5 lakh and read as 1.5 thousand per
/// microlitre is inside them, a hundred times too low. So the patient has to
/// see each value and its unit before it is used (C7), which is #163's.
enum ReportTest {
  /// Kept in [ReportUnit.billionPerLitre]. With a lower bound of 1, a count
  /// printed per cubic millimetre is refused under 1000.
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
    most: 5000,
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

  /// The units a report may print this test in.
  Iterable<ReportUnit> get units => inOneStandard.keys;
}

/// The result of the dengue NS1 antigen test, the one yes or no test the app
/// reads. A report that does not have the test is no value at all: null
/// wherever this type is used.
enum DengueNs1 {
  positive('positive'),
  negative('negative');

  const DengueNs1(this.json);

  /// The result's value in Gemini's reply and in a table request.
  final String json;

  /// The test's key in Gemini's reply and its name in a table request.
  static const test = 'dengue_ns1';

  /// What Gemini answers when the test is not on the report.
  static const absent = 'absent';
}

/// Why a result was not used.
enum ReportRefusal {
  /// The unit is [ReportUnit.other], or not one this test is printed in.
  unitNotKnown,

  /// Not a number that can be counted with: infinite, or not a number.
  notANumber,

  /// Outside [ReportTest.least] to [ReportTest.most] once converted: no body
  /// has that much or that little, so the number or its unit was read wrong.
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

/// One result in its test's standard unit, inside the test's bounds.
///
/// [standardValue] is the only thing that makes one: there is no public
/// constructor, so a number that was not converted and checked cannot be
/// handed on, to a table request or anywhere else.
final class ReportValue {
  ReportValue._(this.test, this.number);

  final ReportTest test;

  /// The result in [unit], to at most three decimal places.
  final double number;

  /// The test's standard unit, always.
  ReportUnit get unit => test.standardUnit;

  /// [number] as it is written, in a table request and by the probe: a whole
  /// number without its `.0`.
  num get written =>
      number == number.truncateToDouble() ? number.toInt() : number;

  @override
  String toString() => '${test.json} $written ${unit.symbol}';
}

/// [number] of [test], printed or typed with [unit], as one [ReportValue] in
/// the test's standard unit.
///
/// The number is divided by how many of [unit] make one standard unit
/// ([ReportTest.inOneStandard]) and rounded to three decimal places. The
/// rounding takes off what binary arithmetic adds (0.57 times 100 is
/// 56.99999999999999), not anything a report prints: no report gives these
/// tests to more places.
///
/// Throws [ReportValueRefused], and never returns a guess, when:
/// - [unit] is [ReportUnit.other] or not a unit of this test;
/// - [number] is infinite or not a number;
/// - the converted number is outside the test's bounds. 92000 per cubic
///   millimetre and 68 thousand per microlitre are platelet counts, 92 and 68
///   in the standard unit; 68 per cubic millimetre is 0.068, which no body
///   has, so the unit or the number was read wrong and it is refused.
///
/// The same function takes a number the patient typed, with the unit they
/// chose: a typed value goes through the same bounds as a read one.
ReportValue standardValue(ReportTest test, num number, ReportUnit unit) {
  final inOne = test.inOneStandard[unit];
  if (inOne == null) {
    throw ReportValueRefused(test, ReportRefusal.unitNotKnown);
  }
  if (!number.isFinite) {
    throw ReportValueRefused(test, ReportRefusal.notANumber);
  }
  final standard = ((number / inOne) * 1000).roundToDouble() / 1000;
  if (!standard.isFinite || standard < test.least || standard > test.most) {
    throw ReportValueRefused(test, ReportRefusal.outOfBounds);
  }
  return ReportValue._(test, standard);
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
