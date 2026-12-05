import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'url_opener.dart';

/// The 1990 button the app shell puts on every screen (E1). A tap opens the
/// phone's dialler on 1990 (Suwa Seriya, the free ambulance).
class Call1990Button extends StatelessWidget {
  const Call1990Button({super.key, this.compact = false});

  /// A pill for the app bar mid-flow; otherwise a full-width bar.
  final bool compact;

  /// What the button dials.
  static final Uri number = Uri(scheme: 'tel', path: '1990');

  /// Opens the dialler on 1990. Nothing is awaited first: no network, no
  /// model call, no content load (E1–E3). If the phone has no dialler, or it
  /// will not open, a message asks the patient to dial 1990 themselves.
  static Future<void> dial(BuildContext context) async {
    final opener = UrlOpenerScope.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = AppLocalizations.of(context).emergency_dial_failed;
    bool opened;
    try {
      opened = await opener.open(number);
    } catch (_) {
      // Whatever went wrong, the patient still needs the number.
      opened = false;
    }
    if (!opened) {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.emergency,
      foregroundColor: Colors.white,
      minimumSize: compact
          ? const Size(minTapTarget, minTapTarget)
          : const Size.fromHeight(56),
      shape: compact ? const StadiumBorder() : null,
    );
    return FilledButton.icon(
      style: style,
      onPressed: () => dial(context),
      icon: const Icon(Icons.phone),
      label: compact
          ? Text(
              l10n.common_call_1990,
              semanticsLabel: l10n.emergency_call_1990,
            )
          : Text(l10n.common_call_1990_now),
    );
  }
}
