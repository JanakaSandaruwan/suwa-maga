import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../gemini/report_values.dart';
import '../../l10n/gen/app_localizations.dart';
import '../assessment/assessment_layout.dart';
import 'report_step.dart';

/// The name of [test] as the values screen shows it: app text, with the
/// short form a report prints.
String reportTestName(AppLocalizations l10n, ReportTest test) => switch (test) {
  ReportTest.plateletCount => l10n.report_test_platelet_count,
  ReportTest.whiteCellCount => l10n.report_test_white_cell_count,
  ReportTest.packedCellVolume => l10n.report_test_packed_cell_volume,
  ReportTest.haemoglobin => l10n.report_test_haemoglobin,
};

/// The values screen (#163): every test result the check would use, for the
/// patient to hold against the paper before any of it counts (C7).
///
/// It opens with what was read from the photo, or empty when the patient
/// types the values, and the same rules hold either way:
///
/// - **Each value is shown twice:** as it is on the paper, the number and
///   unit read or typed, and as the app will use it, in the test's standard
///   unit. A number read with the wrong unit shows here as a value a
///   hundred or a thousand times off, and nowhere else: nothing after this
///   screen can catch it.
/// - **Each can be changed or removed,** and one can be added: a test from
///   the fixed list, a number, and a unit from the test's own fixed list.
///   There is no free text: the number box takes digits and one decimal
///   point, and everything else is a button.
/// - **Every value is made by `standardValue`,** read or typed. One it
///   refuses is said so in plain words and is not put in the list.
/// - **A test the reader refused** is named as not read, so the patient
///   knows to look for it on the paper.
/// - **The dengue NS1 result** is positive, negative, or not on the report.
/// - **Nothing is used until "Use these values".** "Go on without a report"
///   uses none.
///
/// Nothing here opens over the app bar: no dialog and no menu, so the 1990
/// button stays in reach the whole time (E1). The list lasts as long as the
/// screen; nothing is stored (X3).
class ReportValuesView extends StatefulWidget {
  const ReportValuesView({super.key, required this.step});

  final ReportCheck step;

  @override
  State<ReportValuesView> createState() => _ReportValuesViewState();
}

class _ReportValuesViewState extends State<ReportValuesView> {
  /// The values on the screen, one for a test at most.
  final Map<ReportTest, ReportValue> _values = {};

  /// The tests the reader refused, and why, until the patient gives a value
  /// for one. Handed back with "Use these values", so that the screen names
  /// them again when the patient comes back to it.
  final Map<ReportTest, ReportRefusal> _notRead = {};
  DengueNs1? _ns1;

  /// Whether the boxes for one value are open; then [_changing] is the value
  /// being changed, or null for a new one.
  bool _editing = false;
  ReportTest? _changing;
  ReportTest? _test;
  ReportUnit? _unit;
  final _number = TextEditingController();

  /// Whether the value last saved was refused. Cleared by any change to it.
  bool _refused = false;

