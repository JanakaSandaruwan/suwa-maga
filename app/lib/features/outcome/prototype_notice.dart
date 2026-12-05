import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// The prototype notice (D10): this is a test version, and a doctor has not
/// checked the advice. On the outcome card and the not-covered card, near
/// the card's other notes and never above the urgency line (D2), and at the
/// foot of the tips screen. Never on the emergency card or an outcome card
/// in the emergency band, so nothing casts doubt on "go now".
///
/// Body-size ink text beside an icon, in its own box, so it is not lost in
/// the small print around it and does not rely on colour (Q8). It wraps,
/// so it stays whole at any text size.
class PrototypeNotice extends StatelessWidget {
  const PrototypeNotice(this.text, {super.key});

  /// The notice in the screen's language: `outcome_prototype_notice` or
  /// `tips_prototype_notice`.
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 22, color: AppColors.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}
