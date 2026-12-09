import 'package:suwa_maga/core/contracts/contracts.dart';

class InMemoryProfileStore implements ProfileStore {
  InMemoryProfileStore([this.profile]);

  Profile? profile;

  @override
  Future<Profile?> load() async => profile;

  @override
  Future<void> save(Profile profile) async => this.profile = profile;

  @override
  Future<void> clear() async => profile = null;
}

class InMemorySessionStore implements SessionStore {
  final List<AssessmentSession> sessions = [];

  @override
  Future<List<AssessmentSession>> list() async =>
      [...sessions]..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  @override
  Future<void> save(AssessmentSession session) async {
    sessions
      ..removeWhere((s) => s.id == session.id)
      ..add(session);
  }

  @override
  Future<void> clear() async => sessions.clear();
}

class InMemoryLanguageStore implements LanguageStore {
  InMemoryLanguageStore([this.language]);

  AppLanguage? language;

  @override
  Future<AppLanguage?> load() async => language;

  @override
  Future<void> save(AppLanguage language) async => this.language = language;
}
