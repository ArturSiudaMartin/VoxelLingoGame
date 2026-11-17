import 'package:flutter/material.dart';

import 'palette.dart';

/// Soft voxel theme: rounded, warm, and lit by soft shadows instead of black
/// outlines. The blocky look belongs to the characters and places; the UI
/// around them stays out of their way.
class AppTheme {
  const AppTheme._();

  /// Card corners.
  static const double radius = 18;

  /// Button corners.
  static const double buttonRadius = 16;

  /// Kept for the few places that still draw a deliberate outline (flags,
  /// map coastlines). Thin on purpose.
  static const double outline = 1.5;

  /// Height of the darker band under a button that squashes on press.
  static const double lip = 4;

  /// Rounded letterforms to match the soft UI, bundled so it looks the same
  /// on every platform and never has to be fetched.
  static const String fontFamily = 'Nunito';

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
    );
    const ink = Palette.ink;
    return base.copyWith(
      scaffoldBackgroundColor: Palette.cream,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: base.colorScheme.copyWith(
        primary: Palette.lemon,
        onPrimary: ink,
        secondary: Palette.peach,
        onSecondary: ink,
        surface: Palette.white,
        onSurface: ink,
        outline: Palette.line,
      ),
      // Every style restates ink: a copyWith'd style without a colour paints
      // white, which vanishes on white cards.
      textTheme: base.textTheme
          .apply(bodyColor: ink, displayColor: ink)
          .copyWith(
            headlineMedium: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.15,
              color: ink,
            ),
            titleLarge: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: ink,
            ),
            titleMedium: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
            bodyMedium: const TextStyle(fontSize: 15, height: 1.4, color: ink),
          )
          // Last, so the styles restated above get it too.
          .apply(fontFamily: fontFamily),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Palette.grayLit,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: const TextStyle(
          color: Palette.inkSoft,
          fontWeight: FontWeight.w600,
        ),
        floatingLabelStyle: const TextStyle(
          color: ink,
          fontWeight: FontWeight.w700,
        ),
        border: _inputBorder(Palette.line),
        enabledBorder: _inputBorder(Palette.line),
        focusedBorder: _inputBorder(Palette.lemonShade, width: 2),
        errorBorder: _inputBorder(Palette.peachDeep),
        focusedErrorBorder: _inputBorder(Palette.peachDeep, width: 2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: const TextStyle(
          color: Palette.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Palette.white
              : Palette.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Palette.lemonShade
              : Palette.grayShade,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: Palette.lemonShade,
        inactiveTrackColor: Palette.grayShade,
        thumbColor: Palette.white,
        overlayColor: Color(0x33EDB03E),
        trackHeight: 6,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Palette.lemonShade,
        linearTrackColor: Palette.gray,
      ),
      dividerTheme: const DividerThemeData(
        color: Palette.line,
        thickness: 1,
        space: 24,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Palette.inkSoft,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color c, {double width = 1.2}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: width),
    );
  }

  /// The app's one shadow: warm, soft and see-through, so a card floats over
  /// whatever's behind it instead of being stamped onto it.
  static List<BoxShadow> softShadow({double lift = 1}) => [
    BoxShadow(
      color: Palette.shadow,
      offset: Offset(0, 6 * lift),
      blurRadius: 18 * lift,
      spreadRadius: -2,
    ),
    BoxShadow(
      color: Palette.shadow.withValues(alpha: 0.10),
      offset: Offset(0, 1 * lift),
      blurRadius: 3 * lift,
    ),
  ];

  /// Kept under its old name so painted chips elsewhere still compile; it now
  /// returns the soft shadow rather than a hard black block.
  static List<BoxShadow> blockShadow({double dx = 4, double dy = 4}) =>
      softShadow(lift: (dy / 4).clamp(0.5, 1.5));

  /// A darker band of [colour] under a button, so it reads as a soft pillow
  /// that can be pressed down.
  static Color lipFor(Color colour) {
    if (colour == Palette.lemon) return Palette.lemonShade;
    if (colour == Palette.peach) return Palette.peachDeep;
    if (colour == Palette.ink) return const Color(0xFF15131C);
    final hsl = HSLColor.fromColor(colour);
    return hsl
        .withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation * 0.9).clamp(0.0, 1.0))
        .toColor();
  }
}
