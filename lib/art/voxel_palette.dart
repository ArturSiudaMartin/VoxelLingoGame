import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// Sprites are written as text grids; this maps each character to a colour.
///
/// The whole cast is drawn from the four brief colours only. Characters are
/// told apart by silhouette (cap, chef's hat, bun, apron) and by which colour
/// dominates, rather than by adding hues — which keeps the art unmistakably
/// on-palette instead of drifting into generic cartoon skin tones.
const Map<String, Color> voxelLegend = {
  'K': Palette.ink, // outline / black clothing / hair
  'k': Palette.inkSoft, // softened black, for inner shadow
  'W': Palette.white,
  'G': Palette.gray,
  'g': Palette.grayShade,
  'Y': Palette.lemon,
  'y': Palette.lemonShade,
  'L': Palette.lemonLit,
  // Scenery only. Characters stay on the four brief colours; a city needs
  // trees and water to read as a place.
  'N': Palette.green,
  'n': Palette.greenShade,
  'B': Palette.ocean,
  'b': Palette.oceanDeep,
  'R': Color(0xFFD3352B),
};

/// Transparent cell.
const String voxelEmpty = '.';

/// The same legend with its darks lifted, for buildings and street
/// furniture. Big blocks of near-black read as heavy next to the soft UI;
/// scenery drawn in warm greys sits back and lets the people stand out.
const Map<String, Color> softSceneryLegend = {
  'K': Color(0xFF6E6680), // outlines and dark stone
  'k': Color(0xFF9A93A8),
  'W': Palette.white,
  'G': Palette.gray,
  'g': Palette.grayShade,
  'Y': Palette.lemon,
  'y': Palette.lemonShade,
  'L': Palette.lemonLit,
  'N': Palette.green,
  'n': Palette.greenShade,
  'B': Palette.ocean,
  'b': Palette.oceanDeep,
  'R': Color(0xFFE88A7A),
};
