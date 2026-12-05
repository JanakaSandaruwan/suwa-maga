import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hands a URL to another app on the phone: the dialler for `tel:1990` (E1),
/// a maps app for a facility's link. Needs no network to call.
abstract interface class UrlOpener {
  /// Whether another app took [uri].
  Future<bool> open(Uri uri);
}

/// url_launcher's [launchUrl], or a stand-in for it in tests.
typedef LaunchUrl = Future<bool> Function(Uri url, {LaunchMode mode});

/// The real opener: url_launcher, handing the URL to another app.
class UrlLauncherOpener implements UrlOpener {
  /// Callers pass the function as `launch:` (a private named parameter).
  const UrlLauncherOpener({this._launch = launchUrl});

  final LaunchUrl _launch;

  @override
  Future<bool> open(Uri uri) =>
      _launch(uri, mode: LaunchMode.externalApplication);
}

/// Puts a [UrlOpener] above the screens. The app needs none: without a scope
/// the real [UrlLauncherOpener] is used. Tests put a fake here, so a test
/// never dials or opens anything for real.
class UrlOpenerScope extends InheritedWidget {
  const UrlOpenerScope({super.key, required this.opener, required super.child});

  final UrlOpener opener;

  static UrlOpener of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<UrlOpenerScope>()?.opener ??
      const UrlLauncherOpener();

  @override
  bool updateShouldNotify(UrlOpenerScope oldWidget) =>
      opener != oldWidget.opener;
}

/// Hands [uri] to another app through the [UrlOpenerScope]. The opener is
/// called before anything is awaited. If no app takes the URL, or opening
/// throws, [failed] is shown, so a tap never ends in silence.
Future<void> openOrExplain(
  BuildContext context,
  Uri uri, {
  required String failed,
}) async {
  final opener = UrlOpenerScope.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  bool opened;
  try {
    opened = await opener.open(uri);
  } catch (_) {
    // Whatever went wrong, the patient gets the message.
    opened = false;
  }
  if (!opened) {
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }
}
