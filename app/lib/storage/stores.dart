import '../core/contracts/contracts.dart';

/// The on-device stores `main.dart` hands to the app.
///
/// Placeholder from T02: the language is kept in memory, so it is asked again
/// on every launch. T12 owns this folder: return the real on-device store here
/// (keep the function name), and `main.dart` needs no change.
LanguageStore createLanguageStore() => _MemoryLanguageStore();

class _MemoryLanguageStore implements LanguageStore {
  AppLanguage? _language;

  @override
  Future<AppLanguage?> load() async => _language;

  @override
  Future<void> save(AppLanguage language) async => _language = language;
}
