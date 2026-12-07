import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../art/voxel_palette.dart';
import '../../art/voxel_props.dart';
import '../../theme/palette.dart';
import '../sprite_pictures.dart';

/// Where a conversation happens, painted behind the person you're talking
/// to: sky, a soft skyline, the landmark they stand in front of, and the
/// paving under their feet.
///
/// The conversation screen used to be a face on a dotted page — a lot of
/// empty space and nothing that said *where* you were. Language sticks
/// better with a place attached to it, which is the whole point of walking
/// down a street to reach someone, so the place comes into the conversation
/// with you.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({
    super.key,
    this.landmark,
    this.prop,
    this.theme = 'plaza',
    this.horizon = 0.56,
  });

  /// Key into `voxelProps` for the big building behind the speaker.
  final String? landmark;

  /// Smaller scenery beside them when there's no landmark.
  final String? prop;

  /// City theme: 'plaza', 'seafront', 'market' or 'nordic'.
  final String theme;

  /// Where the ground meets the sky, as a fraction of the height.
  final double horizon;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ScenePainter(
          landmark: landmark == null ? null : voxelProp(landmark!),
          prop: prop == null ? null : voxelProp(prop!),
          theme: theme,
          horizon: horizon,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.landmark,
    required this.prop,
    required this.theme,
    required this.horizon,
  });

  final VoxelProp? landmark;
  final VoxelProp? prop;
  final String theme;
  final double horizon;

  Color get _skyTop => switch (theme) {
    'seafront' => const Color(0xFF9FD3F0),
    'market' => const Color(0xFFB5DCF2),
    'nordic' => const Color(0xFF8FC3E8),
    _ => Palette.sky,
  };

  Color get _ground => switch (theme) {
    'seafront' => const Color(0xFFF3E6CC),
    'market' => const Color(0xFFEFE4D6),
    'nordic' => const Color(0xFFECE6DC),
    _ => const Color(0xFFF1E7D8),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * horizon;
    final skyRect = Rect.fromLTWH(0, 0, size.width, h + 1);

    // Sky, warming towards the horizon like late afternoon.
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = ui.Gradient.linear(
          skyRect.topCenter,
          skyRect.bottomCenter,
          [_skyTop, const Color(0xFFE6F3FA), const Color(0xFFFFF1DA)],
          [0.0, 0.62, 1.0],
        ),
    );

    // A soft sun.
    final sun = Offset(size.width * 0.82, h * 0.26);
    canvas.drawCircle(
      sun,
      size.width * 0.2,
      Paint()
        ..shader = ui.Gradient.radial(sun, size.width * 0.2, [
          const Color(0x66FFE7A3),
          const Color(0x00FFE7A3),
        ]),
    );
    canvas.drawCircle(
      sun,
      size.width * 0.055,
      Paint()..color = const Color(0xFFFFE6A0),
    );

    _clouds(canvas, size, h);
    _skyline(canvas, size, h);
    if (theme == 'seafront') _sea(canvas, size, h);

    // Ground.
    final groundRect = Rect.fromLTWH(0, h, size.width, size.height - h);
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = ui.Gradient.linear(
          groundRect.topCenter,
          groundRect.bottomCenter,
          [Color.lerp(_ground, Palette.white, 0.35)!, _ground],
        ),
    );
    _paving(canvas, size, h);

    _scenery(canvas, size, h);

    // A soft wash at the bottom, where the dialogue box sits, so text over
    // the ground never fights with paving lines.
    final wash = Rect.fromLTWH(
      0,
      size.height * 0.62,
      size.width,
      size.height * 0.38,
    );
    canvas.drawRect(
      wash,
      Paint()
        ..shader = ui.Gradient.linear(wash.topCenter, wash.bottomCenter, [
          Palette.cream.withValues(alpha: 0),
          Palette.cream.withValues(alpha: 0.92),
        ]),
    );
  }

  void _clouds(Canvas canvas, Size size, double h) {
    final paint = Paint()..color = Palette.white.withValues(alpha: 0.75);
    void cloud(double cx, double cy, double w) {
      final r = Radius.circular(w * 0.25);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: w, height: w * 0.28),
          r,
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx - w * 0.12, cy - w * 0.12),
            width: w * 0.5,
            height: w * 0.28,
          ),
          r,
        ),
        paint,
      );
    }

    cloud(size.width * 0.2, h * 0.22, size.width * 0.28);
    cloud(size.width * 0.62, h * 0.12, size.width * 0.2);
    cloud(size.width * 0.9, h * 0.48, size.width * 0.16);
  }

  void _skyline(Canvas canvas, Size size, double h) {
    // Two layers of rooftops, the further one paler, for depth.
    for (final layer in const [(0.20, 0.55, 3), (0.13, 0.32, 11)]) {
      final (maxHeight, fade, seed) = layer;
      final random = math.Random(seed + theme.length);
      final paint = Paint()
        ..color = Color.lerp(
          const Color(0xFFB9B4D6),
          const Color(0xFFF3EEF8),
          fade,
        )!;
      var x = -10.0;
      while (x < size.width) {
        final w = 18 + random.nextDouble() * 38;
        final bh = h * (0.05 + random.nextDouble() * maxHeight);
        final rect = Rect.fromLTWH(x, h - bh, w + 1, bh + 1);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          paint,
        );
        if (random.nextDouble() < 0.18) {
          if (theme == 'nordic') {
            // A thin copper-style spire, so it reads as Stockholm or
            // Gothenburg rather than Madrid.
            canvas.drawPath(
              Path()
                ..moveTo(x + w * 0.3, h - bh)
                ..lineTo(x + w / 2, h - bh - w * 1.1)
                ..lineTo(x + w * 0.7, h - bh)
                ..close(),
              paint,
            );
          } else {
            // The odd dome, so it reads as a Spanish city.
            canvas.drawCircle(Offset(x + w / 2, h - bh), w * 0.3, paint);
          }
        }
        x += w;
      }
    }
  }

  void _sea(Canvas canvas, Size size, double h) {
    final band = Rect.fromLTWH(0, h - h * 0.05, size.width, h * 0.05 + 1);
    canvas.drawRect(band, Paint()..color = Palette.ocean);
  }

  void _paving(Canvas canvas, Size size, double h) {
    final line = Paint()
      ..color = const Color(0xFFDCCDB6).withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    final vanish = Offset(size.width / 2, h - size.height * 0.04);
    // Lines running away from you, converging on the horizon.
    for (var i = -6; i <= 6; i++) {
      final bottom = Offset(
        size.width / 2 + i * size.width * 0.22,
        size.height,
      );
      final t = (h - vanish.dy) / (bottom.dy - vanish.dy);
      final start = Offset.lerp(vanish, bottom, t.clamp(0.0, 1.0))!;
      canvas.drawLine(start, bottom, line);
    }
    // Joints across, closer together as they recede.
    for (var k = 1; k < 9; k++) {
      final t = math.pow(k / 9, 1.8).toDouble();
      final y = h + (size.height - h) * t;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  void _scenery(Canvas canvas, Size size, double h) {
    final art = landmark ?? prop;
    if (art == null) return;
    final isLandmark = landmark != null;
    // A landmark fills the upper middle behind the speaker; a prop stands
    // small beside them.
    final height = isLandmark ? size.height * 0.42 : size.height * 0.11;
    final width = height * art.width / art.height;
    final maxWidth = size.width * (isLandmark ? 0.95 : 0.4);
    final scale = width > maxWidth ? maxWidth / width : 1.0;
    final w = width * scale;
    final ht = height * scale;
    final base = isLandmark ? h + size.height * 0.02 : h + size.height * 0.05;
    final left = isLandmark ? (size.width - w) / 2 : size.width * 0.13 - w / 2;
    final rect = Rect.fromLTWH(left, base - ht, w, ht);

    // Contact shadow so it stands on the ground.
    canvas.drawOval(
      Rect.fromCenter(
        center: rect.bottomCenter,
        width: w * 0.9,
        height: ht * 0.06,
      ),
      Paint()..color = Palette.shadow,
    );
    if (!isLandmark) {
      SpritePictures.draw(canvas, art.rows, rect, legend: softSceneryLegend);
      return;
    }
    // Pushed back into the air a little, so the speaker in front reads first.
    // srcATop tints only the building's own pixels, never the sky around it.
    canvas.saveLayer(
      rect.inflate(2),
      Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x52EAF4FA),
          BlendMode.srcATop,
        ),
    );
    SpritePictures.draw(canvas, art.rows, rect, legend: softSceneryLegend);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.landmark != landmark ||
      old.prop != prop ||
      old.theme != theme ||
      old.horizon != horizon;
}
