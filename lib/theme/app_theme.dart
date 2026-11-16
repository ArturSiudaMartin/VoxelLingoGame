import 'package:flutter/material.dart';

import 'palette.dart';

/// Chunky, low-chrome theme: thick black outlines and hard offset shadows so
/// flat widgets read as extruded blocks, matching the voxel art.
class AppTheme {
  const AppTheme._();

  static const double radius = 10;
  static const double outline = 3;

  static ThemeData build() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: Palette.gray,
      colorScheme: base.colorScheme.copyWith(
        primary: Palette.lemon,
        onPrimary: Palette.ink,
        secondary: Palette.ink,
        onSecondary: Palette.white,
        surface: Palette.white,
        onSurface: Palette.ink,
      ),
      textTheme: base.textTheme
          .apply(bodyColor: Palette.ink, displayColor: Palette.ink)
          .copyWith(
            headlineMedium: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: Palette.ink,
            ),
            titleMedium: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Palette.ink,
            ),
            // copyWith replaces the whole style, so the ink from apply() above
            // is lost unless restated. bodyMedium is the default for every
            // Text without its own colour, and with no colour Flutter paints
            // white — white on the app's white panels.
            bodyMedium: const TextStyle(
              fontSize: 15,
              height: 1.35,
              color: Palette.ink,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Palette.lemon,
        foregroundColor: Palette.ink,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Palette.ink,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // A touch translucent so fields don't sit on a translucent panel as
        // solid white cut-outs. Kept higher than the panel: you need full
        // confidence about what you're typing.
        fillColor: const Color(0xF0FFFFFF),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: _inputBorder(Palette.ink),
        enabledBorder: _inputBorder(Palette.ink),
        focusedBorder: _inputBorder(Palette.ink, width: outline + 1),
        errorBorder: _inputBorder(Palette.inkSoft),
        focusedErrorBorder: _inputBorder(Palette.inkSoft, width: outline + 1),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Palette.ink,
        contentTextStyle: TextStyle(color: Palette.white),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color c, {double width = outline}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: c, width: width),
    );
  }

  /// Hard (un-blurred) drop shadow — the trick that makes flat rectangles
  /// look like extruded blocks.
  static List<BoxShadow> blockShadow({double dx = 4, double dy = 4}) => [
        BoxShadow(color: Palette.ink, offset: Offset(dx, dy), blurRadius: 0),
      ];
}
