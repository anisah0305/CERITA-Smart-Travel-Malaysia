import 'package:flutter/material.dart';

class TravelColors {
  static const background = Color(0xFF07121F);
  static const background2 = Color(0xFF0D1B2A);

  static const card = Color(0xFF10273A);
  static const field = Color(0xFF153248);

  static const mint = Color(0xFF59F0D0);
  static const turquoise = Color(0xFF2ED3FF);
  static const accentPurple = Color(0xFF7C5CFF);

  static const muted = Color(0xFFA8BDC9);
  static const white = Color(0xFFF7FBFF);
  static const coral = Color(0xFFFFB38A);
  static const border = Color(0xFF2C4B63);
}

class TravelTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: TravelColors.mint,
      secondary: TravelColors.turquoise,
      surface: TravelColors.card,
      onPrimary: TravelColors.background,
      onSurface: TravelColors.white,
      error: Color(0xFFFF959E),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: TravelColors.background,
      colorScheme: scheme,
      textSelectionTheme: const TextSelectionThemeData(cursorColor: TravelColors.mint),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: TravelColors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF214A56),
        contentTextStyle: const TextStyle(color: TravelColors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TravelColors.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 19),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: TravelColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: TravelColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: TravelColors.mint, width: 1.7),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFFF959E)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFFF959E), width: 1.5),
        ),
        labelStyle: const TextStyle(color: TravelColors.muted),
        hintStyle: TextStyle(color: TravelColors.muted.withOpacity(.8)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TravelColors.mint,
          foregroundColor: TravelColors.background,
          elevation: 0,
          minimumSize: const Size.fromHeight(58),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
        ),
      ),
    );
  }
}
