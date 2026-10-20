import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/palette.dart';

/// The bobbing yellow arrow that sits above whoever you should talk to next.
class ObjectiveArrow extends StatefulWidget {
  const ObjectiveArrow({super.key, this.size = 26});

  final double size;

  @override
  State<ObjectiveArrow> createState() => _ObjectiveArrowState();
}

class _ObjectiveArrowState extends State<ObjectiveArrow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect reduce-motion: the arrow still points, it just stops bouncing.
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduce && !_running) {
      _running = true;
      _bob.repeat(reverse: true);
    } else if (reduce && _running) {
      _running = false;
      _bob.stop();
      _bob.value = 0.5;
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -4 + _bob.value * 8),
        child: child,
      ),
      child: CustomPaint(
        size: Size(widget.size, widget.size * 0.8),
        painter: const _DownArrowPainter(),
      ),
    );
  }
}

class _DownArrowPainter extends CustomPainter {
  const _DownArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = Palette.lemon);
    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_DownArrowPainter old) => false;
}

/// An arrow pinned to the edge of the screen, pointing at an objective that's
/// currently off-view.
///
/// Without this a learner can wander a city they can't see the edges of with
/// no idea which way the next person is.
class OffScreenPointer extends StatelessWidget {
  const OffScreenPointer({
    super.key,
    required this.target,
    required this.viewport,
    required this.label,
    this.margin = 34,
  });

  /// Where the objective is, in screen coordinates — usually outside
  /// [viewport].
  final Offset target;
  final Size viewport;
  final String label;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final centre = Offset(viewport.width / 2, viewport.height / 2);
    final toTarget = target - centre;
    if (toTarget.distance < 1) return const SizedBox.shrink();

    // Walk out from the centre until we hit the inset edge of the screen —
    // that's where the arrow sits.
    final direction = toTarget / toTarget.distance;
    final halfWidth = viewport.width / 2 - margin;
    final halfHeight = viewport.height / 2 - margin;
    final scaleX = direction.dx.abs() < 0.0001
        ? double.infinity
        : halfWidth / direction.dx.abs();
    final scaleY = direction.dy.abs() < 0.0001
        ? double.infinity
        : halfHeight / direction.dy.abs();
    final edge = centre + direction * math.min(scaleX, scaleY);

    return Positioned(
      left: edge.dx - 26,
      top: edge.dy - 26,
      child: IgnorePointer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              // The painter draws the arrow pointing down, so rotate from
              // there rather than from "up".
              angle: math.atan2(direction.dy, direction.dx) - math.pi / 2,
              child: const CustomPaint(
                size: Size(30, 24),
                painter: _DownArrowPainter(),
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Palette.ink,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: Palette.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
