import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../art/avatar_art.dart';
import '../art/avatar_parts.dart';
import '../art/voxel_characters.dart';
import '../art/voxel_palette.dart';
import '../data/models/avatar.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'grid_painter.dart';

/// The player's character, assembled from their choices.
///
/// Drawn from the same generated voxel art as the NPCs, recoloured to the
/// learner's picks (see [AvatarArt]), so the player and the people they meet
/// read as one cast. Cosmetics earned in game are drawn on top at the slot
/// anchors. Where the generated art isn't bundled, the 12x14 painted grid is
/// used instead.
class AvatarSprite extends StatefulWidget {
  const AvatarSprite({
    super.key,
    required this.config,
    this.cosmeticSprites = const [],
    this.height = 140,
    this.flip = false,
    this.nameTag,
    this.pose = AvatarPose.idle,
  });

  final AvatarConfig config;

  /// Sprite keys of equipped items, drawn over the character.
  final List<String> cosmeticSprites;

  final double height;
  final bool flip;

  /// Shown on a small tag above the head when set.
  final String? nameTag;

  /// Walk-cycle frame. Everywhere but the open world this stays [AvatarPose.idle].
  final AvatarPose pose;

  /// Width the sprite renders at for [height]. Generated art is square, the
  /// painted grid is not, so callers placing the sprite ask rather than guess.
  static double widthFor(AvatarConfig config, {required double height}) =>
      height * aspectFor(config);

  static double aspectFor(AvatarConfig config) =>
      AvatarArt.available(config.gender) ? 1.0 : avatarWidth / avatarHeight;

  /// How far down the sprite box the feet are, as a fraction, so the world
  /// can stand the player on a point rather than hang a box from it.
  static double feetFraction(AvatarConfig config) =>
      AvatarArt.baseFor(config.gender)?.figure.bottom ?? 1.0;

  @override
  State<AvatarSprite> createState() => _AvatarSpriteState();
}

class _AvatarSpriteState extends State<AvatarSprite> {
  /// The last sprite shown. A new colour combination takes a moment to
  /// render; keeping the previous one up meanwhile means a tap in the creator
  /// swaps the shirt colour rather than blinking the whole character.
  ui.Image? _shown;

  @override
  void initState() {
    super.initState();
    AvatarArt.changes.addListener(_onArt);
  }

  @override
  void dispose() {
    AvatarArt.changes.removeListener(_onArt);
    super.dispose();
  }

  void _onArt() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final height = widget.height;
    final base = AvatarArt.available(config.gender) ? AvatarArt.baseFor(config.gender) : null;
    final aspect = AvatarSprite.aspectFor(config);
    final width = height * aspect;

    Widget character;
    if (base != null) {
      final image = AvatarArt.imageFor(config) ?? _shown;
      _shown = image;
      character = CustomPaint(
        size: Size(width, height),
        painter: image == null
            ? null
            : GeneratedAvatarPainter(
                image: image,
                base: base,
                pose: widget.pose,
                cosmeticSprites: widget.cosmeticSprites,
              ),
      );
    } else {
      final rows = composeCharacter(
        buildAvatarGrid(config.gender, pose: widget.pose),
        widget.cosmeticSprites,
      );
      character = CustomPaint(
        size: Size(width, height),
        painter: VoxelGridPainter(
          rows,
          legend: avatarLegend(config),
          silhouette: true,
        ),
      );
    }

    if (widget.flip) {
      character = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
        child: character,
      );
    }

    final body = SizedBox(height: height, width: width, child: character);
    final nameTag = widget.nameTag;
    if (nameTag == null || nameTag.trim().isEmpty) return body;

    // The tag is allowed to be wider than the character, so the column can't
    // constrain it.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AvatarNameTag(name: nameTag, scale: (height / 140).clamp(0.7, 1.2)),
        SizedBox(height: height * 0.03),
        body,
      ],
    );
  }
}

/// Draws a recoloured generated sprite, with a walk cycle and cosmetics.
class GeneratedAvatarPainter extends CustomPainter {
  const GeneratedAvatarPainter({
    required this.image,
    required this.base,
    this.pose = AvatarPose.idle,
    this.cosmeticSprites = const [],
  });

  final ui.Image image;
  final AvatarBase base;
  final AvatarPose pose;
  final List<String> cosmeticSprites;

  @override
  void paint(Canvas canvas, Size size) {
    // Nearest-neighbour, the same as the NPC images: the art is blocky and
    // smoothing it would make the player the one soft-edged figure.
    final paint = Paint()..filterQuality = FilterQuality.none;
    final w = image.width.toDouble();
    final h = image.height.toDouble();
    final scale = size.height / h;

    if (pose == AvatarPose.idle) {
      canvas.drawImageRect(image, Rect.fromLTWH(0, 0, w, h), Offset.zero & size, paint);
    } else {
      // A stride: one leg lifts and swings out a touch, the other plants.
      // Cheap, and on a blocky figure it reads as walking rather than
      // gliding — the same trick the painted grid's leg frames pull.
      final legTop = base.legTop * h;
      final middle = base.figure.center.dx * w;
      final lift = size.height * 0.035;
      final swing = size.width * 0.015;
      final leftUp = pose == AvatarPose.strideA;

      Rect scaled(Rect src, {double dx = 0, double dy = 0}) => Rect.fromLTWH(
            src.left * scale + dx,
            src.top * scale + dy,
            src.width * scale,
            src.height * scale,
          );

      final torso = Rect.fromLTRB(0, 0, w, legTop);
      final leftLeg = Rect.fromLTRB(0, legTop, middle, h);
      final rightLeg = Rect.fromLTRB(middle, legTop, w, h);

      canvas.drawImageRect(
        image,
        leftLeg,
        scaled(leftLeg, dx: leftUp ? -swing : 0, dy: leftUp ? -lift : 0),
        paint,
      );
      canvas.drawImageRect(
        image,
        rightLeg,
        scaled(rightLeg, dx: leftUp ? 0 : swing, dy: leftUp ? 0 : -lift),
        paint,
      );
      canvas.drawImageRect(image, torso, scaled(torso), paint);
    }

    for (final sprite in cosmeticSprites) {
      final overlay = voxelCosmetics[sprite];
      if (overlay == null) continue;
      _paintCosmetic(canvas, size, overlay);
    }
  }

