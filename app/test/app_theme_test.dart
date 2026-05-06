import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/design/app_theme.dart';
import 'package:watch_guard_flutter/core/design/app_tokens.dart';

void main() {
  test('app theme exposes separate light and dark palettes', () {
    final lightTheme = buildLightAppTheme(useGoogleFonts: false);
    final darkTheme = buildDarkAppTheme(useGoogleFonts: false);
    final lightColors = lightTheme.extension<AppThemeColors>()!;
    final darkColors = darkTheme.extension<AppThemeColors>()!;

    expect(lightTheme.colorScheme.brightness, Brightness.light);
    expect(darkTheme.colorScheme.brightness, Brightness.dark);
    expect(lightColors.bgBottom, isNot(darkColors.bgBottom));
    expect(lightColors.text, isNot(darkColors.text));
  });

  testWidgets('system theme follows platform brightness', (tester) async {
    Future<(Brightness, AppThemeColors)> pumpWith(Brightness brightness) async {
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue();
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          brightness;
      tester.binding.handlePlatformBrightnessChanged();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      late Brightness resolvedBrightness;
      late AppThemeColors resolvedColors;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey<Brightness>(brightness),
          theme: buildLightAppTheme(useGoogleFonts: false),
          darkTheme: buildDarkAppTheme(useGoogleFonts: false),
          themeMode: ThemeMode.system,
          home: Builder(
            builder: (context) {
              resolvedBrightness = Theme.of(context).colorScheme.brightness;
              resolvedColors = context.appColors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      return (resolvedBrightness, resolvedColors);
    }

    addTearDown(
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
    );

    final dark = await pumpWith(Brightness.dark);
    expect(dark.$1, Brightness.dark);
    expect(dark.$2.bgBottom, AppThemeColors.dark.bgBottom);

    final light = await pumpWith(Brightness.light);
    expect(light.$1, Brightness.light);
    expect(light.$2.bgBottom, AppThemeColors.light.bgBottom);
  });
}
