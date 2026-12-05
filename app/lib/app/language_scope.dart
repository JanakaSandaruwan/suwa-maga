import 'package:material_ui/material_ui.dart';

import '../core/contracts/contracts.dart';

/// The app language for the whole widget tree (L3). [choose] relocalises
/// every screen and saves the choice through the [LanguageStore].
class AppLanguageController extends ValueNotifier<AppLanguage> {
  /// Callers pass the store as `store:` (a private named parameter).
  AppLanguageController({AppLanguage initial = AppLanguage.en, this._store})
    : super(initial);

  final LanguageStore? _store;

  Future<void> choose(AppLanguage language) async {
    value = language;
    await _store?.save(language);
  }
}

class AppLanguageScope extends InheritedNotifier<AppLanguageController> {
  const AppLanguageScope({
    super.key,
    required AppLanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppLanguageController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    assert(scope != null, 'No AppLanguageScope above this context');
    return scope!.notifier!;
  }
}
