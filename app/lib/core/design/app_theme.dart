import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

ThemeData buildAppTheme(
  Brightness brightness, {
  bool useGoogleFonts = true,
}) {
  final colors = brightness == Brightness.dark
      ? AppThemeColors.dark
      : AppThemeColors.light;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: brightness,
    ).copyWith(
      primary: colors.accent,
      secondary: colors.control,
      surface: colors.surfaceStrong,
      error: colors.critical,
      onPrimary: colors.surfaceStrong,
      onSecondary: colors.surfaceStrong,
      onSurface: colors.text,
      onError: colors.surfaceStrong,
    ),
  );

  TextStyle manrope({
    required double fontSize,
    required double height,
    required Color color,
    FontWeight? fontWeight,
    double? letterSpacing,
  }) {
    if (!useGoogleFonts) {
      return TextStyle(
        fontSize: fontSize,
        height: height,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.manrope(
      fontSize: fontSize,
      height: height,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  TextStyle fraunces({
    required double fontSize,
    required double height,
    required Color color,
    FontWeight? fontWeight,
    double? letterSpacing,
  }) {
    if (!useGoogleFonts) {
      return TextStyle(
        fontSize: fontSize,
        height: height,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.fraunces(
      fontSize: fontSize,
      height: height,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  final baseTextTheme = useGoogleFonts
      ? GoogleFonts.manropeTextTheme(base.textTheme)
      : base.textTheme;
  final textTheme = baseTextTheme.copyWith(
    displaySmall: fraunces(
      fontSize: 36,
      height: 1.02,
      fontWeight: FontWeight.w700,
      color: colors.text,
      letterSpacing: 0,
    ),
    headlineMedium: fraunces(
      fontSize: 28,
      height: 1.05,
      fontWeight: FontWeight.w700,
      color: colors.text,
      letterSpacing: 0,
    ),
    titleLarge: fraunces(
      fontSize: 22,
      height: 1.1,
      fontWeight: FontWeight.w700,
      color: colors.text,
    ),
    titleMedium: manrope(
      fontSize: 17,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: colors.text,
    ),
    bodyLarge: manrope(
      fontSize: 16,
      height: 1.5,
      color: colors.text,
    ),
    bodyMedium: manrope(
      fontSize: 14,
      height: 1.45,
      color: colors.textSoft,
    ),
    labelLarge: manrope(
      fontSize: 13,
      height: 1.2,
      fontWeight: FontWeight.w800,
      color: colors.text,
    ),
    labelMedium: manrope(
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w900,
      color: colors.textSoft,
      letterSpacing: 1.2,
    ),
  );

  return base.copyWith(
    scaffoldBackgroundColor: colors.bgBottom,
    textTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[colors],
    canvasColor: colors.device,
    cardColor: colors.surface,
    dividerColor: colors.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.fieldFill,
      hintStyle: TextStyle(color: colors.textSoft),
      labelStyle: TextStyle(color: colors.textSoft),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: colors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: colors.accent),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: BorderSide(color: colors.line),
      ),
    ),
    iconTheme: IconThemeData(color: colors.textSoft),
    splashFactory: InkRipple.splashFactory,
  );
}

ThemeData buildLightAppTheme({bool useGoogleFonts = true}) =>
    buildAppTheme(Brightness.light, useGoogleFonts: useGoogleFonts);

ThemeData buildDarkAppTheme({bool useGoogleFonts = true}) =>
    buildAppTheme(Brightness.dark, useGoogleFonts: useGoogleFonts);
