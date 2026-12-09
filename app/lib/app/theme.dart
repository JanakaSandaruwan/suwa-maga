import 'package:material_ui/material_ui.dart';

/// Colours from design/m1-app-ui.html. Urgency is never carried by colour
/// alone (Q8): pair these with a word and an icon. Red ([emergency]) is the
/// emergency's colour alone: nothing else, sign-out included, uses it.
abstract final class AppColors {
  static const primary = Color(0xFF15605E);
  static const emergency = Color(0xFFA8321A);
  static const emergencyDark = Color(0xFF8C2A15);
  static const today = Color(0xFF8A5200);
  static const todaySurface = Color(0xFFFDF4E3);
  static const ink = Color(0xFF1A1715);
  static const muted = Color(0xFF6B6560);
  static const border = Color(0xFFE3DFDA);
  static const background = Color(0xFFF6F4F1);
  static const card = Color(0xFFFFFFFF);

  /// A light tint of [primary], behind icons in round badges (#219).
  static const primarySurface = Color(0xFFE3EFEE);

  /// The soft shadow under cards (#219).
  static const shadow = Color(0x141A1715);
}

/// Smallest tap target (Q7).
const double minTapTarget = 48;

/// The corner radius of cards, banners and grouped rows (#219).
const double cardRadius = 20;

/// The corner radius of buttons and fields (#219).
const double controlRadius = 16;

/// Bundled so Sinhala and Tamil render the same on every phone (L1).
const List<String> scriptFonts = ['NotoSansSinhala', 'NotoSansTamil'];

/// The soft shadow cards sit on (#219).
const List<BoxShadow> cardShadow = [
  BoxShadow(color: AppColors.shadow, blurRadius: 18, offset: Offset(0, 6)),
];

/// The look of a card: white, round, a hairline edge and a soft shadow
/// (#219). [border] and [color] change the edge and the fill, for a card
/// that stands out.
BoxDecoration cardDecoration({
  Color color = AppColors.card,
  Color border = AppColors.border,
  double borderWidth = 1,
  bool shadow = true,
}) => BoxDecoration(
  color: color,
  border: Border.all(color: border, width: borderWidth),
  borderRadius: BorderRadius.circular(cardRadius),
  boxShadow: shadow ? cardShadow : null,
);

/// A round badge with [icon] on a tint of [color] (#219).
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.color = AppColors.primary,
    this.surface = AppColors.primarySurface,
    this.size = 40,
  });

  final IconData icon;
  final Color color;
  final Color surface;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: surface, shape: BoxShape.circle),
    child: Icon(icon, color: color, size: size * 0.55),
  );
}

/// Rows in one card, with a hairline between each (#219).
class GroupedCard extends StatelessWidget {
  const GroupedCard({super.key, required this.children, this.indent = 66});

  final List<Widget> children;

  /// Where the hairline between rows starts.
  final double indent;

  @override
  Widget build(BuildContext context) => Container(
    decoration: cardDecoration(),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) Divider(indent: indent),
            child,
          ],
        ],
      ),
    ),
  );
}

/// A row of a [GroupedCard]: a badge, a label and a chevron (#219).
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.primary,
    this.surface = AppColors.primarySurface,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color surface;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
        child: Row(
          children: [
            IconBadge(icon, color: color, surface: surface, size: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    error: AppColors.emergency,
    surface: AppColors.card,
    onSurface: AppColors.ink,
  );
  final control = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(controlRadius),
  );
  const buttonSize = Size(minTapTarget, 56);
  const buttonText = TextStyle(fontWeight: FontWeight.w600);
  final base = ThemeData(colorScheme: scheme);
  final text = base.textTheme;
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(controlRadius),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamilyFallback: scriptFonts,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: AppColors.ink,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: text.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: control,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: control,
        backgroundColor: AppColors.card,
        side: const BorderSide(color: AppColors.border),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(minTapTarget, minTapTarget),
        shape: control,
        textStyle: buttonText,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: field(AppColors.border),
      enabledBorder: field(AppColors.border),
      focusedBorder: field(AppColors.primary, 2),
      errorBorder: field(AppColors.emergency),
      focusedErrorBorder: field(AppColors.emergency, 2),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: const BorderSide(color: AppColors.border),
      labelStyle: const TextStyle(fontWeight: FontWeight.w500),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(controlRadius),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
