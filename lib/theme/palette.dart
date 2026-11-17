import 'package:flutter/material.dart';

/// "Soft voxel": butter yellow is still the brand colour, but everything
/// around it is warmed and softened.
///
/// The token names are the ones the app has always used (lemon, ink, gray…)
/// with gentler values, so every screen moved over at once. The old pairing
/// — #FFE44D on #15161A — was the harshest contrast available; the new one
/// keeps text comfortably above WCAG AA without the glare.
///
/// Contrast of the text colours on [cream], the page colour:
///   ink      12.9 : 1
///   inkSoft   5.3 : 1   (still AA for body text)
class Palette {
  const Palette._();

  // --- Primary: butter -------------------------------------------------------
  static const lemon = Color(0xFFFFD65C); // butter
  static const lemonLit = Color(0xFFFFEDB0); // soft fill, top face of a voxel
  static const lemonShade = Color(0xFFEDB03E); // button lip, dark voxel face

  // --- Quiet surfaces --------------------------------------------------------
  static const gray = Color(0xFFF2EFE8);
  static const grayLit = Color(0xFFFAF8F3);
  static const grayShade = Color(0xFFDCD6CA);

  /// Page surface: warm paper.
  static const cream = Color(0xFFFFF8EC);
  static const creamDeep = Color(0xFFF6EBD4);

  /// Hairline border on cards — depth comes from shadow, not outlines.
  static const line = Color(0xFFE8E1D3);

  // --- Text ------------------------------------------------------------------
  static const ink = Color(0xFF2F2B3A); // warm charcoal, never pure black
  static const inkSoft = Color(0xFF6A6475);
  static const white = Color(0xFFFFFFFF);

  // --- Land, sea and sky -----------------------------------------------------
  /// Sage land on the map, backdrop and globe.
  static const green = Color(0xFF9CCB8F);
  static const greenLit = Color(0xFFB9DDAE);
  static const greenShade = Color(0xFF79AE6C);

  /// Powder-blue sea.
  static const ocean = Color(0xFF9FD0EC);
  static const oceanLit = Color(0xFFC6E5F6);
  static const oceanDeep = Color(0xFF6FB2DA);

  /// Sky in the street.
  static const sky = Color(0xFFAED9F2);

  // --- Accent ----------------------------------------------------------------
  /// Warm accent for "this one's next" / "your turn". Used sparingly so it
  /// keeps meaning something.
  static const peach = Color(0xFFFFB59E);
  static const peachDeep = Color(0xFFF08F72);

  /// Soft lilac for locked things: reads as "not yet", never as an error.
  static const lilac = Color(0xFFDCD5F0);

  // --- Semantic --------------------------------------------------------------
  /// Feedback colours are deliberately *not* red/green. Success reads as
  /// butter, "try again" reads as a quiet neutral, so the app never scolds
  /// the learner with an alarm colour.
  static const success = lemon;
  static const neutral = grayShade;

  /// Glow used by the teaching-cue highlight.
  static const highlight = Color(0xFFFFD65C);

  /// Colour of every soft shadow: a warm, see-through charcoal rather than
  /// black, so shadows tint what's behind them instead of blotting it out.
  static const shadow = Color(0x2E3A2A10);
}
