import 'common.dart';

/// The chosen app language, kept on the phone (L3).
abstract interface class LanguageStore {
  /// Null before the patient has chosen (L2).
  Future<AppLanguage?> load();

  Future<void> save(AppLanguage language);
}
