import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../auth/auth.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import 'onboarding.dart';
import 'onboarding_parts.dart';

/// Sign in, once (A1, UX principle 7): a mobile number and a one-time code,
/// or a Google account behind its one switch ([Onboarding.google]), with one
/// line saying what the account is for.
///
/// Nothing else is asked: no NIC, address or email (A2). The full-width 1990
/// button is above it all (E1), and works signed out.
///
/// A signed-in patient goes on to the profile, or home once there is one
/// (A3). That includes one already signed in when the screen opens, as an
/// iPhone keeps the account across a reinstall, and one Android signs in by
/// reading the SMS itself.
///
/// Until Firebase is started (T03) there is no account to make, so the
/// screen applies the same gate as the launch ([Onboarding.requireSignIn])
/// and goes straight on rather than offer a sign-in that can only fail.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

enum _Step { number, code }

class _SignInScreenState extends State<SignInScreen> {
  final _number = TextEditingController();
  final _code = TextEditingController();
  _Step _step = _Step.number;

  /// The code's verification, and the number it was sent to.
  PhoneVerification? _verification;
  String? _sentTo;

  bool _busy = false;
  AuthFailure? _failure;

  /// Set once the patient is signed in and the screen is on its way out.
  bool _leaving = false;
  StreamSubscription<AuthUser?>? _signedIn;

  @override
  void initState() {
    super.initState();
    final onboarding = OnboardingScope.of(context);
    final auth = onboarding?.auth;
    if (onboarding == null || auth == null) return;
    _signedIn = auth.userChanges.listen((user) {
      if (user != null) _goOn();
    });
    if (!onboarding.requireSignIn || auth.currentUser != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goOn());
    }
  }

  @override
  void dispose() {
    _signedIn?.cancel();
    _number.dispose();
    _code.dispose();
    super.dispose();
  }

  /// On to the profile, or home once there is one (A3).
  Future<void> _goOn() async {
    final onboarding = OnboardingScope.of(context);
    if (_leaving || !mounted || onboarding == null) return;
    _leaving = true;
    final router = GoRouter.of(context);
    final next = await onboarding.afterSignIn();
    if (mounted) router.go(next);
  }

  /// Runs one sign-in step, showing the wait and then any failure.
  Future<void> _run(Future<void> Function(AuthService auth) step) async {
    final auth = OnboardingScope.of(context)?.auth;
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      if (auth == null) throw const AuthException(AuthFailure.unavailable);
      await step(auth);
    } on AuthException catch (error) {
      if (mounted) setState(() => _failure = error.failure);
    } catch (_) {
      if (mounted) setState(() => _failure = AuthFailure.unavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final number = sriLankanMobile(_number.text);
    if (number == null) {
      setState(() => _failure = AuthFailure.invalidNumber);
      return;
    }
    await _run((auth) async {
      final verification = await auth.startPhoneSignIn(number);
      if (!mounted) return;
      setState(() {
        _verification = verification;
        _sentTo = number;
        _step = _Step.code;
        _code.clear();
      });
    });
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    final verification = _verification;
    if (verification == null || !RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _failure = AuthFailure.wrongCode);
      return;
    }
    await _run((auth) async {
      await auth.confirmPhoneCode(verification, code);
      await _goOn();
    });
  }

  Future<void> _google() => _run((auth) async {
    await auth.signInWithGoogle();
    await _goOn();
  });

  void _changeNumber() => setState(() {
    _step = _Step.number;
    _failure = null;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final google = OnboardingScope.of(context)?.google ?? googleSignInEnabled;
    return PopScope(
      // Back from the code goes to the number, not out of the app.
      canPop: _step == _Step.number,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _changeNumber();
      },
      child: AppShell(
        title: l10n.common_app_name,
        callButton: CallButtonStyle.full,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          children: [
            ...switch (_step) {
              _Step.number => _numberStep(l10n, google: google),
              _Step.code => _codeStep(l10n),
            },
            if (_busy) ...[
              const SizedBox(height: 16),
              WaitLine(l10n.onboarding_wait),
            ],
            if (_failureText(l10n) case final text?) ...[
              const SizedBox(height: 16),
              ProblemLine(text),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _numberStep(AppLocalizations l10n, {required bool google}) => [
    StepHeading(l10n.auth_title),
    const SizedBox(height: 8),
    StepNote(l10n.auth_purpose),
    const SizedBox(height: 24),
    TextField(
      controller: _number,
      enabled: !_busy,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _sendCode(),
      decoration: fieldDecoration(
        label: l10n.auth_number_label,
        hint: l10n.auth_number_hint,
      ),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: _busy ? null : _sendCode,
      child: Text(l10n.auth_send_code),
    ),
    if (google) ...[
      const SizedBox(height: 16),
      Text(l10n.auth_or, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: _busy ? null : _google,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.card,
          foregroundColor: AppColors.ink,
        ),
        // A generic icon, not Google's "G": the brand terms allow only the
        // official artwork, unaltered, which would be a new bundled asset.
        icon: const Icon(Icons.account_circle_outlined),
        label: Text(l10n.auth_google),
      ),
    ],
  ];

  List<Widget> _codeStep(AppLocalizations l10n) => [
    StepHeading(l10n.auth_code_title),
    const SizedBox(height: 8),
    StepNote(l10n.auth_code_sent(displayMobile(_sentTo!))),
    const SizedBox(height: 24),
    TextField(
      controller: _code,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      onSubmitted: (_) => _confirm(),
      decoration: fieldDecoration(label: l10n.auth_code_label),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: _busy ? null : _confirm,
      child: Text(l10n.auth_confirm),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: _busy ? null : _sendCode,
      child: Text(l10n.auth_resend),
    ),
    TextButton(
      onPressed: _busy ? null : _changeNumber,
      child: Text(l10n.auth_change_number),
    ),
  ];

  String? _failureText(AppLocalizations l10n) => switch (_failure) {
    null || AuthFailure.cancelled => null,
    AuthFailure.invalidNumber => l10n.auth_error_number,
    AuthFailure.wrongCode => l10n.auth_error_wrong_code,
    AuthFailure.codeExpired => l10n.auth_error_code_expired,
    AuthFailure.tooManyAttempts => l10n.auth_error_too_many,
    AuthFailure.network => l10n.auth_error_network,
    AuthFailure.unavailable => l10n.auth_error_unavailable,
  };
}
