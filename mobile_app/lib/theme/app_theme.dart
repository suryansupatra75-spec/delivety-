import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// Core color tokens from DropJet Design System.
class DropJetColors {
  DropJetColors._();

  static const Color primary = Color(0xFF4F46E5); // Electric Indigo
  static const Color primaryLight = Color(0xFF818CF8);
  static const Color primaryDark = Color(0xFF3730A3);
  static const Color primaryTint = Color(0xFFEEF2FF);

  static const Color accent = Color(0xFFF59E0B); // Signal Amber
  static const Color accentSoft = Color(0xFFFEF3C7);

  static const Color deepSlate = Color(0xFF0F172A);
  static const Color slateMuted = Color(0xFF64748B);
  static const Color surface = Color(0xFFF8FAFC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);

  static const Color success = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFD1FAE5);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerSoft = Color(0xFFFEE2E2);
}

/// Reusable text styles including tabular numerals for fares, ETAs, and OTPs.
class DropJetTextStyles {
  DropJetTextStyles._();

  static const TextStyle fareTabular = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    color: DropJetColors.deepSlate,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle etaTabular = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: DropJetColors.slateMuted,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle otpDisplay = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: 4,
    color: DropJetColors.deepSlate,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Material 3 theme configuration for DropJet.
class DropJetTheme {
  DropJetTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: DropJetColors.primary,
      brightness: Brightness.light,
      primary: DropJetColors.primary,
      onPrimary: Colors.white,
      secondary: DropJetColors.accent,
      onSecondary: DropJetColors.deepSlate,
      surface: DropJetColors.surface,
      onSurface: DropJetColors.deepSlate,
      error: DropJetColors.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: DropJetColors.surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: DropJetColors.card,
        foregroundColor: DropJetColors.deepSlate,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: DropJetColors.deepSlate,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: DropJetColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: DropJetColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DropJetColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 54),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: DropJetColors.primary,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: DropJetColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DropJetColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: DropJetColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: DropJetColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: DropJetColors.primary, width: 1.5),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: DropJetColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
