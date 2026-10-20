import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'voxel_sprite.dart';

/// Chunky block button: flat fill, hard black outline, hard offset shadow that
/// collapses on press so the button reads as physically depressing.
class VoxelButton extends StatefulWidget {
  const VoxelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Palette.lemon,
    this.textColor = Palette.ink,
    this.icon,
    this.expand = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;

  /// Voxel icon key drawn to the left of the label.
  final String? icon;

  final bool expand;
  final bool compact;

  @override
  State<VoxelButton> createState() => _VoxelButtonState();
}

class _VoxelButtonState extends State<VoxelButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final offset = _down || !enabled ? 0.0 : 4.0;

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          transform: Matrix4.translationValues(4 - offset, 4 - offset, 0),
          width: widget.expand ? double.infinity : null,
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 14 : 20,
            vertical: widget.compact ? 10 : 15,
          ),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(color: Palette.ink, width: AppTheme.outline),
            boxShadow: offset > 0 ? AppTheme.blockShadow(dx: offset, dy: offset) : null,
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                VoxelIcon(iconKey: widget.icon!, size: widget.compact ? 18 : 22),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.textColor,
                    fontWeight: FontWeight.w900,
                    fontSize: widget.compact ? 14 : 16,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Outlined block container used for cards and panels.
class VoxelPanel extends StatelessWidget {
  const VoxelPanel({
    super.key,
    required this.child,
    // Translucent by default so the globe or country backdrop reads through.
    // 75% is the compromise: the land/sea edges of the globe are readable
    // through the panel, while near-black text on it still lands around 12:1
    // contrast — far above the 4.5:1 floor. Over a solid background it looks
    // like plain white.
    this.color = const Color(0xBFFFFFFF),
    this.padding = const EdgeInsets.all(16),
    this.shadow = true,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final bool shadow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final panel = CustomPaint(
      // Not boxShadow: a zero-blur shadow is a solid black rectangle sitting
      // directly behind the panel, so a translucent panel shows black instead
      // of the background art. This painter cuts the panel's own shape out of
      // the shadow, leaving only the offset edge that's meant to be visible.
      painter: shadow ? const _BlockShadowPainter() : null,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: Palette.ink, width: AppTheme.outline),
        ),
        child: child,
      ),
    );
    if (onTap == null) return panel;
    return GestureDetector(onTap: onTap, child: panel);
  }
}

class _BlockShadowPainter extends CustomPainter {
  const _BlockShadowPainter();

  static const double _dx = 4;
  static const double _dy = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(AppTheme.radius);
    final panel = RRect.fromRectAndRadius(Offset.zero & size, radius);
    final offset = panel.shift(const Offset(_dx, _dy));

    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRRect(offset),
        Path()..addRRect(panel),
      ),
      Paint()..color = Palette.ink,
    );
  }

  @override
  bool shouldRepaint(_BlockShadowPainter old) => false;
}

/// Star row used for station results.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 22, this.max = 3});

  final int stars;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Opacity(
              opacity: i < stars ? 1 : 0.22,
              child: VoxelIcon(iconKey: 'star', size: size),
            ),
          ),
      ],
    );
  }
}
