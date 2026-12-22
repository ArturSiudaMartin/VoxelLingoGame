import 'package:flutter/material.dart';
import '../../engine/conversation_engine.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/teaching_cues.dart';

/// What they said, game-style: a name tab and a soft box under the stage.
class DialogueBox extends StatelessWidget {
  const DialogueBox({super.key, 
    required this.name,
    required this.entry,
    required this.speaking,
    required this.yourTurn,
    required this.listening,
    required this.showText,
    required this.showEnglish,
    required this.canPeek,
    required this.onPeek,
  });

  final String name;
  final TranscriptEntry entry;
  final bool speaking;
  final bool yourTurn;
  final bool listening;
  final bool showText;
  final bool showEnglish;
  final bool canPeek;
  final VoidCallback onPeek;

  @override
  Widget build(BuildContext context) {
    final correction = entry.isCorrection;
    final body = showText && entry.text.isNotEmpty
        ? Column(
            key: ValueKey('text-${entry.text}'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HighlightedCaption(
                text: entry.text,
                highlight: entry.highlightWord,
                textAlign: TextAlign.left,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: Palette.ink,
                ),
              ),
              if (showEnglish && entry.english != null) ...[
                const SizedBox(height: 6),
                Text(
                  entry.english!,
                  style: const TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Palette.inkSoft,
                  ),
                ),
              ],
            ],
          )
        : Row(
            key: ValueKey('wave-$speaking'),
            children: [
              VoiceWave(active: speaking),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  speaking
                      ? 'Listen…'
                      : listening
                      ? 'Speak now…'
                      : yourTurn
                      ? 'Your turn to answer'
                      : '…',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.inkSoft,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (canPeek && entry.text.isNotEmpty)
                TextButton.icon(
                  onPressed: onPeek,
                  icon: const Icon(Icons.visibility_rounded, size: 18),
                  label: const Text('Show text'),
                ),
            ],
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.fromLTRB(18, 22, 14, 16),
          decoration: BoxDecoration(
            color: correction ? Palette.lemonLit : Palette.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow(),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: body,
          ),
        ),
        // Name tab, sitting on the box's top edge.
        Positioned(
          top: -13,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Palette.lemon,
              borderRadius: BorderRadius.circular(999),
              boxShadow: AppTheme.softShadow(lift: 0.4),
            ),
            child: Text(
              name.isEmpty ? '…' : name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A row of soft bars that dance while someone talks and settle when they
/// stop: the picture of a voice, for when the words themselves are hidden.
class VoiceWave extends StatefulWidget {
  const VoiceWave({
    super.key,
    required this.active,
    this.color = Palette.lemonShade,
  });

  final bool active;
  final Color color;

  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(VoiceWave old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active && _c.isAnimating) {
      _c.animateTo(0, duration: const Duration(milliseconds: 200));
    }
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
      builder: (context, _) => CustomPaint(
        size: const Size(56, 30),
        painter: _WavePainter(_c.value, widget.active, widget.color),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.active, this.color);

  final double t;
  final bool active;
  final Color color;

  static const _shape = [0.45, 0.8, 0.6, 1.0, 0.55, 0.85, 0.4];

  @override
  void paint(Canvas canvas, Size size) {
    final n = _shape.length;
    final gap = size.width / n;
    final paint = Paint()
      ..color = color
      ..strokeWidth = gap * 0.55
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final wobble = active
          ? (0.55 + 0.45 * ((t * 2 + i * 0.37) % 1 - 0.5).abs() * 2)
          : 0.25;
      final h = (size.height - paint.strokeWidth) * _shape[i] * wobble;
      final x = gap * (i + 0.5);
      canvas.drawLine(
        Offset(x, size.height / 2 - h / 2),
        Offset(x, size.height / 2 + h / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.t != t || old.active != active;
}
