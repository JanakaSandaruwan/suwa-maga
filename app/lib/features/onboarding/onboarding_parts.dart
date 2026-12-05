import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// A step's question, read out as a heading.
class StepHeading extends StatelessWidget {
  const StepHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: Theme.of(context).textTheme.headlineSmall
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

/// A line under the heading, in the body style.
class StepNote extends StatelessWidget {
  const StepNote(this.text, {super.key, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: muted ? AppColors.muted : AppColors.ink),
  );
}

/// What went wrong and what to do. An icon and words carry it, not the
/// colour alone (Q8), and a screen reader announces it when it appears.
class ProblemLine extends StatelessWidget {
  const ProblemLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, color: AppColors.emergency),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.emergencyDark),
          ),
        ),
      ],
    ),
  );
}

/// A spinner with words, while a sign-in or a save is under way.
class WaitLine extends StatelessWidget {
  const WaitLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        const SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// One answer to a question with fixed answers: a large button (Q7). The
/// saved answer is marked with a tick and a border, never colour alone.
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(64),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      alignment: AlignmentDirectional.centerStart,
      backgroundColor: AppColors.card,
      foregroundColor: AppColors.ink,
      side: selected
          ? const BorderSide(color: AppColors.primary, width: 2)
          : const BorderSide(color: AppColors.border),
    ),
    onPressed: onPressed,
    child: Semantics(
      selected: selected,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
          if (selected) const Icon(Icons.check, color: AppColors.primary),
        ],
      ),
    ),
  );
}

/// The look of the onboarding text fields.
InputDecoration fieldDecoration({required String label, String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.card,
      border: const OutlineInputBorder(),
    );
