import 'package:suwa_maga/core/contracts/contracts.dart';

/// Red-flag rules for the matcher's tests, read through the bundle's own
/// parser. Test data only, not clinical content: the reviewed rules come from
/// `content/redflags.yaml` (T05).
List<RedFlagRule> fixtureRules() => RedFlags.fromJson(const {
  'reviewed_by': 'Test fixture (not clinical content)',
  'rules': [
    {
      'id': 'rf_vomit_blood',
      'reason': _reason,
      'when': {'q_vomit_blood': 'yes'},
      'patterns': {
        'en': ['vomiting blood', 'blood in vomit'],
        'si': ['ලේ වමනය'],
        'ta': ['ரத்த வாந்தி'],
        'romanised': ['le vamane', 'ratha vaanthi'],
      },
    },
    {
      'id': 'rf_breathing',
      'reason': _reason,
      'when': {'q_breathing': 'hard'},
      'patterns': {
        'en': ["can't breathe", 'short of breath'],
        'si': ['හුස්ම ගන්න අමාරු'],
        'ta': ['மூச்சு விட முடியவில்லை'],
        'romanised': ['husma ganna amaru'],
      },
    },
    {
      // Text only: an empty `when` never matches answers.
      'id': 'rf_chest_pain',
      'reason': _reason,
      'patterns': {
        'en': ['chest pain'],
        'si': ['පපුවේ වේදනාව'],
        'ta': ['நெஞ்சு வலி'],
        'romanised': ['papuwe kakkuma', 'nenju vali'],
      },
    },
    {
      'id': 'rf_bleeding',
      'reason': _reason,
      'when': {'q_screen_bleeding': 'yes'},
      'patterns': {
        'en': ['bleeding'],
        // Written with the zero-width joiner of the rakaransaya.
        'si': ['අධික ප්\u200Dරමාණයක ලේ'],
        'ta': ['இரத்தப்போக்கு'],
        'romanised': ['le galima'],
      },
    },
    {
      'id': 'rf_seizure',
      'reason': _reason,
      'patterns': {
        'en': ['fits', 'seizure'],
      },
    },
    {
      // R5: under 5 and over 65 escalate earlier than everyone else.
      'id': 'rf_fever_days_early',
      'reason': _reason,
      'when': {'q_days': '3_to_6'},
      'age_bands': ['under_5', '65_plus'],
    },
    {
      'id': 'rf_fever_days',
      'reason': _reason,
      'when': {'q_days': '7_plus'},
    },
    {
      'id': 'rf_infant_not_feeding',
      'reason': _reason,
      'patterns': {
        'en': ['not feeding'],
        'romanised': ['kiri bonne na'],
      },
      'age_bands': ['under_5'],
    },
    {
      'id': 'rf_elderly_confused',
      'reason': _reason,
      'when': {'q_confused': 'yes'},
      'patterns': {
        'en': ['confused'],
      },
      'age_bands': ['65_plus'],
    },
    {
      // Two answers that must hold together.
      'id': 'rf_fever_stiff_neck',
      'reason': _reason,
      'when': {'q_fever': 'yes', 'q_neck_stiff': 'yes'},
    },
  ],
}).rules;

const _reason = {
  'en': 'test reason',
  'si': '[si] test reason',
  'ta': '[ta] test reason',
};
