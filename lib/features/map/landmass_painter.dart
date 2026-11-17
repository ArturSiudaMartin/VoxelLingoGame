import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/palette.dart';

/// The country as soft sage land on a powder-blue sea.
///
/// Shared by the playable map and the onboarding backdrop, which used to
/// carry two near-identical copies of this painter.
class LandmassPainter extends CustomPainter {
  LandmassPainter(this.points, this.box, {this.sea = true, this.muted = false});

  /// Normalised 0..1 outline within [box].
  final List<(double, double)> points;

  /// Aspect-correct rectangle the country is drawn into.
  final Rect box;

  /// Fill the canvas with sea first.
  final bool sea;

  /// Paler, for when text sits on top (onboarding backdrop).
  final bool muted;

  Path _path() {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final (px, py) = points[i];
      final p = Offset(box.left + box.width * px, box.top + box.height * py);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    if (sea) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.linear(
            full.topCenter,
            full.bottomCenter,
            muted
                ? const [Color(0xFFEAF5FB), Color(0xFFDCEEF8)]
                : const [Palette.oceanLit, Palette.ocean],
          ),
      );
      // Gentle wave marks scattered over the water.
      final wave = Paint()
        ..color = Palette.white.withValues(alpha: muted ? 0.35 : 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      const step = 64.0;
      var row = 0;
      for (var y = 24.0; y < size.height; y += step * 0.7, row++) {
        for (var x = (row.isEven ? 16.0 : 48.0); x < size.width; x += step) {
          final path = Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 6, y - 5, x + 12, y)
            ..quadraticBezierTo(x + 18, y + 5, x + 24, y);
          canvas.drawPath(path, wave);
        }
      }
    }

    final path = _path();
    final land = muted ? const Color(0xFFD7EBCF) : Palette.green;

    // Soft drop shadow and a pale shoreline glow.
    canvas.drawPath(
      path.shift(const Offset(0, 8)),
      Paint()
        ..color = Palette.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          box.topLeft,
          box.bottomRight,
          [Color.lerp(land, Palette.white, 0.18)!, land],
        ),
    );

    // A faint block grid, so the country still reads as built of voxels.
    canvas.save();
    canvas.clipPath(path);
    final grid = Paint()
      ..color = Palette.greenShade.withValues(alpha: muted ? 0.08 : 0.14)
      ..strokeWidth = 1;
    const step = 24.0;
    for (var x = box.left; x < box.right; x += step) {
      canvas.drawLine(Offset(x, box.top), Offset(x, box.bottom), grid);
    }
    for (var y = box.top; y < box.bottom; y += step) {
      canvas.drawLine(Offset(box.left, y), Offset(box.right, y), grid);
    }
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.greenShade.withValues(alpha: muted ? 0.4 : 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(LandmassPainter old) =>
      old.points != points || old.box != box || old.sea != sea || old.muted != muted;
}
