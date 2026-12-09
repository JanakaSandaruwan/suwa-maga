import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/contracts/contracts.dart';
import 'json_codecs.dart';

/// The on-device stores the app hands to its screens and flow. All three
/// keep their data in the app's own storage on the phone (shared_preferences)
/// and send nothing anywhere (P4, X3).
LanguageStore createLanguageStore() => const OnDeviceLanguageStore();

/// The one profile (P1), on the phone only (P4).
ProfileStore createProfileStore() => const OnDeviceProfileStore();

/// Past assessments, on the phone only (X3).
SessionStore createSessionStore() => const OnDeviceSessionStore();

/// The chosen language (L3), so the next launch opens in it.
class OnDeviceLanguageStore implements LanguageStore {
  const OnDeviceLanguageStore();

  static const key = 'suwa_maga.language';

  @override
  Future<AppLanguage?> load() => _read(key, AppLanguage.fromCode);

  @override
  Future<void> save(AppLanguage language) => _write(key, language.code);
}

class OnDeviceProfileStore implements ProfileStore {
  const OnDeviceProfileStore();

  static const key = 'suwa_maga.profile';

  @override
  Future<Profile?> load() =>
      _read(key, (raw) => profileFromJson(jsonDecode(raw)));

  @override
  Future<void> save(Profile profile) =>
      _write(key, jsonEncode(profileToJson(profile)));

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(key)) throw StateError('Could not clear $key');
  }
}

class OnDeviceSessionStore implements SessionStore {
  const OnDeviceSessionStore();

  static const key = 'suwa_maga.sessions';

  @override
  Future<List<AssessmentSession>> list() async {
    final sessions = await _read(
      key,
      (raw) => [for (final s in jsonDecode(raw) as List) sessionFromJson(s)],
    );
    return (sessions ?? [])..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  /// Adds [session], or replaces the saved one with the same id.
  @override
  Future<void> save(AssessmentSession session) async {
    final sessions = await list()
      ..removeWhere((s) => s.id == session.id)
      ..add(session);
    await _write(key, jsonEncode([for (final s in sessions) sessionToJson(s)]));
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(key)) throw StateError('Could not clear $key');
  }
}

/// Reads [key] through [parse]. Anything unreadable, from a missing plugin
/// to a value a broken build wrote, counts as nothing saved, so the app asks
/// again rather than failing to start. The report names the key only: the
/// value, and the error about it, may quote the profile.
Future<T?> _read<T extends Object>(
  String key,
  T Function(String raw) parse,
) async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    return raw == null ? null : parse(raw);
  } catch (_) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError('What is saved under $key could not be read'),
        library: 'suwa_maga',
        context: ErrorDescription('reading what the app keeps on this phone'),
      ),
    );
    return null;
  }
}

Future<void> _write(String key, String value) async {
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(key, value)) {
    throw StateError('Could not save $key');
  }
}
