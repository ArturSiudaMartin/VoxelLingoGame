import 'package:flutter/material.dart';

/// Real flag colours.
///
/// A deliberate exception to the four-colour brief: a flag that isn't its own
/// colours isn't a flag. Everything outside these bands stays on-palette.
class FlagColours {
  const FlagColours._();

  // Spain: red / yellow / red.
  static const spainRed = Color(0xFFC60B1E);
  static const spainYellow = Color(0xFFFFC400);

  // Germany: black / red / gold.
  static const germanyBlack = Color(0xFF141414);
  static const germanyRed = Color(0xFFDD0000);
  static const germanyGold = Color(0xFFFFCE00);

  /// Horizontal bands, top to bottom, for a country's flag.
  static List<Color> bandsFor(String countryId) {
    switch (countryId) {
      case 'germany':
        return const [germanyBlack, germanyRed, germanyGold];
      case 'spain':
      default:
        return const [spainRed, spainYellow, spainRed];
    }
  }

  /// Which band a point falls in, given how far down the shape it sits (0..1).
  ///
  /// Spain's middle band is double height, like the real flag; Germany's are
  /// even thirds.
  static Color bandAt(String countryId, double t) {
    final bands = bandsFor(countryId);
    if (countryId == 'spain') {
      if (t < 0.25) return bands[0];
      if (t < 0.75) return bands[1];
      return bands[2];
    }
    final index = (t * bands.length).floor().clamp(0, bands.length - 1);
    return bands[index];
  }
}
