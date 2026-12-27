import 'package:flutter/material.dart';

/// Tokyo Night Deep (High-Contrast) design tokens for Pluse Studio.
class TokyoNightColors {
  const TokyoNightColors._();

  static const Color bgDark = Color(0xFF0C0E14);
  static const Color bg = Color(0xFF11131C);
  static const Color surface = Color(0xFF161925);
  static const Color surfaceElevated = Color(0xFF1D2130);
  static const Color selection = Color(0xFF253256);
  static const Color border = Color(0xFF282E44);
  static const Color borderStrong = Color(0xFF3E4666);

  static const Color fg = Color(0xFFE4E8F7);
  static const Color fgMuted = Color(0xFFB8C2E0);
  static const Color comment = Color(0xFF747FA6);

  static const Color blue = Color(0xFF82AAFF);
  static const Color cyan = Color(0xFF89DDFF);
  static const Color purple = Color(0xFFC792EA);
  static const Color green = Color(0xFFA9DC76);
  static const Color teal = Color(0xFF73DACA);
  static const Color yellow = Color(0xFFFFD166);
  static const Color orange = Color(0xFFFF9E64);
  static const Color red = Color(0xFFFF757F);
}

ThemeData buildTokyoNightTheme() {
  const colorScheme = ColorScheme.dark(
    primary: TokyoNightColors.blue,
    onPrimary: TokyoNightColors.bgDark,
    secondary: TokyoNightColors.purple,
    onSecondary: TokyoNightColors.bgDark,
    tertiary: TokyoNightColors.green,
    surface: TokyoNightColors.surface,
    onSurface: TokyoNightColors.fg,
    error: TokyoNightColors.red,
    onError: TokyoNightColors.bgDark,
    outline: TokyoNightColors.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: TokyoNightColors.bg,
    canvasColor: TokyoNightColors.bgDark,
    dividerColor: TokyoNightColors.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: TokyoNightColors.surface,
      foregroundColor: TokyoNightColors.fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: TokyoNightColors.fg,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: TokyoNightColors.surfaceElevated,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: TokyoNightColors.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: TokyoNightColors.bgDark,
      indicatorColor: TokyoNightColors.selection,
      height: 52,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? TokyoNightColors.blue : TokyoNightColors.comment,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 20,
          color: selected ? TokyoNightColors.blue : TokyoNightColors.comment,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TokyoNightColors.bgDark,
      hintStyle: const TextStyle(color: TokyoNightColors.comment, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TokyoNightColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TokyoNightColors.blue, width: 1.4),
      ),
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(color: TokyoNightColors.fg, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(color: TokyoNightColors.fg, fontWeight: FontWeight.w600, fontSize: 15),
      bodyMedium: TextStyle(color: TokyoNightColors.fg, fontSize: 13.5),
      bodySmall: TextStyle(color: TokyoNightColors.fgMuted, fontSize: 12),
      labelSmall: TextStyle(color: TokyoNightColors.comment, fontSize: 11),
    ),
  );
}
