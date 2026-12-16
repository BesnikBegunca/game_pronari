import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const ink = Color(0xFF0F1720);
  static const surface = Color(0xFF18222E);
  static const surface2 = Color(0xFF24313F);
  static const line = Color(0xFF273444);
  static const text = Color(0xFFF3F5F7);
  static const muted = Color(0xFF9AA8B8);
  static const soft = Color(0xFFC3CDD8);
  static const gold = Color(0xFFF2B544);
  static const paper = Color(0xFFF7F3EA);
  static const paperInk = Color(0xFF141B24);
  static const green = Color(0xFF4FD1A5);
  static const red = Color(0xFFFF6B6B);

  static const groups = [
    Color(0xFF8B5A3C),
    Color(0xFF7CC6E8),
    Color(0xFFD9488F),
    Color(0xFFF08A2C),
    Color(0xFFE0413A),
    Color(0xFFF5D33F),
    Color(0xFF2FA866),
    Color(0xFF2D5BD6),
  ];

  static const players = [
    Color(0xFFF2B544),
    Color(0xFF4FD1C5),
    Color(0xFFFF8A80),
    Color(0xFFA78BFA),
    Color(0xFF7FD36B),
    Color(0xFFFF9F43),
  ];
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final text = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: AppColors.text,
    displayColor: AppColors.text,
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.ink,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.paperInk,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      secondary: Color(0xFF7CC6E8),
    ),
    textTheme: text,
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.ink, elevation: 0, centerTitle: false),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.paperInk,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Color(0xFF3A4A5C)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.surface, showDragHandle: true),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

TextStyle displayFont(double size, {Color color = AppColors.text, FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.spaceGrotesk(fontSize: size, fontWeight: weight, color: color, letterSpacing: -0.5);

String euro(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${v < 0 ? '−' : ''}€$b';
}
