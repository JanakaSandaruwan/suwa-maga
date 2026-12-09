import 'common.dart';

/// The one profile (P1–P3), kept on the phone only (P4).
abstract interface class ProfileStore {
  /// Null before the profile is completed (A3).
  Future<Profile?> load();

  Future<void> save(Profile profile);

  /// Removes the profile from the phone, when the patient signs out (#217),
  /// so the next person to sign in on a shared phone does not see it.
  Future<void> clear();
}

class Profile {
  const Profile({
    required this.name,
    required this.birthYear,
    required this.sex,
    this.pregnant,
  });

  final String name;

  /// Becomes an [AgeBand] before any request (X2).
  final int birthYear;
  final Sex sex;

  /// Null where not relevant.
  final bool? pregnant;
}
