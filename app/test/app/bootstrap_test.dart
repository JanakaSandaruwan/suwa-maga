import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show MethodChannelFirebase;
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga/app/bootstrap.dart';
import 'package:suwa_maga/auth/auth.dart' show firebaseStarted;

// bootstrap() runs here against the real firebase_core and firebase_app_check
// Dart code. Only the native side is faked, at the message channels the two
// plugins talk to it through.

/// The native side of firebase_core, in a build that was given its config
/// file ([configured]) or was not.
class _NativeFirebase implements TestFirebaseCoreHostApi {
  _NativeFirebase({required this.configured});

  final bool configured;

  static final _options = CoreFirebaseOptions(
    apiKey: 'test-api-key',
    appId: 'test-app-id',
    messagingSenderId: 'test-sender',
    projectId: 'test-project',
  );

  CoreInitializeResponse _app(String name) => CoreInitializeResponse(
    name: name,
    options: _options,
    pluginConstants: {},
  );

  /// The apps the native side already holds. With the config file it starts
  /// the default app itself, before Dart runs: the Firebase SDK on Android,
  /// the firebase_core plugin on an iPhone.
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [
    if (configured) _app(defaultFirebaseAppName),
  ];

  /// Android only: the config as the Google services plugin left it in the
  /// app's resources. The message is the plugin's own when there is none.
  @override
  Future<CoreFirebaseOptions> optionsFromResource() async => configured
      ? _options
      : throw PlatformException(
          code: 'java.lang.Exception',
          message: 'Failed to load FirebaseOptions from resource.',
        );

  @override
  Future<CoreInitializeResponse> initializeApp(
    String appName,
    CoreFirebaseOptions initializeAppRequest,
  ) async => _app(appName);
}

/// The channel firebase_app_check sends `activate` to the native side on.
const _activateChannel = BasicMessageChannel<Object?>(
  'dev.flutter.pigeon.firebase_app_check_platform_interface.'
  'FirebaseAppCheckHostApi.activate',
  StandardMessageCodec(),
);

/// One `activate` as the native side of firebase_app_check received it.
typedef _Activation = ({
  String app,
  String? androidProvider,
  String? appleProvider,
  String? debugToken,
});

