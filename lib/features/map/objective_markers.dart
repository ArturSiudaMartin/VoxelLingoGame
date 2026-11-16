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