  @override
  void initState() {
    super.initState();
    final values = widget.step.values;
    if (values != null) {
      for (final value in values.values) {
        _values[value.test] = value;
      }
      _notRead.addAll(values.refused);
      _ns1 = values.ns1;
    }
    // Typing, or a photo that gave nothing: the boxes are open already.
    _editing = _values.isEmpty && _ns1 == null;
    _number.addListener(_typed);
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _typed() => setState(() => _refused = false);

  /// The tests a value can still be given for: those with none on the
  /// screen, and the one being changed.
  List<ReportTest> get _free => [
    for (final test in ReportTest.values)
      if (test == _changing || !_values.containsKey(test)) test,
  ];

  /// The number in the box, or null while it is not one.
  double? get _typedNumber => double.tryParse(_number.text);

  void _open(ReportTest? changing) {
    final value = changing == null ? null : _values[changing];
    setState(() {
      _editing = true;
      _changing = changing;
      _test = changing;
      _unit = value?.unitAsRead;
      _refused = false;
    });
    // After the state: the listener would clear nothing that matters, and
    // the box shows the number as it was read.
    _number.text = value == null ? '' : '${value.writtenAsRead}';
  }

  void _close() {
    setState(() {
      _editing = false;
      _changing = null;
      _test = null;
      _unit = null;
      _refused = false;
    });
    _number.clear();
  }

  void _chooseTest(ReportTest test) => setState(() {
    _test = test;
    // A unit of another test is not a unit of this one.
    if (!test.units.contains(_unit)) _unit = null;
    _refused = false;
  });

  void _save() {
    final test = _test, unit = _unit, number = _typedNumber;
    if (test == null || unit == null || number == null) return;
    final ReportValue value;
    try {
      value = standardValue(test, number, unit);
    } on ReportValueRefused {
      // Said in plain words, and not used: the boxes stay open.
      setState(() => _refused = true);
      return;
    }
    final changing = _changing;
    if (changing != null && changing != test) _values.remove(changing);
    _values[test] = value;
    _notRead.remove(test);
    _close();
  }

  /// Whether a value is open and not yet saved: one being changed, or a
  /// new one with a test chosen or a number typed. The boxes that open by
  /// themselves on an empty screen do not count while they are untouched.
  bool get _halfTyped => _editing && (_test != null || _number.text.isNotEmpty);

  /// Whether there is nothing on the screen to use.
  bool get _nothing => _values.isEmpty && _ns1 == null;

  void _use() {
    if (_halfTyped || _nothing) return;
    widget.step.onUse(
      context,
      ReportValues(values: _values.values, ns1: _ns1, refused: _notRead),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final step = widget.step;
    final onBack = step.onBack;
    void back() => onBack?.call(context);
    final shown = [for (final test in ReportTest.values) ?_values[test]];
    final notRead = [
      for (final test in ReportTest.values)
        if (_notRead.containsKey(test)) reportTestName(l10n, test),
    ];
    return BackHandler(
      onBack: onBack == null ? null : back,
      child: AppShell(
        body: AssessmentBody(
          top: [
            if (onBack != null && needsBackLink(context))
              BackLink(onPressed: back),
            Text(
              // The way the patient came in, also after Back to this screen.
              step.fromPhoto
                  ? l10n.report_values_title
                  : l10n.report_values_type_title,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (step.notRead) NoticeBox(text: l10n.report_values_not_read),
            Text(l10n.report_values_note),
            if (notRead.isNotEmpty)
              NoticeBox(text: l10n.report_values_refused(notRead.join(', '))),
            if (shown.isEmpty && !_editing)
              Text(
                l10n.report_values_none,
                style: const TextStyle(color: AppColors.muted),
              ),
            for (final value in shown)
              if (_editing && _changing == value.test)
                _editor(l10n)
              else
                _ValueCard(
                  value: value,
                  // One value at a time: the others wait while one is open.
                  onChange: _editing ? null : () => _open(value.test),
                  onRemove: _editing
                      ? null
                      : () => setState(() => _values.remove(value.test)),
                ),
            if (_editing && _changing == null) _editor(l10n),
            if (!_editing && _free.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _open(null),
                icon: const Icon(Icons.add),
                label: Text(l10n.report_values_add),
              ),
            // Buttons whose words wrap, as for the tests: a chip's label is
            // one line that fades, and in Tamil at large text it cut "not"
            // off "Not on the report".
            _Card(
              children: [
                _Label(l10n.report_values_ns1),
                for (final (ns1, words) in [
                  (DengueNs1.positive, l10n.report_values_ns1_positive),
                  (DengueNs1.negative, l10n.report_values_ns1_negative),
                  (null, l10n.report_values_ns1_absent),
                ])
                  ChoiceButton(
                    label: words,
                    selected: ns1 == _ns1,
                    onPressed: () => setState(() => _ns1 = ns1),
                  ),
              ],
            ),
          ],
          bottom: [
            FilledButton(
              // Not while a value is half typed, which would be left out
              // unseen, and not with nothing to use: then the other button
              // is the way on.
              onPressed: _halfTyped || _nothing ? null : _use,
              child: Text(l10n.report_values_use),
            ),
            OutlinedButton(
              onPressed: () => step.onSkip(context),
              child: Text(l10n.report_values_skip),
            ),
          ],
        ),
      ),
    );
  }

  /// The boxes for one value: the test, the number and the unit.
  Widget _editor(AppLocalizations l10n) {
    final test = _test;
    return _Card(
      children: [
        _Label(l10n.report_values_test),
        for (final free in _free)
          ChoiceButton(
            label: reportTestName(l10n, free),
            selected: free == test,
            onPressed: () => _chooseTest(free),
          ),
        _Label(l10n.report_values_number),
        TextField(
          controller: _number,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: const [_NumberOnly()],
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        if (test != null)
          _Choices<ReportUnit>(
            label: l10n.report_values_unit,
            chosen: _unit,
            choices: {for (final unit in test.units) unit: unit.symbol},
            onChosen: (unit) => setState(() {
              _unit = unit;
              _refused = false;
            }),
          ),
        if (_refused) NoticeBox(text: l10n.report_values_bad),
        FilledButton(
          onPressed: test == null || _unit == null || _typedNumber == null
              ? null
              : _save,
          child: Text(l10n.report_values_save),
        ),
        // With nothing on the screen there is nothing to go back to: the
        // boxes stay open, and "Go on without a report" is below.
        if (_values.isNotEmpty || _ns1 != null || _changing != null)
          OutlinedButton(
            onPressed: _close,
            child: Text(l10n.assessment_cancel),
          ),
      ],
    );
  }
}

/// A number as a report prints one: up to seven digits, and up to three
/// more after one decimal point. Anything else typed or pasted is not taken,
/// so the box cannot hold a word, a name or a sign.
class _NumberOnly extends TextInputFormatter {
  const _NumberOnly();

  static final _shape = RegExp(r'^\d{0,7}(\.\d{0,3})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _shape.hasMatch(newValue.text) ? newValue : oldValue;
}

/// One value on the list: the test, the value as it is on the paper, the
/// value the app will use, and the two buttons.
class _ValueCard extends StatelessWidget {
  const _ValueCard({
    required this.value,
    required this.onChange,
    required this.onRemove,
  });

  final ReportValue value;
  final VoidCallback? onChange;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Card(
      children: [
        Text(
          reportTestName(l10n, value.test),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        Text(
          l10n.report_values_on_paper(
            '${value.writtenAsRead} ${value.unitAsRead.symbol}',
          ),
        ),
        Text(
          l10n.report_values_used('${value.written} ${value.unit.symbol}'),
          style: const TextStyle(color: AppColors.muted),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: onChange,
              child: Text(l10n.report_values_change),
            ),
            OutlinedButton(
              onPressed: onRemove,
              child: Text(l10n.report_values_remove),
            ),
          ],
        ),
      ],
    );
  }
}

/// A bordered box that holds one value, or the boxes for typing one.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: children,
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.muted,
    ),
  );
}

/// A few choices of which one is held, as chips, with the row of chips
/// wrapping: the units of a test. Each chip is a tap target of 48dp, and the
/// one held carries a tick as well as its colour (Q7, Q8).
///
/// For short symbols only, the same in every language (`x10^9/L`): a chip's
/// label is one line and is cut off when it is too long, so words that are
/// translated go on a [ChoiceButton], which wraps.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.label,
    required this.chosen,
    required this.choices,
    required this.onChosen,
  });

  final String label;
  final T? chosen;

  /// Each choice with the words on its chip, in the order shown.
  final Map<T, String> choices;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      _Label(label),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final MapEntry(key: choice, value: words) in choices.entries)
            ChoiceChip(
              label: Text(words),
              selected: choice == chosen,
              onSelected: (_) => onChosen(choice),
            ),
        ],
      ),
    ],
  );
}
