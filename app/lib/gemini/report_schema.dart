import 'report_values.dart';

/// The response schema of a report request, sent as `responseJsonSchema`
/// (structured output, as C5 does it for extraction): whether the image
/// could be read, a number and a unit for each test the app knows, and the
/// dengue NS1 result. A new map on every call, so a caller can't change it
/// for the next.
///
/// **It has no string field but enums.** A reply that follows it can hold
/// true or false, numbers, and words from the fixed lists here, and nothing
/// else: no name, date, hospital, report number or note has anywhere to go,
/// whatever is inside the patient's frame. `parseReportReading` rejects a
/// reply that holds anything more.
///
/// A test that is not on the report is left out: its key is not in
/// `required`. Each unit list ends with `other`, so that a unit the app does
/// not know can be answered as such and not as the nearest listed one; plain
/// Dart then refuses that result (`standardValue`).
///
/// It uses the JSON Schema keywords the other two schemas use (`type`,
/// `properties`, `enum`, `required`, `description`,
/// `additionalProperties`), and one type they do not: `number`.
///
/// **Not measured.** The first measurement of the reading (8 Dec 2026, #164;
/// the coordinating session's calls) used a free-text unit and no `readable`
/// or NS1 field. No call has been made with this schema. Measure it with the
/// probe in `test/gemini/` before the photo is turned on.
Map<String, Object?> reportResponseSchema() => {
  'type': 'object',
  'properties': {
    'readable': {
      'type': 'boolean',
      'description':
          'False when the image is not a blood test report or no result on '
          'it can be read with confidence.',
    },
    for (final test in ReportTest.values)
      test.json: {
        'type': 'object',
        'description':
            'Leave out when the test is not on the report or its result '
            'cannot be read with confidence.',
        'properties': {
          'value': {
            'type': 'number',
            'description': 'The result as printed, not converted.',
          },
          'unit': {
            'type': 'string',
            'description': 'The unit printed beside the result.',
            'enum': [
              for (final unit in test.units) unit.json,
              ReportUnit.other.json,
            ],
          },
        },
        'required': ['value', 'unit'],
        'additionalProperties': false,
      },
    DengueNs1.test: {
      'type': 'string',
      'description': 'The dengue NS1 antigen result, or absent.',
      'enum': [
        for (final result in DengueNs1.values) result.json,
        DengueNs1.absent,
      ],
    },
  },
  'required': ['readable', DengueNs1.test],
  'additionalProperties': false,
};
