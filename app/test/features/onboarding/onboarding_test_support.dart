import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/app/app.dart';
import 'package:suwa_maga/app/theme.dart';
import 'package:suwa_maga/auth/auth.dart';
import 'package:suwa_maga/core/contracts/contracts.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:suwa_maga/features/onboarding/onboarding.dart';
import 'package:suwa_maga/l10n/gen/app_localizations.dart';

import '../../fakes/fakes.dart';

final english = lookupAppLocalizations(const Locale('en'));

/// This year, as the profile screen sees it.
final thisYear = DateTime.now().year;

/// Opens the app as `main.dart` does, after whatever was on screen before,
/// as on a relaunch. [opener] stands in for the dialler.
Future<void> launch(
  WidgetTester tester, {
  required Onboarding onboarding,
  LanguageStore? languages,
  UrlOpener? opener,
}) async {
  final app = await SuwaMagaApp.load(
    languageStore: languages ?? InMemoryLanguageStore(AppLanguage.en),
    onboarding: onboarding,
  );
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    UrlOpenerScope(opener: opener ?? FakeUrlOpener(), child: app),
  );
  await tester.pumpAndSettle();
}

/// Onboarding over fakes: signed in as [signedIn] if given, with [profile]
/// saved if given.
Onboarding fakeOnboarding({
  AuthService? auth,
  AuthUser? signedIn,
  Profile? profile,
  ProfileStore? profiles,
  bool google = true,
}) => Onboarding(
  auth: auth ?? FakeAuthService(signedIn: signedIn),
  profiles: profiles ?? InMemoryProfileStore(profile),
  google: google,
);

const signedIn = AuthUser(uid: 'uid-signed-in');

/// A profile with no pregnancy question: a man of 40.
Profile manOf40() =>
    Profile(name: 'Sunil Perera', birthYear: thisYear - 40, sex: Sex.male);

/// Records what the app asked to open; opens nothing.
class FakeUrlOpener implements UrlOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// [FakeAuthService] that records each step, can hold a step until
/// [gate] completes, and throws [failure] from the step it names.
class ScriptedAuthService extends FakeAuthService {
  ScriptedAuthService({super.signedIn, this.failure, this.failOn});

  /// What to throw: an [AuthException] or anything else.
  Object? failure;

  /// `number`, `code` or `google`.
  String? failOn;

  Completer<void>? gate;
  final numbers = <String>[];
  final codes = <String>[];
  int googleTries = 0;

  Future<void> _step(String name) async {
    await gate?.future;
    if (failOn == name && failure != null) throw failure!;
  }

  @override
  Future<PhoneVerification> startPhoneSignIn(String phoneNumber) async {
    numbers.add(phoneNumber);
    await _step('number');
    return super.startPhoneSignIn(phoneNumber);
  }

  @override
  Future<AuthUser> confirmPhoneCode(
    PhoneVerification verification,
    String code,
  ) async {
    codes.add(code);
    await _step('code');
    return super.confirmPhoneCode(verification, code);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    googleTries++;
    await _step('google');
    return super.signInWithGoogle();
  }

  /// Signs in from outside the screen, as Android does when it reads the
  /// SMS itself.
  Future<AuthUser> signInFromOutside() => super.signInWithGoogle();
}

/// A profile store that fails to save, as a full or broken disk would.
class BrokenProfileStore extends InMemoryProfileStore {
  @override
  Future<void> save(Profile profile) async => throw StateError('disk full');
}

/// A profile store whose load fails.
class UnreadableProfileStore extends InMemoryProfileStore {
  @override
  Future<Profile?> load() async => throw StateError('unreadable');
}

Finder buttonLabelled(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

/// Types [text] into the one field on screen.
Future<void> typeIn(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// The small phone the onboarding screens must fit (Q5).
const phone = Size(360, 640);

/// Draws the test on a [phone], with the phone's text size at [textScale].
void usePhone(WidgetTester tester, {double textScale = 1}) {
  tester.view.physicalSize = phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The list the sign-in and profile screens put their step in.
Finder _list() => find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

ScrollPosition _listPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(_list()).position;

/// Scrolls the screen's list from its top until [finder] is on screen. On a
/// [phone] a step can be longer than the screen, and the list builds only
/// what is near it. Pass [settle] false while the wait spinner turns.
Future<void> scrollTo(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  _listPosition(tester).jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(finder, 100, scrollable: _list());
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

/// Scrolls to the button or line that reads [text], and taps it.
Future<void> scrollToAndTap(WidgetTester tester, String text) async {
  await scrollTo(tester, find.text(text));
  await tapText(tester, text);
}

/// Scrolls to the one field on screen, and types [text] into it.
Future<void> scrollToAndType(WidgetTester tester, String text) async {
  await scrollTo(tester, find.byType(TextField));
  await typeIn(tester, text);
}

/// Where [element] is drawn on the screen. A field's label is drawn smaller
/// than it is laid out once it floats above the field, so its own size is
/// not what the patient sees.
Rect _onScreen(Element element) {
  final box = element.renderObject! as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// Expects the step on screen to fit a [phone] (Q5, Q7): nothing overflows
/// from the top of its list to the end, every text, button and field is
/// inside the phone's width, every text is as tall as its lines need, and
/// every button and field is at least 48dp tall. Leaves the list at its top.
Future<void> expectFitsPhone(WidgetTester tester, {String? reason}) async {
  void check() {
    expect(tester.takeException(), isNull, reason: reason);
    for (final element in find.byType(RichText).evaluate()) {
      final rect = _onScreen(element);
      final text = (element.widget as RichText).text.toPlainText();
      expect(rect.left, greaterThanOrEqualTo(0), reason: text);
      expect(rect.right, lessThanOrEqualTo(phone.width), reason: text);
      // A text in a place too short for it, such as a button with a fixed
      // height, throws nothing and stays inside that place: it is cut off
      // at the bottom. So it must also be as tall as its lines need at the
      // width it has.
      final paragraph = element.renderObject! as RenderParagraph;
      expect(
        paragraph.size.height,
        greaterThanOrEqualTo(
          paragraph.getMaxIntrinsicHeight(paragraph.size.width),
        ),
        reason: '"$text" is cut short: the height it has, and needs',
      );
    }
    final targets = find.byWidgetPredicate(
      (w) => w is ButtonStyleButton || w is TextField,
    );
    expect(targets, findsWidgets, reason: reason);
    for (final element in targets.evaluate()) {
      final rect = _onScreen(element);
      final what = '${element.widget} is ${rect.size}';
      expect(rect.left, greaterThanOrEqualTo(0), reason: what);
      expect(rect.right, lessThanOrEqualTo(phone.width), reason: what);
      expect(rect.height, greaterThanOrEqualTo(minTapTarget), reason: what);
    }
  }

  final position = _listPosition(tester);
  position.jumpTo(0);
  await tester.pump();
  check();
  while (position.pixels < position.maxScrollExtent) {
    position.jumpTo(
      (position.pixels + 200).clamp(0, position.maxScrollExtent).toDouble(),
    );
    await tester.pump();
    check();
  }
  position.jumpTo(0);
  await tester.pump();
}
