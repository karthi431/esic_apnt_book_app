import 'package:flutter/material.dart';

class EsicColors {
  static const Color primaryMaroon = Color(0xFF80091B);
  static const Color primaryMaroonLight = Color(0xFFF2E6E8);
  static const Color primaryMaroonSoft = Color(0xFFFAF5F6);
  static const Color primaryMaroonDisabled = Color(0xFFD9A1A8);

  static const Color scaffoldBg = Color(0xFFF7F7F8);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color inputFill = Color(0xFFF0F0F0);
  static const Color inputDisabledFill = Color(0xFFEDEDEE);

  static const Color textDark = Color(0xFF222222);
  static const Color textPrimary = Color(0xFF303030);
  static const Color textSecondary = Color(0xFF707070);
  static const Color textMuted = Color(0xFF9A9A9A);
  static const Color borderLight = Color(0xFFE5E5E5);

  // Slot & Legend colors (matching screenshot 4)
  static const Color slotAvailable = Color(0xFFACEBBB);
  static const Color slotSelected = Color(0xFFF9CDB9);
  static const Color slotBooked = Color(0xFFF7A3A4);
  static const Color slotNA = Color(0xFFD9D9D9);

  // Status badge colors
  static const Color verifiedBg = Color(0xFFE6F8EC);
  static const Color verifiedText = Color(0xFF157A36);
  static const Color verifiedBorder = Color(0xFFB5E7C6);

  static const Color notVerifiedBg = Color(0xFFFEECEC);
  static const Color notVerifiedText = Color(0xFFC62828);
  static const Color notVerifiedBorder = Color(0xFFF8C5C5);

  static const Color pendingBg = Color(0xFFFFF6E5);
  static const Color pendingText = Color(0xFFB45309);
  static const Color pendingBorder = Color(0xFFFDE0A8);

  static const Color toastSuccessBg = Color(0xFF1B7A3D);
  static const Color toastErrorBg = Color(0xFFB71C1C);
}

class EsicTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Montserrat',
      scaffoldBackgroundColor: EsicColors.scaffoldBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: EsicColors.primaryMaroon,
        primary: EsicColors.primaryMaroon,
        surface: EsicColors.cardBg,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: EsicColors.scaffoldBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: EsicColors.textDark),
        titleTextStyle: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: EsicColors.textDark,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return EsicColors.primaryMaroon;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: EsicColors.textPrimary, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}
