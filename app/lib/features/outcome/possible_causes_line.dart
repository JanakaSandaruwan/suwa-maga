import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../emergency/card_parts.dart';

/// The names the possible-causes line may show for [card] (D3, D9): two or
/// three different names from the content, or none. A name is a cause's
/// label or one of the presentation's other common causes; the card builder
/// chooses and orders them.
///
/// The card builder already applies the presentation's switch and these
/// rules; the screen applies them again because a single name, or a name on
/// the not-covered or emergency-band card, would read as a conclusion.
List<LocalizedText> possibleCausesToShow(OutcomeCard card) {
  if (card.notCovered || card.band == UrgencyBand.emergency) return const [];
  final causes = card.possibleCauses.toSet().toList();
  if (causes.length < 2) return const [];
  return List.unmodifiable(causes.take(3));
}

/// "See possible causes": closed until the patient taps it, because phones
/// are shared. Open, it shows the names and, always with them, the
/// disclaimer (D9).
///
/// The button's label wraps where one line is too narrow for it, as in
/// Tamil on a phone 360dp wide (#148), and at large text sizes: the button
/// grows and nothing is cut. Keep the label free of a line limit.
///
/// When Gemini wrote the names ([aiWritten], #161), the open line says so
/// above them: AI wrote these names and no doctor has checked them. The
/// disclaimer stays under them, as always.
class PossibleCausesLine extends StatefulWidget {
  /// [causes] come from [possibleCausesToShow].
  const PossibleCausesLine({
    super.key,
    required this.causes,
    this.aiWritten = false,
  });

  final List<LocalizedText> causes;

  /// [OutcomeCard.aiWritten]: the names are a model's words, not content.
  final bool aiWritten;

  @override
  State<PossibleCausesLine> createState() => _PossibleCausesLineState();
}

class _PossibleCausesLineState extends State<PossibleCausesLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => setState(() => _open = !_open),
          icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
          label: Text(
            _open
                ? l10n.outcome_possible_causes_hide
                : l10n.outcome_possible_causes_show,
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
                if (widget.aiWritten) ...[
                  Text(
                    l10n.outcome_ai_possible_causes_note,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final cause in widget.causes) Bullet(cause.of(language)),
                const SizedBox(height: 12),
                Text(
                  l10n.outcome_possible_causes_disclaimer,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
