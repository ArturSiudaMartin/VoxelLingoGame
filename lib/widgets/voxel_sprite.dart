import 'package:flutter/material.dart';

import '../art/art_registry.dart';
import '../art/voxel_characters.dart';
import '../art/voxel_icons.dart';
import '../theme/palette.dart';
import 'grid_painter.dart';

/// An NPC sprite. Prefers generated art at `assets/art/<spriteKey>.png` and
/// falls back to the built-in painted version.
///
/// The player is *not* drawn by this — see `AvatarSprite`, which assembles a
/// character from the player's own choices.
class VoxelSprite extends StatelessWidget {
  const VoxelSprite({
    super.key,
    required this.spriteKey,
    this.height = 140,
    this.assetKey,
    this.flip = false,
  });

  final String spriteKey;
  final double height;

  /// Explicit override from content JSON; defaults to [spriteKey].
  final String? assetKey;

  final bool flip;

  /// The width [VoxelSprite] renders at for the given [height] — callers that
  /// position this widget (e.g. to centre it over a station) need this rather
  /// than guessing a fixed fraction of height, since painted and generated art
  /// have different real aspects.
  static double widthFor(String spriteKey, {String? assetKey, required double height}) {
    return height * _aspectFor(spriteKey, assetKey);
  }

  static double _aspectFor(String spriteKey, String? assetKey) {
    final generated = ArtRegistry.instance.pathFor(assetKey ?? spriteKey);
    // Generated portraits are always square (see assets/art/README.md) — a
    // different shape from the painted 12x14 grid. Sizing the box off the
    // painted aspect would letterbox the square image down to ~86% of its
    // box width, rendering it visibly shorter than the painted fallback (and
    // shorter than the player, who is always painted). Each source gets its
    // own real aspect so both fill their box the same way.
    if (generated != null) return 1.0;
    final character = voxelCharacter(spriteKey);
    return character.width / character.height;
  }

  @override
  Widget build(BuildContext context) {
    final character = voxelCharacter(spriteKey);
    final generated = ArtRegistry.instance.pathFor(assetKey ?? spriteKey);
    final aspect = _aspectFor(spriteKey, assetKey);

    final child = generated != null
        ? Image.asset(
            generated,
            height: height,
            filterQuality: FilterQuality.none,
            fit: BoxFit.contain,
          )
        : CustomPaint(
            size: Size(height * aspect, height),
            painter: VoxelGridPainter(character.rows),
          );

    return SizedBox(
      height: height,
      width: height * aspect,
      child: flip
          ? Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
              child: child,
            )
          : child,
    );
  }
}

/// A small voxel icon (coffee cup, ticket, paella pan...).
class VoxelIcon extends StatelessWidget {
  const VoxelIcon({
    super.key,
    required this.iconKey,
    this.size = 28,
    this.legend,
  });

  final String iconKey;
  final double size;

  /// Recolours the icon. Used by the country backdrop, which wants every
  /// landmark in a single yellow against the green land.
  final Map<String, Color>? legend;

  @override
  Widget build(BuildContext context) {
    final rows = voxelIcon(iconKey) ?? voxelIcons['badge']!;
    final generated = ArtRegistry.instance.pathFor('icon_$iconKey');
    if (generated != null && legend == null) {
      return Image.asset(
        generated,
        height: size,
        width: size,
        filterQuality: FilterQuality.none,
      );
    }
    return CustomPaint(
      size: Size(size, size),
      painter: VoxelGridPainter(rows, bevel: size >= 24, legend: legend),
    );
  }
}

/// Every non-outline block in lemon. Landmarks on the green country backdrop
/// use this so they read as one family rather than a jumble of palettes.
const Map<String, Color> lemonIconLegend = {
  'K': Palette.ink,
  'k': Palette.inkSoft,
  'W': Palette.lemonLit,
  'G': Palette.lemon,
  'g': Palette.lemonShade,
  'Y': Palette.lemon,
  'y': Palette.lemonShade,
  'L': Palette.lemonLit,
};
