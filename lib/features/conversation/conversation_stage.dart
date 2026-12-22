import 'package:flutter/material.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/world.dart';
import '../../theme/palette.dart';
import '../../widgets/teaching_cues.dart';
import '../../widgets/voxel_sprite.dart';

/// The person you're talking to, with any teaching cue floating by them.
class ConversationStage extends StatelessWidget {
  const ConversationStage({super.key, 
    required this.height,
    required this.speaker,
    required this.cues,
    required this.speaking,
  });

  final double height;
  final NpcDef? speaker;
  final List<TeachingCue> cues;
  final bool speaking;

  @override
  Widget build(BuildContext context) {
    final nameBadge = _firstCue(cues, CueType.nameBadge);
    final iconCue = _firstCue(cues, CueType.icon);
    final spriteHeight = (height * 0.86).clamp(80.0, 420.0);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        // Ground shadow.
        Positioned(
          bottom: 2,
          child: Container(
            width: spriteHeight * 0.55,
            height: spriteHeight * 0.07,
            decoration: BoxDecoration(
              color: Palette.shadow,
              borderRadius: BorderRadius.circular(spriteHeight),
            ),
          ),
        ),
        _Breathing(
          enabled: !reduceMotion,
          speaking: speaking,
          child: VoxelSprite(
            spriteKey: speaker?.sprite ?? 'civilian',
            assetKey: speaker?.assetKey,
            height: spriteHeight,
          ),
        ),
        if (speaking)
          Positioned(
            top: height - spriteHeight + spriteHeight * 0.08,
            right: 0,
            left: spriteHeight * 0.55,
            child: const Center(child: _SoundArcs()),
          ),
        if (nameBadge != null)
          Positioned(
            top: (height - spriteHeight - 8).clamp(0.0, height),
            child: NameBadge(name: nameBadge.badgeText ?? speaker?.name ?? ''),
          ),
        if (iconCue?.icon != null)
          Positioned(
            left: 24,
            top: height * 0.22,
            child: CueIconBubble(iconKey: iconCue!.icon!),
          ),
      ],
    );
  }
}

/// Idle breathing, and a livelier bob while talking — a still sprite reads
/// as a cardboard cut-out.
class _Breathing extends StatefulWidget {
  const _Breathing({
    required this.child,
    required this.speaking,
    required this.enabled,
  });

  final Widget child;
  final bool speaking;
  final bool enabled;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _c.repeat();
  }

  @override
  void didUpdateWidget(_Breathing old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !_c.isAnimating) _c.repeat();
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 2 * 3.14159265;
        final breathe = 1 + 0.012 * _sin(t);
        final bob = widget.speaking ? -3.0 * _sin(t * 4).abs() : 0.0;
        return Transform.translate(
          offset: Offset(0, bob),
          child: Transform.scale(
            scaleY: breathe,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        );
      },
    );
  }

  static double _sin(double x) {
    // Cheap enough and avoids importing dart:math for one call.
    x = x % (2 * 3.14159265);
    if (x > 3.14159265) return -_sin(x - 3.14159265);
    return 16 *
        x *
        (3.14159265 - x) /
        (5 * 3.14159265 * 3.14159265 - 4 * x * (3.14159265 - x));
  }
}

/// Little sound arcs by a speaker's head.
class _SoundArcs extends StatefulWidget {
  const _SoundArcs();

  @override
  State<_SoundArcs> createState() => _SoundArcsState();
}

class _SoundArcsState extends State<_SoundArcs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: const Size(36, 36),
        painter: _ArcsPainter(_c.value),
      ),
    );
  }
}

class _ArcsPainter extends CustomPainter {
  _ArcsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final phase = (t + i / 3) % 1;
      final r = 6 + phase * 16;
      final paint = Paint()
        ..color = Palette.ink.withValues(alpha: (1 - phase) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(0, size.height / 2), radius: r),
        -0.7,
        1.4,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcsPainter old) => old.t != t;
}

TeachingCue? _firstCue(List<TeachingCue> cues, CueType type) {
  for (final cue in cues) {
    if (cue.type == type) return cue;
  }
  return null;
}
