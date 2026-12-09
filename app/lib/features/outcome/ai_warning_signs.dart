import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../emergency/card_parts.dart';

/// The warning signs Gemini wrote for this patient's problem (#161,
/// [OutcomeCard.aiWarningSigns]), under the card's reviewed warning signs
/// and apart from them.
///
/// Closed until the patient taps it. A table can bring four signs for each
/// of eight causes, and open they would push the possible-causes line and
/// the card's two buttons far down the screen; the reviewed signs above are
/// always shown whole. The button says who wrote the signs before they are
/// read, and open, the box says again that AI wrote them and no doctor has
/// checked them, then lists them under the card's own heading, "Go to the
/// emergency unit now if", which is the sentence Gemini is asked to finish.
///
/// The button's label wraps where one line is too narrow, as the
/// possible-causes button does: keep it free of a line limit.
class AiWarningSigns extends StatefulWidget {
  const AiWarningSigns({super.key, required this.signs});

  /// Never empty: the card leaves this widget out when there are none.
  final List<LocalizedText> signs;

  @override
  State<AiWarningSigns> createState() => _AiWarningSignsState();
}

class _AiWarningSignsState extends State<AiWarningSigns> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => setState(() => _open = !_open),
          icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
          label: Text(
            _open
                ? l10n.outcome_ai_warning_signs_hide
                : l10n.outcome_ai_warning_signs_show,
          ),
        ),
        if (_open) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(controlRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.outcome_ai_warning_signs_note,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.outcome_warning_signs,
                    style: text.titleSmall?.copyWith(
                      color: AppColors.emergencyDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final sign in widget.signs) Bullet(sign.of(language)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
