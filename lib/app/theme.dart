import 'package:flutter/material.dart';

class Palette {
  static const bg = Color(0xFF12100F);
  static const surface = Color(0xFF1A1715);
  static const surfaceRaised = Color(0xFF221E1B);
  static const textPrimary = Color(0xFFE8E1D6);
  static const textSecondary = Color(0xFFA79C8C);
  static const textMuted = Color(0xFF6F6659);
  static const line = Color(0xFF2A2521);
  static const accent = Color(0xFFB9924F);
  static const accentDim = Color(0xFF6B5330);
}

class AppTheme {
  static const fontFamily = 'HamsSans';
  static ThemeData build() {
    const base = ColorScheme.dark(
      primary: Palette.accent,
      onPrimary: Palette.bg,
      secondary: Palette.accent,
      surface: Palette.surface,
      onSurface: Palette.textPrimary,
      error: Color(0xFFB3564B),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      brightness: Brightness.dark,
      colorScheme: base,
      scaffoldBackgroundColor: Palette.bg,
      canvasColor: Palette.bg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: Palette.line,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Palette.textPrimary,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: Palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.2,
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
            color: Palette.textPrimary,
            fontSize: 26,
            height: 1.5,
            fontWeight: FontWeight.w400),
        titleMedium: TextStyle(
            color: Palette.textPrimary,
            fontSize: 17,
            height: 1.6,
            fontWeight: FontWeight.w400),
        bodyMedium:
            TextStyle(color: Palette.textSecondary, fontSize: 15, height: 1.7),
        bodySmall:
            TextStyle(color: Palette.textMuted, fontSize: 13, height: 1.4),
        labelSmall: TextStyle(
            color: Palette.textMuted, fontSize: 12, letterSpacing: 0.6),
      ).apply(fontFamily: fontFamily),
      listTileTheme: const ListTileThemeData(
        iconColor: Palette.textSecondary,
        textColor: Palette.textPrimary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }

  static const fade = Duration(milliseconds: 320);
}
