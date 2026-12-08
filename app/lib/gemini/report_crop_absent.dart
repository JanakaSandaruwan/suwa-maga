import 'dart:typed_data';

/// Stands in for the app's `ReportCrop` (`lib/report/report_crop.dart`) where
/// there is no Flutter engine: under plain `dart run`, which is how
/// `tools/eval` and the probe in `test/gemini/` run.
///
/// **Why it exists.** A report request may be built from a `ReportCrop` and
/// nothing else, so `request_builder.dart` has to name that type. The real
/// one is made by the crop function alone, and that function draws with
/// `dart:ui`, which only the engine has: a file that imports it does not
/// compile for plain Dart. `request_builder.dart` has to stay plain Dart, for
/// `tools/eval`. So it imports the real type everywhere but there:
///
///     import '../report/report_crop.dart'
///         if (dart.library.mirrors) 'report_crop_absent.dart'
///         show ReportCrop;
///
/// **Why the test is for `dart:mirrors`, of all libraries.** The test wanted
/// is "there is no `dart:ui`", and an import cannot ask that: it can only
/// ask whether a library is there. Asking for `dart:ui` and making this file
/// the default does not work either: the analyzer takes the default
/// whatever the platform, and would then check every caller in the app
/// against this stand-in. So the real type has to be the default, and this
/// file chosen by a library that plain `dart run` has and Flutter has not.
/// `dart:mirrors` is that library.
///
/// Seen on 8 Dec 2026 with the SDK the app is built with: under `dart run`
/// the import takes this file, and a script that imports
/// `request_builder.dart` compiles; under `flutter test` and in the analyzer
/// it takes the real type. If a later SDK changes which of them has
/// `dart:mirrors`, the failure is loud and in one place: plain `dart run`
/// stops compiling for want of `dart:ui`. The app is not affected either
/// way: there the import can only ever take the real type or fail to
/// compile.
///
/// **Nothing can make one of these.** The class is abstract, so it has no
/// instance, and final, so no other file can give it one. Where there is no
/// engine there is therefore no crop, and `RequestBuilder.buildReport`
/// cannot be called at all. Without the crop function no report request
/// exists, on either platform.
abstract final class ReportCrop {
  /// As the real type has it. Never sent from here: there is no crop to send.
  static const mimeType = 'image/jpeg';

  Uint8List get bytes;
}
