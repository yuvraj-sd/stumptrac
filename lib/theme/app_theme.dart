import 'package:flutter/material.dart';

class AppTheme {
  // ─── Core Background Colors ───
  static const Color scaffoldBg = Color(0xFF121212);
  static const Color cardBg = Color(0xFF1E1E1E);
  static const Color surfaceBg = Color(0xFF2A2A2A);

  // ─── Accent & Primary ───
  static const Color neonGreen = Color(0xFFCCFF00);

  // ─── Cricket Highlight Colors ───
  static const Color crimsonRed = Color(0xFFFF4D4D);
  static const Color electricCyan = Color(0xFF00E5FF);
  static const Color amberOrange = Color(0xFFFFB300);

  // ─── Text Colors ───
  static const Color textWhite = Color(0xFFFFFFFF);
  static const Color textGrey = Color(0xFF9E9E9E);
  static const Color textDarkGrey = Color(0xFF616161);

  // ─── ThemeData ───
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: scaffoldBg,
      primaryColor: neonGreen,
      colorScheme: const ColorScheme.dark(
        primary: neonGreen,
        secondary: neonGreen,
        surface: cardBg,
        onPrimary: scaffoldBg,
        onSecondary: scaffoldBg,
        onSurface: textWhite,
      ),
      cardColor: cardBg,
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: textWhite,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textWhite,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
        iconTheme: IconThemeData(color: textWhite),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: cardBg,
        selectedItemColor: neonGreen,
        unselectedItemColor: textGrey,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        unselectedLabelStyle: TextStyle(fontSize: 11),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: neonGreen,
        foregroundColor: scaffoldBg,
        elevation: 8,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceBg,
        selectedColor: neonGreen,
        labelStyle: const TextStyle(color: textWhite, fontSize: 13),
        secondaryLabelStyle: const TextStyle(color: scaffoldBg, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: neonGreen, width: 1.5),
        ),
        labelStyle: const TextStyle(color: textGrey),
        hintStyle: const TextStyle(color: textDarkGrey),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: neonGreen,
          foregroundColor: scaffoldBg,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.8),
          elevation: 4,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: neonGreen),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(color: textWhite, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerColor: surfaceBg,
      iconTheme: const IconThemeData(color: textWhite),
    );
  }

  // ─── Text Styles ───
  static const TextStyle headingLarge = TextStyle(
    color: textWhite,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.0,
  );

  static const TextStyle headingMedium = TextStyle(
    color: textWhite,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle headingSmall = TextStyle(
    color: textWhite,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle bodyText = TextStyle(
    color: textWhite,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle caption = TextStyle(
    color: textGrey,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle statValue = TextStyle(
    color: textWhite,
    fontSize: 22,
    fontWeight: FontWeight.w800,
  );

  // ─── Cricket-specific styled text ───
  static const TextStyle wicketText = TextStyle(
    color: crimsonRed,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle boundaryText = TextStyle(
    color: electricCyan,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle extraText = TextStyle(
    color: amberOrange,
    fontWeight: FontWeight.w700,
  );
}