  /// Cosmetics are authored on the 12x14 painted grid. On generated art the
  /// item is cropped out of its overlay and placed where the same grid cell
  /// falls on the figure: columns map straight across the figure's width,
  /// and rows map band by band (hair, head, torso, legs) onto where those
  /// bands actually are in this body, read off its mask.
  void _paintCosmetic(Canvas canvas, Size size, List<String> overlay) {
    final item = trimOverlay(overlay);
    if (item.isEmpty) return;

    // Centre of the item on the painted grid.
    var top = overlay.length, bottom = -1, left = overlay.first.length, right = -1;
    for (var y = 0; y < overlay.length; y++) {
      for (var x = 0; x < overlay[y].length; x++) {
        if (overlay[y][x] == '.') continue;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
        if (x < left) left = x;
        if (x > right) right = x;
      }
    }
    final gridX = (left + right + 1) / 2 / avatarWidth;
    final gridY = (top + bottom + 1) / 2 / avatarHeight;

    final figure = Rect.fromLTRB(
      base.figure.left * size.width,
      base.figure.top * size.height,
      base.figure.right * size.width,
      base.figure.bottom * size.height,
    );
    // A painted cell is a twelfth of the body's width, so keep that: the
    // badge stays a third of the chest wide rather than growing with the
    // taller generated figure.
    final cell = figure.width / avatarWidth;
    final centre = Offset(
      figure.left + gridX * figure.width,
      _mapRow(gridY) * size.height,
    );

    final cols = item.first.length;
    final rows = item.length;
    final origin = centre - Offset(cell * cols / 2, cell * rows / 2);
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final colour = voxelLegend[item[y][x]];
        if (colour == null) continue;
        paint.color = colour;
        canvas.drawRect(
          Rect.fromLTWH(origin.dx + x * cell, origin.dy + y * cell, cell + 0.5, cell + 0.5),
          paint,
        );
      }
    }
  }

  /// Painted-grid row (0..1) to canvas row (0..1). The painted grid's bands
  /// — hair rows 0-2, head 3-7, torso 8-11, legs 12-13 — each stretch onto
  /// the matching band of this figure.
  double _mapRow(double gridY) {
    const bands = [0.0, 3 / 14, 8 / 14, 12 / 14, 1.0];
    final targets = [
      base.figure.top,
      base.faceTop,
      base.shirtTop,
      base.legTop,
      base.figure.bottom,
    ];
    for (var i = 0; i < bands.length - 1; i++) {
      if (gridY <= bands[i + 1] || i == bands.length - 2) {
        final t = (gridY - bands[i]) / (bands[i + 1] - bands[i]);
        return targets[i] + (targets[i + 1] - targets[i]) * t.clamp(0.0, 1.0);
      }
    }
    return base.figure.bottom;
  }

  @override
  bool shouldRepaint(GeneratedAvatarPainter old) =>
      old.image != image ||
      old.base != base ||
      old.pose != pose ||
      old.cosmeticSprites != cosmeticSprites;
}

/// Small name plate that floats above the avatar's head.
class AvatarNameTag extends StatelessWidget {
  const AvatarNameTag({super.key, required this.name, this.scale = 1.0});

  final String name;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 3 * scale),
      decoration: BoxDecoration(
        color: Palette.lemon,
        borderRadius: BorderRadius.circular(6 * scale),
        border: Border.all(color: Palette.ink, width: 2 * scale),
        boxShadow: [
          BoxShadow(
            color: Palette.ink,
            offset: Offset(2 * scale, 2 * scale),
            blurRadius: 0,
          ),
        ],
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Palette.ink,
          fontWeight: FontWeight.w800,
          fontSize: 11 * scale,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// A single cosmetic drawn on its own, for the wardrobe grid.
class CosmeticPreview extends StatelessWidget {
  const CosmeticPreview({
    super.key,
    required this.config,
    required this.sprite,
    this.height = 64,
  });

  final AvatarConfig config;
  final String sprite;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AvatarSprite(
      config: config,
      cosmeticSprites: [sprite],
      height: height,
    );
  }
}

/// Convenience wrapper used where a decorative border is wanted around the
/// avatar, e.g. the creator preview.
class AvatarStagePanel extends StatelessWidget {
  const AvatarStagePanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: BoxDecoration(
        color: Palette.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: Palette.ink, width: AppTheme.outline),
        boxShadow: AppTheme.blockShadow(),
      ),
      child: child,
    );
  }
}
