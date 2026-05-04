import 'package:flutter/material.dart';

@immutable
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  const AppThemeColors({
    required this.bgTop,
    required this.bgBottom,
    required this.device,
    required this.surface,
    required this.surfaceStrong,
    required this.surfaceMuted,
    required this.surfaceSuccess,
    required this.surfaceDanger,
    required this.text,
    required this.textSoft,
    required this.line,
    required this.lineStrong,
    required this.accent,
    required this.accentSoft,
    required this.control,
    required this.controlSoft,
    required this.trust,
    required this.trustSoft,
    required this.signal,
    required this.signalSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.critical,
    required this.criticalSoft,
    required this.panelShadow,
    required this.shellBorder,
    required this.fieldFill,
    required this.navBackground,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color device;
  final Color surface;
  final Color surfaceStrong;
  final Color surfaceMuted;
  final Color surfaceSuccess;
  final Color surfaceDanger;
  final Color text;
  final Color textSoft;
  final Color line;
  final Color lineStrong;
  final Color accent;
  final Color accentSoft;
  final Color control;
  final Color controlSoft;
  final Color trust;
  final Color trustSoft;
  final Color signal;
  final Color signalSoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color critical;
  final Color criticalSoft;
  final Color panelShadow;
  final Color shellBorder;
  final Color fieldFill;
  final Color navBackground;

  static const AppThemeColors light = AppThemeColors(
    bgTop: Color(0xFFF5EFE7),
    bgBottom: Color(0xFFE8DDD2),
    device: Color(0xFFF8F3ED),
    surface: Color(0xEDFFFBF6),
    surfaceStrong: Color(0xFFFFFDFA),
    surfaceMuted: Color(0xE5F4EEE8),
    surfaceSuccess: Color(0xEBE8F0EC),
    surfaceDanger: Color(0xEFF7EBE8),
    text: Color(0xFF172229),
    textSoft: Color(0xFF66737A),
    line: Color(0x14172229),
    lineStrong: Color(0x24172229),
    accent: Color(0xFF3C6660),
    accentSoft: Color(0x1F3C6660),
    control: Color(0xFF516B7B),
    controlSoft: Color(0x1F516B7B),
    trust: Color(0xFF8A6A53),
    trustSoft: Color(0x1F8A6A53),
    signal: Color(0xFFA55346),
    signalSoft: Color(0x24A55346),
    success: Color(0xFF46725F),
    successSoft: Color(0x1F46725F),
    warning: Color(0xFFAE6E44),
    warningSoft: Color(0x1FAE6E44),
    critical: Color(0xFFA55346),
    criticalSoft: Color(0x1FA55346),
    panelShadow: Color(0x172F2923),
    shellBorder: Color(0xBFFFFFFF),
    fieldFill: Color(0xC7FFFFFF),
    navBackground: Color(0xD1FFFFFF),
  );

  static const AppThemeColors dark = AppThemeColors(
    bgTop: Color(0xFF1B1D1A),
    bgBottom: Color(0xFF0F1211),
    device: Color(0xFF151917),
    surface: Color(0xF01D2421),
    surfaceStrong: Color(0xFF252C29),
    surfaceMuted: Color(0xE51A201E),
    surfaceSuccess: Color(0xEB1B2A24),
    surfaceDanger: Color(0xEF2D201D),
    text: Color(0xFFF2F5F1),
    textSoft: Color(0xFFA8B4AD),
    line: Color(0x29FFFFFF),
    lineStrong: Color(0x40FFFFFF),
    accent: Color(0xFF78B8A9),
    accentSoft: Color(0x3378B8A9),
    control: Color(0xFF92B5C1),
    controlSoft: Color(0x3392B5C1),
    trust: Color(0xFFD0A77D),
    trustSoft: Color(0x33D0A77D),
    signal: Color(0xFFE18072),
    signalSoft: Color(0x3DE18072),
    success: Color(0xFF7EC39B),
    successSoft: Color(0x337EC39B),
    warning: Color(0xFFE3A15E),
    warningSoft: Color(0x33E3A15E),
    critical: Color(0xFFFF8C7C),
    criticalSoft: Color(0x33FF8C7C),
    panelShadow: Color(0x66000000),
    shellBorder: Color(0x26FFFFFF),
    fieldFill: Color(0xB3242B28),
    navBackground: Color(0xE61B211F),
  );

  @override
  AppThemeColors copyWith({
    Color? bgTop,
    Color? bgBottom,
    Color? device,
    Color? surface,
    Color? surfaceStrong,
    Color? surfaceMuted,
    Color? surfaceSuccess,
    Color? surfaceDanger,
    Color? text,
    Color? textSoft,
    Color? line,
    Color? lineStrong,
    Color? accent,
    Color? accentSoft,
    Color? control,
    Color? controlSoft,
    Color? trust,
    Color? trustSoft,
    Color? signal,
    Color? signalSoft,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? critical,
    Color? criticalSoft,
    Color? panelShadow,
    Color? shellBorder,
    Color? fieldFill,
    Color? navBackground,
  }) {
    return AppThemeColors(
      bgTop: bgTop ?? this.bgTop,
      bgBottom: bgBottom ?? this.bgBottom,
      device: device ?? this.device,
      surface: surface ?? this.surface,
      surfaceStrong: surfaceStrong ?? this.surfaceStrong,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceSuccess: surfaceSuccess ?? this.surfaceSuccess,
      surfaceDanger: surfaceDanger ?? this.surfaceDanger,
      text: text ?? this.text,
      textSoft: textSoft ?? this.textSoft,
      line: line ?? this.line,
      lineStrong: lineStrong ?? this.lineStrong,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      control: control ?? this.control,
      controlSoft: controlSoft ?? this.controlSoft,
      trust: trust ?? this.trust,
      trustSoft: trustSoft ?? this.trustSoft,
      signal: signal ?? this.signal,
      signalSoft: signalSoft ?? this.signalSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      critical: critical ?? this.critical,
      criticalSoft: criticalSoft ?? this.criticalSoft,
      panelShadow: panelShadow ?? this.panelShadow,
      shellBorder: shellBorder ?? this.shellBorder,
      fieldFill: fieldFill ?? this.fieldFill,
      navBackground: navBackground ?? this.navBackground,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) {
      return this;
    }
    Color mix(Color left, Color right) => Color.lerp(left, right, t) ?? left;
    return AppThemeColors(
      bgTop: mix(bgTop, other.bgTop),
      bgBottom: mix(bgBottom, other.bgBottom),
      device: mix(device, other.device),
      surface: mix(surface, other.surface),
      surfaceStrong: mix(surfaceStrong, other.surfaceStrong),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      surfaceSuccess: mix(surfaceSuccess, other.surfaceSuccess),
      surfaceDanger: mix(surfaceDanger, other.surfaceDanger),
      text: mix(text, other.text),
      textSoft: mix(textSoft, other.textSoft),
      line: mix(line, other.line),
      lineStrong: mix(lineStrong, other.lineStrong),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      control: mix(control, other.control),
      controlSoft: mix(controlSoft, other.controlSoft),
      trust: mix(trust, other.trust),
      trustSoft: mix(trustSoft, other.trustSoft),
      signal: mix(signal, other.signal),
      signalSoft: mix(signalSoft, other.signalSoft),
      success: mix(success, other.success),
      successSoft: mix(successSoft, other.successSoft),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      critical: mix(critical, other.critical),
      criticalSoft: mix(criticalSoft, other.criticalSoft),
      panelShadow: mix(panelShadow, other.panelShadow),
      shellBorder: mix(shellBorder, other.shellBorder),
      fieldFill: mix(fieldFill, other.fieldFill),
      navBackground: mix(navBackground, other.navBackground),
    );
  }
}

extension AppThemeColorsContext on BuildContext {
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ?? AppThemeColors.light;
}

class AppTokens {
  const AppTokens._();

  static const Color bgTop = Color(0xFFF5EFE7);
  static const Color bgBottom = Color(0xFFE8DDD2);
  static const Color device = Color(0xFFF8F3ED);
  static const Color surface = Color(0xEDFFFBF6);
  static const Color surfaceStrong = Color(0xFFFFFDFA);
  static const Color surfaceMuted = Color(0xE5F4EEE8);
  static const Color surfaceSuccess = Color(0xEBE8F0EC);
  static const Color surfaceDanger = Color(0xEFF7EBE8);
  static const Color text = Color(0xFF172229);
  static const Color textSoft = Color(0xFF66737A);
  static const Color line = Color(0x14172229);
  static const Color lineStrong = Color(0x24172229);
  static const Color accent = Color(0xFF3C6660);
  static const Color accentSoft = Color(0x1F3C6660);
  static const Color control = Color(0xFF516B7B);
  static const Color trust = Color(0xFF8A6A53);
  static const Color signal = Color(0xFFA55346);
  static const Color success = Color(0xFF46725F);
  static const Color warning = Color(0xFFAE6E44);
  static const Color critical = Color(0xFFA55346);

  static const double radiusPhone = 38;
  static const double radius2xl = 32;
  static const double radiusXl = 24;
  static const double radiusLg = 20;
  static const double radiusMd = 16;
  static const double radiusSm = 12;

  static const double space4 = 4;
  static const double space8 = 8;
  static const double space10 = 10;
  static const double space12 = 12;
  static const double space14 = 14;
  static const double space16 = 16;
  static const double space18 = 18;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space28 = 28;

  static const double breakpointCompact = 380;
  static const double breakpointFullBleed = 420;
  static const double breakpointDesktop = 740;
  static const double phoneWidth = 430;
  static const double phoneWidthWide = 440;
}
