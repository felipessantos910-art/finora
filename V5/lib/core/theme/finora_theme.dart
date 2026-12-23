import 'package:material_ui/material_ui.dart' hide LoadingIndicator;

import '../../domain/finance.dart';

abstract final class FinoraColors {
  static const background = Color(0xff08090b);
  static const secondary = Color(0xff101114);
  static const card = Color(0xff15171b);
  static const elevated = Color(0xff1c1f24);
  static const border = Color(0xff25282d);
  static const green = Color(0xff21e68c);
  static const greenSecondary = Color(0xff42b875);
  static const darkGreen = Color(0xff183a2a);
  static const red = Color(0xffff526d);
  static const darkRed = Color(0xff3b2029);
  static const text = Color(0xfff4f4f5);
  static const muted = Color(0xffa0a1a7);
  static const faint = Color(0xff686b73);
  static const category = [
    green,
    Color(0xff78a9f6),
    Color(0xffa38ae8),
    Color(0xffebad69),
    Color(0xffdf88ab),
    Color(0xff9ca7b7),
  ];
  static const accents = category;
}

class FinoraTheme {
  static const _lightAccents = [
    Color(0xff187345),
    Color(0xff285eb4),
    Color(0xff6544b5),
    Color(0xff945314),
    Color(0xffa53770),
    Color(0xff455b73),
  ];
  static ThemeData build(
    Brightness brightness, {
    int accentIndex = 0,
    int? accentColor,
  }) {
    final dark = brightness == Brightness.dark;
    final index = accentIndex.clamp(0, FinoraColors.category.length - 1);
    final custom = accentColor == null ? null : Color(accentColor);
    final accent = custom == null
        ? (dark ? FinoraColors.category[index] : _lightAccents[index])
        : dark
        ? custom
        : HSLColor.fromColor(custom)
              .withLightness(
                HSLColor.fromColor(custom).lightness.clamp(.20, .38),
              )
              .toColor();
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: accent,
          onPrimary: accent.computeLuminance() > .35
              ? FinoraColors.background
              : Colors.white,
          surface: dark ? FinoraColors.card : Colors.white,
          error: dark ? FinoraColors.red : const Color(0xffba344c),
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: dark
          ? FinoraColors.background
          : const Color(0xfff4f6f4),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: dark ? FinoraColors.text : const Color(0xff19211c),
        displayColor: dark ? FinoraColors.text : const Color(0xff19211c),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: dark ? FinoraColors.text : const Color(0xff19211c),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? FinoraColors.card : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: dark ? FinoraColors.border : const Color(0xffd7dfd8),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: dark ? FinoraColors.border : const Color(0xffd7dfd8),
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? FinoraColors.card : Colors.white,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeMode mode(Appearance appearance) => switch (appearance) {
    Appearance.dark => ThemeMode.dark,
    Appearance.light => ThemeMode.light,
    Appearance.system => ThemeMode.system,
  };
}

extension FinoraContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardColor => isDark ? FinoraColors.card : Colors.white;
  Color get borderColor =>
      isDark ? FinoraColors.border : const Color(0xffd7dfd8);
  Color get mutedColor => isDark ? FinoraColors.muted : const Color(0xff536159);
  Color get greenColor => Theme.of(this).colorScheme.primary;
  Color get redColor => Theme.of(this).colorScheme.error;
}
