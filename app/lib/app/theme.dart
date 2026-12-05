import 'package:material_ui/material_ui.dart';

/// Colours from design/m1-app-ui.html. Urgency is never carried by colour
/// alone (Q8): pair these with a word and an icon.
abstract final class AppColors {
  static const primary = Color(0xFF15605E);
  static const emergency = Color(0xFFA8321A);
  static const emergencyDark = Color(0xFF8C2A15);
  static const today = Color(0xFF8A5200);
  static const todaySurface = Color(0xFFFDF4E3);
  static const ink = Color(0xFF1A1715);
  static const muted = Color(0xFF6B6560);
  static const border = Color(0xFFE3DFDA);
  static const background = Color(0xFFFAF9F7);
  static const card = Color(0xFFFFFFFF);
}

/// Smallest tap target (Q7).
const double minTapTarget = 48;

/// Bundled so Sinhala and Tamil render the same on every phone (L1).
const List<String> scriptFonts = ['NotoSansSinhala', 'NotoSansTamil'];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    error: AppColors.emergency,
    surface: AppColors.card,
    onSurface: AppColors.ink,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonSize = Size(minTapTarget, 56);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamilyFallback: scriptFonts,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize, shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(minTapTarget, minTapTarget),
      ),
    ),
  );
}
