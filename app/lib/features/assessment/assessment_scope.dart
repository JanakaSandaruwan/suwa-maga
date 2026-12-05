import 'package:material_ui/material_ui.dart';

import 'assessment_models.dart';

/// What the assessment flow (T17) gives the router's [HomeScreen],
/// [QuestionScreen] and [CheckScreen]. The flow implements it, notifies when
/// any model changes, and puts an [AssessmentScope] above the app. A null
/// model leaves that route on its T02 placeholder.
abstract interface class AssessmentDriver implements Listenable {
  HomeModel? get home;
  QuestionModel? get question;
  CheckModel? get check;
}

/// Makes the [AssessmentDriver] available to the assessment screens, so the
/// router keeps building them with const constructors.
class AssessmentScope extends InheritedNotifier<AssessmentDriver> {
  const AssessmentScope({
    super.key,
    required AssessmentDriver driver,
    required super.child,
  }) : super(notifier: driver);

  /// The driver above [context], or null when no flow is wired in.
  static AssessmentDriver? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AssessmentScope>()?.notifier;
}
