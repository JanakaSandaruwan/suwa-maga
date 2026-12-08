/// Value types shared by every contract.
library;

/// The three app languages (L1). [code] is the locale and the JSON key.
enum AppLanguage {
  en('en'),
  si('si'),
  ta('ta');

  const AppLanguage(this.code);

  final String code;

  static AppLanguage fromCode(String code) =>
      _byJson(values, code, (l) => l.code);
}

/// Age bands from the architecture. Year of birth becomes a band on the phone
/// before any request (X2); only the band reaches the model.
enum AgeBand {
  under5('under_5'),
  age5To17('5_to_17'),
  age18To64('18_to_64'),
  age65Plus('65_plus');

  const AgeBand(this.json);

  final String json;

  static AgeBand fromJson(String value) =>
      _byJson(values, value, (b) => b.json);
}

/// Sex as held in the profile (P2) and sent to the model (X2).
enum Sex {
  female('female'),
  male('male');

  const Sex(this.json);

  final String json;

  static Sex fromJson(String value) => _byJson(values, value, (s) => s.json);
}

/// How soon to be seen, most urgent first, so a lower [index] is more
/// cautious (C11). Shown with a word and a shape, never colour alone (Q8).
enum UrgencyBand {
  emergency('emergency'),
  seeDoctorToday('see_doctor_today'),
  seeDoctorSoon('see_doctor_soon'),
  selfCare('self_care');

  const UrgencyBand(this.json);

  final String json;

  static UrgencyBand fromJson(String value) =>
      _byJson(values, value, (b) => b.json);

  /// The more urgent of two bands.
  UrgencyBand moreUrgent(UrgencyBand other) =>
      index <= other.index ? this : other;
}

/// Reviewed text in all three languages (L1, L5). Never written by a model,
/// with one exception (#161): in a presentation that is
/// `Presentation.aiWritten`, and on the card built from it, the generated
/// questions, answer labels, cause labels and warning signs are Gemini's
/// words, the one language it wrote put in all three. Screens mark them.
class LocalizedText {
  const LocalizedText({required this.en, required this.si, required this.ta});

  /// Reads `{"en": …, "si": …, "ta": …}`; a missing or blank language is an
  /// error (L1).
  factory LocalizedText.fromJson(Object? json) {
    if (json case {'en': String en, 'si': String si, 'ta': String ta}
        when [en, si, ta].every((t) => t.trim().isNotEmpty)) {
      return LocalizedText(en: en, si: si, ta: ta);
    }
    throw FormatException('Expected text in en, si and ta', json);
  }

  final String en;
  final String si;
  final String ta;

  String of(AppLanguage language) => switch (language) {
    AppLanguage.en => en,
    AppLanguage.si => si,
    AppLanguage.ta => ta,
  };

  @override
  bool operator ==(Object other) =>
      other is LocalizedText &&
      other.en == en &&
      other.si == si &&
      other.ta == ta;

  @override
  int get hashCode => Object.hash(en, si, ta);

  @override
  String toString() => 'LocalizedText($en)';
}

T _byJson<T>(List<T> values, String value, String Function(T) json) {
  for (final v in values) {
    if (json(v) == value) return v;
  }
  throw FormatException('Unknown value', value);
}
