import 'package:material_ui/material_ui.dart';

import '../../core/content/content_loader.dart';
import '../../core/contracts/contracts.dart';

/// Gives the tips and directory screens the content bundle shipped inside
/// the app, `assets/content.json`. It is read from the app's own assets,
/// never the network, so both screens work with no connection (Q3).
///
/// `main.dart` reads the same file for the assessment, but nothing hands that
/// copy to the screens the router builds, so these read it themselves: the
/// first time one opens, then it is kept for the life of the app.
class BundledContent extends StatefulWidget {
  const BundledContent({
    super.key,
    this.content,
    required this.builder,
    required this.loading,
    required this.missing,
  });

  /// The bundle to show; when null, the one in the app's assets.
  final ContentBundle? content;

  final Widget Function(BuildContext context, ContentBundle content) builder;

  /// Shown while the bundle is read, the first time only.
  final Widget loading;

  /// Shown when the app has no bundle, before `tools/bundle` has run.
  /// `main.dart` has already reported the missing bundle at start-up.
  final Widget missing;

  @override
  State<BundledContent> createState() => _BundledContentState();
}

/// What each asset bundle held: its [ContentBundle], or why it could not be
/// read. Kept, since the assets do not change while the app runs. Only
/// finished reads are kept, never one in progress.
final _read = Expando<Object>('content bundle');

class _BundledContentState extends State<BundledContent> {
  AssetBundle? _assets;

  /// The bundle, the error that stopped it, or null while it is read.
  Object? _result;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _watchAssets();
  }

  @override
  void didUpdateWidget(BundledContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watchAssets();
  }

  void _watchAssets() {
    if (widget.content != null) return;
    final assets = DefaultAssetBundle.of(context);
    if (identical(assets, _assets)) return;
    _assets = assets;
    _result = _read[assets];
    if (_result == null) _load(assets);
  }

  Future<void> _load(AssetBundle assets) async {
    Object result;
    try {
      result = await ContentLoader(assets: assets).load();
    } catch (error) {
      result = error;
    }
    _read[assets] = result;
    if (mounted && identical(assets, _assets)) {
      setState(() => _result = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.content case final content?) {
      return widget.builder(context, content);
    }
    return switch (_result) {
      final ContentBundle content => widget.builder(context, content),
      null => widget.loading,
      _ => widget.missing,
    };
  }
}
