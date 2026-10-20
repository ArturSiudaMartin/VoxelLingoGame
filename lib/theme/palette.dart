import 'package:flutter/material.dart';

/// The whole app sticks to a four-colour brief:
/// primary   -> lemon yellow + light gray
/// secondary -> black + white
///
/// The extra entries here are only tints/shades of those four, used to fake
/// the lit/shadowed faces of a voxel cube. Adding a genuinely new hue is a
/// deliberate decision, not something to do casually.
class Palette {
  const Palette._();

  // --- Primary -------------------------------------------------------------
  static const lemon = Color(0xFFFFE44D);
  static const lemonLit = Color(0xFFFFF08A); // top face of a voxel
  static const lemonShade = Color(0xFFE0B81E); // right/dark face of a voxel

  static const gray = Color(0xFFE9EAEC);
  static const grayLit = Color(0xFFF6F7F8);
  static const grayShade = Color(0xFFC2C5CB);

  /// Page surface. A soft, low-saturation yellow — enough colour that a page
  /// doesn't read as blank, pale enough that ink text on it still clears
  /// 15:1 contrast.
  static const cream = Color(0xFFFDF6DC);
  static const creamDeep = Color(0xFFF4E9C2);

  // --- Secondary -----------------------------------------------------------
  static const ink = Color(0xFF15161A); // "black"
  static const inkSoft = Color(0xFF3A3D45); // black at lower contrast
  static const white = Color(0xFFFFFFFF);

  // --- Land and sea --------------------------------------------------------
  /// Used for landmasses on the map, backdrop and globe. A deliberate addition
  /// to the four-colour brief: countries read as land, and lemon is reserved
  /// for the landmark icons sitting on top of them.
  static const green = Color(0xFF6FAE4A);
  static const greenLit = Color(0xFF8CC765);
  static const greenShade = Color(0xFF548A36);

  /// Ocean on the globe. Same reasoning — a world map reads as green on blue.
  static const ocean = Color(0xFF3D8FC6);
  static const oceanLit = Color(0xFF5FA9DA);
  static const oceanDeep = Color(0xFF2A6B98);

  // --- Semantic ------------------------------------------------------------
  /// Feedback colours are deliberately *not* red/green. Success reads as
  /// lemon, "try again" reads as gray, so the palette stays intact and the
  /// app never scolds the learner with an alarm colour.
  static const success = lemon;
  static const neutral = grayShade;

  /// Glow used by the teaching-cue highlight (Section 3 of the brief).
  static const highlight = Color(0xFFFFD100);
}
