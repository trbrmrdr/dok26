import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppTokens.accent,
      brightness: Brightness.light,
    ),
  );

  final textTheme = GoogleFonts.manropeTextTheme(base.textTheme).copyWith(
    displaySmall: GoogleFonts.fraunces(
      fontSize: 36,
      height: 1.02,
      fontWeight: FontWeight.w700,
      color: AppTokens.text,
      letterSpacing: -1.4,
    ),
    headlineMedium: GoogleFonts.fraunces(
      fontSize: 28,
      height: 1.05,
      fontWeight: FontWeight.w700,
      color: AppTokens.text,
      letterSpacing: -0.8,
    ),
    titleLarge: GoogleFonts.fraunces(
      fontSize: 22,
      height: 1.1,
      fontWeight: FontWeight.w700,
      color: AppTokens.text,
    ),
    titleMedium: GoogleFonts.manrope(
      fontSize: 17,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: AppTokens.text,
    ),
    bodyLarge: GoogleFonts.manrope(
      fontSize: 16,
      height: 1.5,
      color: AppTokens.text,
    ),
    bodyMedium: GoogleFonts.manrope(
      fontSize: 14,
      height: 1.45,
      color: AppTokens.textSoft,
    ),
    labelLarge: GoogleFonts.manrope(
      fontSize: 13,
      height: 1.2,
      fontWeight: FontWeight.w800,
      color: AppTokens.text,
    ),
    labelMedium: GoogleFonts.manrope(
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w900,
      color: AppTokens.textSoft,
      letterSpacing: 1.2,
    ),
  );

  return base.copyWith(
    scaffoldBackgroundColor: AppTokens.bgBottom,
    textTheme: textTheme,
    splashFactory: InkRipple.splashFactory,
  );
}
