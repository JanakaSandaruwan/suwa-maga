import 'package:go_router/go_router.dart';

import '../features/assessment/check_screen.dart';
import '../features/assessment/home_screen.dart';
import '../features/assessment/question_screen.dart';
import '../features/directory/directory_screen.dart';
import '../features/emergency/emergency_screen.dart';
import '../features/language/language_screen.dart';
import '../features/onboarding/profile_screen.dart';
import '../features/onboarding/sign_in_screen.dart';
import '../features/outcome/outcome_screen.dart';
import '../features/tips/tips_screen.dart';
import 'routes.dart';

/// The app's routes. Each screen class lives in the folder of the task that
/// builds it (docs/workflow.md). Change this file only in a `contract-change`
/// PR; screens change inside their own folders.
GoRouter createRouter({String initialLocation = Routes.home}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(path: Routes.language, builder: (_, _) => const LanguageScreen()),
    GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
    GoRoute(path: Routes.profile, builder: (_, _) => const ProfileScreen()),
    GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
    GoRoute(path: Routes.question, builder: (_, _) => const QuestionScreen()),
    GoRoute(path: Routes.check, builder: (_, _) => const CheckScreen()),
    GoRoute(path: Routes.outcome, builder: (_, _) => const OutcomeScreen()),
    GoRoute(path: Routes.emergency, builder: (_, _) => const EmergencyScreen()),
    GoRoute(path: Routes.tips, builder: (_, _) => const TipsScreen()),
    GoRoute(path: Routes.directory, builder: (_, _) => const DirectoryScreen()),
  ],
);