const _androidToken = 'android-debug-token-for-this-test';
const _iosToken = 'ios-debug-token-for-this-test';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<FlutterErrorDetails> reported;
  late List<_Activation> activations;

  /// The native side of firebase_app_check: keeps each `activate`, and
  /// answers as the plugin does.
  void nativeAppCheck({bool fails = false}) {
    messenger.setMockDecodedMessageHandler<Object?>(_activateChannel, (
      message,
    ) async {
      final [app, androidProvider, appleProvider, debugToken, _] =
          message! as List<Object?>;
      activations.add((
        app: app! as String,
        androidProvider: androidProvider as String?,
        appleProvider: appleProvider as String?,
        debugToken: debugToken as String?,
      ));
      return fails ? ['unknown', 'Firebase app not found', null] : [null];
    });
  }

  void onIPhone() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  setUp(() {
    // Each test is a fresh launch: no app started yet.
    MethodChannelFirebase.appInstances.clear();
    MethodChannelFirebase.isCoreInitialized = false;

    reported = [];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    activations = [];
    nativeAppCheck();
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(
        _activateChannel,
        null,
      ),
    );
    addTearDown(() => TestFirebaseCoreHostApi.setUp(null));
  });

  String reportOf(FlutterErrorDetails details) =>
      '${details.exception}\n${details.context}\n'
      '${details.informationCollector?.call().join('\n')}';

  group('a build with no Firebase config still starts (E1, E2):', () {
    test('on Android, the error is reported, Firebase is not started and App '
        'Check is left alone', () async {
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: false));

      await bootstrap(
        androidDebugToken: _androidToken,
        iosDebugToken: _iosToken,
      );

      expect(firebaseStarted(), isFalse);
      expect(activations, isEmpty);
      expect(reported, hasLength(1));
      expect(reported.single.exception, isA<PlatformException>());
      expect('${reported.single.context}', 'starting Firebase');
      // The report says which files to look for, and where the steps are.
      expect(
        reportOf(reported.single),
        allOf(
          contains('android/app/google-services.json'),
          contains('ios/Runner/GoogleService-Info.plist'),
          contains('docs/architecture.md'),
        ),
      );
    });

    test('on an iPhone, the same', () async {
      onIPhone();
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: false));

      await bootstrap(
        androidDebugToken: _androidToken,
        iosDebugToken: _iosToken,
      );

      expect(firebaseStarted(), isFalse);
      expect(activations, isEmpty);
      expect(reported, hasLength(1));
      expect(
        reported.single.exception,
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'not-initialized',
        ),
      );
      expect('${reported.single.context}', 'starting Firebase');
    });

    test('where the Firebase plugins have no native side at all', () async {
      await bootstrap();

      expect(firebaseStarted(), isFalse);
      expect(activations, isEmpty);
      expect(reported, hasLength(1));
    });

    test('a start that never finishes is given up on, so the first frame '
        'is not kept waiting', () async {
      var appCheckStarted = false;

      await bootstrap(
        startFirebase: () => Completer<void>().future,
        startAppCheck: ({androidDebugToken, iosDebugToken}) async =>
            appCheckStarted = true,
        limit: const Duration(milliseconds: 20),
      );

      expect(appCheckStarted, isFalse);
      expect(reported, hasLength(1));
      expect(reported.single.exception, isA<TimeoutException>());
      expect('${reported.single.context}', 'starting Firebase');
    });
  });

  group('a build with its Firebase config:', () {
    test('on Android, Firebase is started and App Check is on with the debug '
        'provider and the Android token', () async {
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: true));

      await bootstrap(
        androidDebugToken: _androidToken,
        iosDebugToken: _iosToken,
      );

      expect(reported, isEmpty);
      expect(firebaseStarted(), isTrue);
      expect(activations, hasLength(1));
      expect(activations.single.app, defaultFirebaseAppName);
      expect(activations.single.androidProvider, 'debug');
      expect(activations.single.debugToken, _androidToken);
    });

    test('on an iPhone, the debug provider and the iOS token', () async {
      onIPhone();
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: true));

      await bootstrap(
        androidDebugToken: _androidToken,
        iosDebugToken: _iosToken,
      );

      expect(reported, isEmpty);
      expect(firebaseStarted(), isTrue);
      expect(activations, hasLength(1));
      expect(activations.single.appleProvider, 'debug');
      expect(activations.single.debugToken, _iosToken);
    });

    test('given no token, as in this test run, the debug provider with none, '
        'so the SDK makes its own', () async {
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: true));

      // No --dart-define reaches a test, so these are the app's own defaults.
      expect(const String.fromEnvironment(androidDebugTokenDefine), isEmpty);
      expect(const String.fromEnvironment(iosDebugTokenDefine), isEmpty);
      await bootstrap();

      expect(reported, isEmpty);
      expect(firebaseStarted(), isTrue);
      expect(activations.single.androidProvider, 'debug');
      expect(activations.single.debugToken, isNull);
    });

    test('App Check failing is reported, without the token, and Firebase '
        'stays started', () async {
      TestFirebaseCoreHostApi.setUp(_NativeFirebase(configured: true));
      nativeAppCheck(fails: true);

      await bootstrap(
        androidDebugToken: _androidToken,
        iosDebugToken: _iosToken,
      );

      expect(firebaseStarted(), isTrue);
      expect(activations.single.debugToken, _androidToken);
      expect(reported, hasLength(1));
      expect('${reported.single.context}', 'starting App Check');
      expect(
        reportOf(reported.single),
        allOf(isNot(contains(_androidToken)), isNot(contains(_iosToken))),
      );
    });
  });
}
