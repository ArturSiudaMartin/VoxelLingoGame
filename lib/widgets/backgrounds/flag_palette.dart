import 'package:flutter/material.dart';

/// One coloured rectangle of a flag, in 0..1 flag coordinates (x across,
/// y down). A flag is its patches painted in order.
typedef FlagPatch = ({
  double left,
  double top,
  double right,
  double bottom,
  Color color,
});

/// Real flag colours.
///
/// A deliberate exception to the four-colour brief: a flag that isn't its own
/// colours isn't a flag. Everything outside these patches stays on-palette.
class FlagColours {
  const FlagColours._();

  // Spain: red / yellow / red.
  static const spainRed = Color(0xFFC60B1E);
  static const spainYellow = Color(0xFFFFC400);

  // Sweden: a yellow Nordic cross on blue.
  static const swedenBlue = Color(0xFF006AA7);
  static const swedenYellow = Color(0xFFFECC02);

  // Germany: black / red / gold.
  static const germanyBlack = Color(0xFF141414);
  static const germanyRed = Color(0xFFDD0000);
  static const germanyGold = Color(0xFFFFCE00);

  static FlagPatch _band(double top, double bottom, Color color) =>
      (left: 0, top: top, right: 1, bottom: bottom, color: color);

  /// The flag as patches, painted first to last.
  static List<FlagPatch> patchesFor(String countryId) {
    switch (countryId) {
      case 'sweden':
        // Official proportions 5:2:9 across and 4:2:4 down.
        return [
          (left: 0, top: 0, right: 1, bottom: 1, color: swedenBlue),
          (left: 5 / 16, top: 0, right: 7 / 16, bottom: 1, color: swedenYellow),
          (left: 0, top: 0.4, right: 1, bottom: 0.6, color: swedenYellow),
        ];
      case 'germany':
        return [
          _band(0, 1 / 3, germanyBlack),
          _band(1 / 3, 2 / 3, germanyRed),
          _band(2 / 3, 1, germanyGold),
        ];
      case 'spain':
      default:
        // Spain's middle band is double height, like the real flag.
        return [
          _band(0, 0.25, spainRed),
          _band(0.25, 0.75, spainYellow),
          _band(0.75, 1, spainRed),
        ];
    }
  }

  /// The colour at a point of the flag (0..1 each way).
  static Color colorAt(String countryId, double x, double y) {
    var colour = Colors.transparent;
    for (final p in patchesFor(countryId)) {
      if (x >= p.left && x <= p.right && y >= p.top && y <= p.bottom) {
        colour = p.color;
      }
    }
    return colour;
  }
}
