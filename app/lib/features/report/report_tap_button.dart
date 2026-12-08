import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// One button in a row of the report screen's buttons that do by a tap what
/// a finger on the picture does by a drag or a pinch (Q7): an outlined
/// square with an icon, at least 48dp each way, named by [tooltip] for a
/// long press and for a screen reader. Null [onPressed] turns it off.
class ReportTapButton extends StatelessWidget {
  const ReportTapButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        minimumSize: const Size(minTapTarget, minTapTarget),
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: icon,
    );
  }
}
