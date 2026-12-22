import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../data/models/world.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';

class CityPin extends StatelessWidget {
  const CityPin({super.key, 
    required this.city,
    required this.at,
    required this.size,
    required this.selected,
    required this.unlocked,
    required this.met,
    required this.onTap,
  });

  final CityDef city;
  final Offset at;
  final double size;
  final bool selected;
  final bool unlocked;
  final int met;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = city.stations.length;
    final progress = total == 0 ? 0.0 : met / total;
    final scale = selected ? 1.15 : 1.0;
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size / 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: '${city.name}${unlocked ? ', $met of $total met' : ', locked'}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: progress,
                      active: unlocked,
                      selected: selected,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(size * 0.14),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: unlocked ? Palette.white : Palette.lilac,
                          boxShadow: AppTheme.softShadow(
                            lift: selected ? 1.0 : 0.6,
                          ),
                        ),
                        child: Center(
                          child: unlocked
                              ? VoxelIcon(
                                  iconKey: city.pathId == 'food'
                                      ? 'paella'
                                      : 'suitcase',
                                  size: size * 0.4,
                                )
                              : Icon(
                                  Icons.lock_rounded,
                                  size: size * 0.32,
                                  color: Palette.inkSoft,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? Palette.ink : Palette.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: AppTheme.softShadow(lift: 0.4),
                  ),
                  child: Text(
                    city.name,
                    style: TextStyle(
                      color: selected ? Palette.white : Palette.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.active,
    required this.selected,
  });

  final double progress;
  final bool active;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.08;
    final ring = rect.deflate(stroke / 2 + 1);
    canvas.drawCircle(
      rect.center,
      size.width / 2,
      Paint()
        ..color = (selected ? Palette.peach : Palette.white).withValues(
          alpha: selected ? 0.55 : 0.35,
        ),
    );
    canvas.drawArc(
      ring,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Palette.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (active && progress > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..shader = ui.Gradient.sweep(ring.center, const [
            Palette.lemon,
            Palette.lemonShade,
          ])
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.active != active ||
      old.selected != selected;
}
