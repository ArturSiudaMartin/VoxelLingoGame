import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';

/// "¡Hola! Talk to Marta" — floating above Marta, pointing at her.
class TalkBubble extends StatelessWidget {
  const TalkBubble({
    super.key,
    required this.anchor,
    required this.viewport,
    required this.name,
    required this.done,
    required this.locked,
    required this.onTap,
  });

  final Offset anchor;
  final Size viewport;
  final String name;
  final bool done;
  final bool locked;
  final VoidCallback onTap;

  static const double _width = 190;

  @override
  Widget build(BuildContext context) {
    final left = (anchor.dx - _width / 2).clamp(
      12.0,
      viewport.width - _width - 12,
    );
    final tail = (anchor.dx - left).clamp(24.0, _width - 24);
    final top = math.max(140.0, anchor.dy - 58);
    final label = locked
        ? '$name is busy'
        : (done ? 'Talk again' : 'Talk to $name');

    return Positioned(
      left: left,
      top: top,
      width: _width,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.elasticOut,
        builder: (context, t, child) => Transform.scale(
          scale: t,
          alignment: Alignment(tail / _width * 2 - 1, 1),
          child: child,
        ),
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: CustomPaint(
              painter: _BubbleTailPainter(
                tailX: tail,
                colour: locked ? Palette.lilac : Palette.white,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                margin: const EdgeInsets.only(bottom: 9),
                decoration: BoxDecoration(
                  color: locked ? Palette.lilac : Palette.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: AppTheme.softShadow(lift: 0.7),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            locked ? 'Ahora no…' : '¡Hola!',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Palette.inkSoft,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: locked ? Palette.white : Palette.lemon,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        locked ? Icons.lock_rounded : Icons.chat_bubble_rounded,
                        size: 17,
                        color: Palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  _BubbleTailPainter({required this.tailX, required this.colour});

  final double tailX;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(tailX - 9, size.height - 10)
      ..lineTo(tailX, size.height)
      ..lineTo(tailX + 9, size.height - 10)
      ..close();
    canvas.drawPath(path, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_BubbleTailPainter old) =>
      old.tailX != tailX || old.colour != colour;
}
