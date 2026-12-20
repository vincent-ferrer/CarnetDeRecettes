import 'package:material_ui/material_ui.dart';

/// Polices à empattements disponibles de série (titres, style « livre de cuisine »).
const String kSerif = 'Georgia';
const List<String> kSerifFallback = ['Times New Roman', 'serif'];

/// Palette de l'application (crème, sauge, argile), en clair et en sombre.
class AppColors {
  const AppColors({
    required this.bg,
    required this.card,
    required this.glassBorder,
    required this.ink,
    required this.muted,
    required this.sage,
    required this.sageDark,
    required this.clay,
    required this.line,
    required this.onSage,
  });

  final Color bg;
  final Color card;
  final Color glassBorder;
  final Color ink;
  final Color muted;
  final Color sage;
  final Color sageDark;
  final Color clay;
  final Color line;
  final Color onSage;

  static const AppColors light = AppColors(
    bg: Color(0xFFF7F0E4),
    card: Color(0xC7FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    ink: Color(0xFF2B2A26),
    muted: Color(0xFF6B685F),
    sage: Color(0xFF5F7A5A),
    sageDark: Color(0xFF3F5A3B),
    clay: Color(0xFFB8704F),
    line: Color(0xFFEAE6DC),
    onSage: Color(0xFFFFFFFF),
  );

  static const AppColors dark = AppColors(
    bg: Color(0xFF1E1D1A),
    card: Color(0xB834322D),
    glassBorder: Color(0x24FFFFFF),
    ink: Color(0xFFF1EEE6),
    muted: Color(0xFFA9A59A),
    sage: Color(0xFF8FAE88),
    sageDark: Color(0xFFBFD6B8),
    clay: Color(0xFFD18A66),
    line: Color(0xFF3A3833),
    onSage: Color(0xFF1E1D1A),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

TextStyle serifStyle(BuildContext context, double size, {FontWeight weight = FontWeight.w600, Color? color}) {
  return TextStyle(
    fontFamily: kSerif,
    fontFamilyFallback: kSerifFallback,
    fontSize: size,
    fontWeight: weight,
    color: color ?? AppColors.of(context).ink,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme.fromSeed(seedColor: c.sage, brightness: brightness).copyWith(
    primary: c.sage,
    onPrimary: c.onSage,
    surface: c.bg,
    onSurface: c.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
  );
}
