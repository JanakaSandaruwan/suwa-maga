import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../profile/age.dart';
import 'onboarding.dart';
import 'onboarding_parts.dart';

/// The one profile (P1, P2): name, year of birth, sex, and pregnancy where
/// relevant ([pregnancyRelevant]). It is kept on the phone only (P4).
///
/// Right after the first sign-in (A3) it asks one question per screen (UX
/// principle 1), saves, and goes home. Once saved, it opens on a summary
/// where a tap on any line changes that one answer (P3).
///
/// Nothing else is asked: no NIC, address or email (A2). The 1990 button is
/// on every step (E1).
///
/// The summary also offers "Sign out" (#217) while sign-in is on. It asks on
/// the screen itself, not in a dialog over the 1990 button, then signs out,
/// removes the profile from the phone and opens the sign-in screen.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  /// The route `extra` home opens the profile with. Only that profile
  /// offers "Sign out" (#217): the one a check opens mid-assessment does
  /// not, so a sign-out never leaves an interview behind it.
  static const fromHome = 'profile-from-home';

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

enum _Step { name, birthYear, sex, pregnant, summary }

enum _Problem { name, birthYear, save, signOut }

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _birthYear = TextEditingController();
  Sex? _sex;
  bool? _pregnant;

  /// The saved profile; null until the first save (A3).
  Profile? _saved;
  _Step _step = _Step.name;
  bool _loading = true;
  bool _busy = false;
  _Problem? _problem;

  /// Whether the summary is asking "Sign out?" (#217).
  bool _confirmSignOut = false;

  /// This year, for the age band rules and the years of birth accepted.
  final int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _birthYear.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profiles = OnboardingScope.of(context)?.profiles;
    Profile? saved;
    try {
      saved = await profiles?.load();
    } catch (_) {
      // Asked again from the start, as on a first sign-in.
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (saved != null) {
        _saved = saved;
        _fill(saved);
        _step = _Step.summary;
      }
    });
  }

  void _fill(Profile profile) {
    _name.text = profile.name;
    _birthYear.text = '${profile.birthYear}';
    _sex = profile.sex;
    _pregnant = profile.pregnant;
  }

  int? get _birthYearValue {
    final year = int.tryParse(_birthYear.text.trim());
    final range = birthYears(_year);
    return year != null && year >= range.first && year <= range.last
        ? year
        : null;
  }

  bool get _asksPregnancy => switch ((_sex, _birthYearValue)) {
    (final sex?, final year?) => pregnancyRelevant(sex, year, year: _year),
    _ => false,
  };

  /// A new profile's questions, in order.
  List<_Step> get _steps => [
    _Step.name,
    _Step.birthYear,
    _Step.sex,
    if (_asksPregnancy) _Step.pregnant,
  ];

  bool get _editing => _saved != null;

  void _next() {
    final problem = switch (_step) {
      _Step.name when _name.text.trim().isEmpty => _Problem.name,
      _Step.birthYear when _birthYearValue == null => _Problem.birthYear,
      _ => null,
    };
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final _Step? next;
    if (_editing) {
      // A changed sex or year may make the pregnancy question relevant.
      next = _step != _Step.pregnant && _asksPregnancy && _pregnant == null
          ? _Step.pregnant
          : null;
    } else {
      final at = _steps.indexOf(_step);
      next = at + 1 < _steps.length ? _steps[at + 1] : null;
    }
    if (next == null) {
      _save();
    } else {
      setState(() {
        _step = next!;
        _problem = null;
      });
    }
  }

  void _chooseSex(Sex sex) {
    _sex = sex;
    _next();
  }

  void _choosePregnant(bool pregnant) {
    _pregnant = pregnant;
    _next();
  }

  /// The step before; when editing, back to the summary, as saved.
  void _back() => setState(() {
    _problem = null;
    if (_editing) {
      _fill(_saved!);
      _step = _Step.summary;
    } else {
      _step = _steps[_steps.indexOf(_step) - 1];
    }
  });

  void _edit(_Step step) => setState(() {
    _problem = null;
    _step = step;
  });

  Future<void> _save() async {
    final profiles = OnboardingScope.of(context)?.profiles;
    final router = GoRouter.of(context);
    final profile = Profile(
      name: _name.text.trim(),
      birthYear: _birthYearValue!,
      sex: _sex!,
      pregnant: _asksPregnancy ? _pregnant : null,
    );
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      if (profiles == null) throw StateError('No profile store');
      await profiles.save(profile);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = _Problem.save;
        });
      }
      return;
    }
    if (!mounted) return;
    final created = !_editing;
    setState(() {
      _busy = false;
      _saved = profile;
      _fill(profile);
      _step = _Step.summary;
    });
    // A new profile goes straight on to the first question.
    if (created) router.go(Routes.home);
  }

  /// Whether the summary offers "Sign out": only on the profile opened from
  /// home ([ProfileScreen.fromHome]), while sign-in is on and a patient is
  /// signed in.
  bool get _canSignOut {
    final onboarding = OnboardingScope.of(context);
    return _openedFromHome &&
        onboarding != null &&
        onboarding.requireSignIn &&
        onboarding.auth.currentUser != null;
  }

  bool get _openedFromHome {
    try {
      return GoRouterState.of(context).extra == ProfileScreen.fromHome;
    } catch (_) {
      // Built outside a route: no "Sign out".
      return false;
    }
  }

  /// Signs out, then removes the profile from the phone and opens the
  /// sign-in screen. If signing out fails, nothing is removed.
  Future<void> _signOut() async {
    final onboarding = OnboardingScope.of(context);
    final router = GoRouter.of(context);
    if (onboarding == null) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await onboarding.auth.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = _Problem.signOut;
        });
      }
      return;
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await onboarding.profiles.clear();
        break;
      } catch (_) {
        // Signed out already. Tried once more; if that fails too, the
        // profile stays and the next sign-in on this phone goes home with
        // it. Removing a shared-preferences key almost never fails.
      }
    }
    // The router captured before the awaits: it opens sign-in even if the
    // screen has gone meanwhile.
    router.go(Routes.signIn);
  }

  void _done() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onFirstStep = !_editing && _step == _Step.name;
    return PopScope(
      // Back goes to the step before, not out of the profile.
      canPop: !_busy && (_step == _Step.summary || onFirstStep),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: AppShell(
        title: l10n.profile_title,
        callButton: CallButtonStyle.full,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                children: [
                  ...switch (_step) {
                    _Step.name => _nameStep(l10n),
                    _Step.birthYear => _birthYearStep(l10n),
                    _Step.sex => _sexStep(l10n),
                    _Step.pregnant => _pregnantStep(l10n),
                    _Step.summary => _summary(l10n),
                  },
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    WaitLine(l10n.onboarding_wait),
                  ],
                  if (_problemText(l10n) case final text?) ...[
                    const SizedBox(height: 16),
                    ProblemLine(text),
                  ],
                  if (_step != _Step.summary && !onFirstStep) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy ? null : _back,
                      child: Text(l10n.common_back),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  List<Widget> _nameStep(AppLocalizations l10n) => [
    StepHeading(l10n.profile_name_title),
    const SizedBox(height: 8),
    // "Stays on this phone" (P4, X3) is true only once Android Auto Backup is
    // off and iOS backup excludes the profile, which T03 does:
    // https://github.com/JanakaSandaruwan/suwa-maga/issues/4. Until then
    // Android copies shared_prefs to Google Drive; if T03 cannot turn it off,
    // reword this line rather than keep it.
    StepNote(l10n.profile_stays_on_phone, muted: true),
    const SizedBox(height: 24),
    TextField(
      controller: _name,
      enabled: !_busy,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      inputFormatters: [LengthLimitingTextInputFormatter(60)],
      onSubmitted: (_) => _next(),
      decoration: fieldDecoration(label: l10n.profile_row_name),
    ),
    const SizedBox(height: 12),
    _nextButton(l10n),
  ];

  List<Widget> _birthYearStep(AppLocalizations l10n) => [
    StepHeading(l10n.profile_birth_year_title),
    const SizedBox(height: 24),
    TextField(
      controller: _birthYear,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onSubmitted: (_) => _next(),
      decoration: fieldDecoration(
        label: l10n.profile_row_birth_year,
        hint: l10n.profile_birth_year_hint,
      ),
    ),
    const SizedBox(height: 12),
    _nextButton(l10n),
  ];

  List<Widget> _sexStep(AppLocalizations l10n) => [
    StepHeading(l10n.profile_sex_title),
    const SizedBox(height: 24),
    for (final sex in Sex.values) ...[
      ChoiceButton(
        label: _sexLabel(l10n, sex),
        selected: sex == _sex,
        onPressed: _busy ? null : () => _chooseSex(sex),
      ),
      const SizedBox(height: 12),
    ],
  ];

  List<Widget> _pregnantStep(AppLocalizations l10n) => [
    StepHeading(l10n.profile_pregnant_title),
    const SizedBox(height: 24),
    for (final answer in [true, false]) ...[
      ChoiceButton(
        label: _yesNo(l10n, answer),
        selected: answer == _pregnant,
        onPressed: _busy ? null : () => _choosePregnant(answer),
      ),
      const SizedBox(height: 12),
    ],
  ];

  List<Widget> _summary(AppLocalizations l10n) {
    final saved = _saved!;
    final text = Theme.of(context).textTheme;
    return [
      // #219: a round initial beside the heading.
      _Header(
        name: saved.name,
        title: l10n.profile_title,
        hint: l10n.profile_edit_hint,
      ),
      const SizedBox(height: 16),
      GroupedCard(
        indent: 18,
        children: [
          _SummaryLine(
            label: l10n.profile_row_name,
            value: saved.name,
            onTap: () => _edit(_Step.name),
          ),
          _SummaryLine(
            label: l10n.profile_row_birth_year,
            value: '${saved.birthYear}',
            onTap: () => _edit(_Step.birthYear),
          ),
          _SummaryLine(
            label: l10n.profile_row_sex,
            value: _sexLabel(l10n, saved.sex),
            onTap: () => _edit(_Step.sex),
          ),
          if (saved.pregnant case final pregnant?)
            _SummaryLine(
              label: l10n.profile_row_pregnant,
              value: _yesNo(l10n, pregnant),
              onTap: () => _edit(_Step.pregnant),
            ),
        ],
      ),
      const SizedBox(height: 12),
      // True once #4 turns backup off; see _nameStep.
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.lock_outline, size: 18, color: AppColors.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.profile_stays_on_phone,
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _busy ? null : _done,
        child: Text(l10n.profile_done),
      ),
      if (_canSignOut) ...[
        const SizedBox(height: 32),
        _SectionLabel(l10n.profile_account),
        const SizedBox(height: 10),
        // #217, #219: asks in place, never in a dialog over the 1990 button
        // (E1). Dark, not red: red is the emergency's colour alone (Q8).
        Container(
          decoration: cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _confirmSignOut
                  ? _confirmSignOutView(l10n)
                  : LinkRow(
                      icon: Icons.logout,
                      label: l10n.profile_sign_out,
                      color: AppColors.ink,
                      surface: AppColors.background,
                      onTap: _busy
                          ? null
                          : () => setState(() {
                              _confirmSignOut = true;
                              _problem = null;
                            }),
                    ),
            ),
          ),
        ),
      ],
    ];
  }

  Widget _confirmSignOutView(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const IconBadge(
              Icons.logout,
              color: AppColors.ink,
              surface: AppColors.background,
              size: 38,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                l10n.profile_sign_out,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.profile_sign_out_confirm,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.ink, height: 1.4),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.ink,
            foregroundColor: Colors.white,
          ),
          onPressed: _busy ? null : _signOut,
          icon: const Icon(Icons.logout),
          label: Text(l10n.profile_sign_out_yes),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() => _confirmSignOut = false),
          child: Text(l10n.profile_sign_out_cancel),
        ),
      ],
    ),
  );

  Widget _nextButton(AppLocalizations l10n) => FilledButton(
    onPressed: _busy ? null : _next,
    child: Text(_editing ? l10n.profile_save : l10n.profile_next),
  );

  String? _problemText(AppLocalizations l10n) {
    final range = birthYears(_year);
    return switch (_problem) {
      null => null,
      _Problem.name => l10n.profile_name_missing,
      _Problem.birthYear => l10n.profile_birth_year_invalid(
        '${range.first}',
        '${range.last}',
      ),
      _Problem.save => l10n.profile_save_failed,
      _Problem.signOut => l10n.profile_sign_out_failed,
    };
  }

  static String _sexLabel(AppLocalizations l10n, Sex sex) => switch (sex) {
    Sex.female => l10n.profile_female,
    Sex.male => l10n.profile_male,
  };

  static String _yesNo(AppLocalizations l10n, bool answer) =>
      answer ? l10n.profile_yes : l10n.profile_no;
}

/// The summary's top: a round initial, the heading and the hint (#219).
class _Header extends StatelessWidget {
  const _Header({required this.name, required this.title, required this.hint});

  final String name;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final initial = name.trim().characters.firstOrNull?.toUpperCase();
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.primarySurface,
            shape: BoxShape.circle,
          ),
          child: initial == null
              ? const Icon(Icons.person_outline, color: AppColors.primary)
              : ExcludeSemantics(
                  // Decorative, and inside a fixed circle: not scaled
                  // with the text size, so it is never cut.
                  child: Text(
                    initial,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StepHeading(title),
              const SizedBox(height: 2),
              Text(
                hint,
                style: text.bodyMedium?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A small heading over a card (#219).
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: AppColors.muted,
        ),
      ),
    ),
  );
}

/// One saved answer on the summary; a tap changes it (P3). A row of the
/// details card (#219).
class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // A button to screen readers, as the ListTile it replaces was.
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: text.bodySmall?.copyWith(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          style: text.titleMedium?.copyWith(
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
