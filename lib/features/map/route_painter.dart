import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/palette.dart';

/// The road between cities: dashed, butter where you've reached, pale where
/// you haven't.
class RoutePainter extends CustomPainter {
  RoutePainter({required this.points, required this.reached});

  final List<Offset> points;
  final List<bool> reached;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i + 1 < points.length; i++) {
      final a = points[i];
      final b = points[i + 1];
      // A gentle curve rather than a ruler line.
      final mid = Offset.lerp(a, b, 0.5)!;
      final normal = Offset(-(b - a).dy, (b - a).dx);
      final control = mid + normal / normal.distance * (b - a).distance * 0.18;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(control.dx, control.dy, b.dx, b.dy);

      final open = reached[i + 1];
      final paint = Paint()
        ..color = open
            ? Palette.lemonShade
            : Palette.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 14) {
          canvas.drawPath(
            metric.extractPath(d, math.min(d + 7, metric.length)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(RoutePainter old) =>
      !_listEq(old.points, points) || !_listEq(old.reached, reached);

  static bool _listEq<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
