import 'package:material_ui/material_ui.dart';

import '../core/contracts/contracts.dart';

/// The app language for the whole widget tree. Setting [value] relocalises
/// every screen (L3); persisting it through `LanguageStore` is T13's job.
class AppLanguageController extends ValueNotifier<AppLanguage> {
  AppLanguageController([super.value = AppLanguage.en]);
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
