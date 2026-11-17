import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';

enum MicState {
  /// Your turn: tap to talk.
  idle,
  listening,

  /// They're talking.
  speaking,

  /// Your answer is being understood.
  thinking,
  disabled,
  busy,
}

/// The one control that matters in a conversation.
///
/// A soft butter button on its own lip, like every other button, but bigger
/// and alive: it breathes gently when it's your turn, sends soft peach rings
/// out while it listens, shows a little wave while the other person talks,
/// and three dots while your answer is being understood. Never an hourglass
/// — that read as "broken" rather than "wait a second".
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.state,
    required this.onTap,
    this.size = 96,
  });

  final MicState state;
  final VoidCallback? onTap;
  final double size;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  bool _down = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _sync();
  }

  void _sync() {
    final animated = widget.state != MicState.disabled && widget.state != MicState.busy;
    if (animated) {
      if (!_t.isAnimating) _t.repeat();
    } else {
      _t.stop();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  bool get _tappable =>
      widget.onTap != null &&
      (widget.state == MicState.idle ||
          widget.state == MicState.listening ||
          widget.state == MicState.disabled);

  String get _label => switch (widget.state) {
        MicState.idle => 'Tap to speak',
        MicState.listening => 'Listening. Tap when you have finished',
        MicState.speaking => 'They are speaking',
        MicState.thinking => 'Understanding your answer',
        MicState.disabled => 'Microphone unavailable. Tap to type',
        MicState.busy => 'Please wait',
      };

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final state = widget.state;
    final listening = state == MicState.listening;
    final ready = state == MicState.idle;
    final face = switch (state) {
      MicState.listening => Palette.peach,
      MicState.idle || MicState.disabled => Palette.lemon,
      _ => Palette.lemonLit,
    };
    final lip = _down ? 1.0 : (ready || listening ? 6.0 : 3.0);

    return Semantics(
      button: true,
      label: _label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: _tappable ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: _tappable
            ? () {
                HapticFeedback.mediumImpact();
                widget.onTap!();
              }
            : null,
        child: SizedBox(
          width: size * 1.5,
          height: size * 1.5,
          child: AnimatedBuilder(
            animation: _t,
            builder: (context, _) {
              final v = _t.value;
              final breathe = ready ? 1 + 0.035 * math.sin(v * 2 * math.pi) : 1.0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (listening)
                    for (var i = 0; i < 2; i++)
                      _Ring(size: size, phase: (v * 1.6 + i * 0.5) % 1),
                  if (ready)
                    Container(
                      width: size * 1.18,
                      height: size * 1.18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Palette.lemon.withValues(alpha: 0.18 + 0.1 * math.sin(v * 2 * math.pi)),
                      ),
                    ),
                  Transform.scale(
                    scale: breathe,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: size,
                      height: size,
                      padding: EdgeInsets.only(bottom: lip),
                      margin: EdgeInsets.only(top: 6 - lip),
                      decoration: BoxDecoration(
                        color: AppTheme.lipFor(face),
                        shape: BoxShape.circle,
                        boxShadow: AppTheme.softShadow(lift: 1.2),
                      ),
                      child: Container(
                        decoration: BoxDecoration(color: face, shape: BoxShape.circle),
                        child: Center(child: _glyph(state, size, v)),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _glyph(MicState state, double size, double v) {
    switch (state) {
      case MicState.listening:
        return Icon(Icons.stop_rounded, size: size * 0.42, color: Palette.ink);
      case MicState.speaking:
        return CustomPaint(size: Size(size * 0.46, size * 0.3), painter: _MiniWave(v));
      case MicState.thinking:
        return CustomPaint(size: Size(size * 0.42, size * 0.14), painter: _Dots(v));
      case MicState.disabled:
        return Icon(Icons.keyboard_rounded, size: size * 0.4, color: Palette.ink);
      case MicState.idle:
      case MicState.busy:
        return Icon(
          Icons.mic_rounded,
          size: size * 0.46,
          color: state == MicState.busy ? Palette.inkSoft : Palette.ink,
        );
    }
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.phase});

  final double size;
  final double phase;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size * (1 + 0.5 * phase),
      height: size * (1 + 0.5 * phase),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Palette.peach.withValues(alpha: 0.35 * (1 - phase)),
      ),
    );
  }
}

class _MiniWave extends CustomPainter {
  _MiniWave(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 5;
    final gap = size.width / bars;
    final paint = Paint()
      ..color = Palette.lemonShade
      ..strokeWidth = gap * 0.55
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < bars; i++) {
      final h = size.height * (0.35 + 0.65 * (math.sin(t * 2 * math.pi * 2 + i * 1.1).abs()));
      final x = gap * (i + 0.5);
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_MiniWave old) => old.t != t;
}

class _Dots extends CustomPainter {
  _Dots(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    for (var i = 0; i < 3; i++) {
      final lift = math.sin((t * 2 + i * 0.22) * 2 * math.pi).clamp(0.0, 1.0) * r;
      canvas.drawCircle(
        Offset(r + i * (size.width - 2 * r) / 2, size.height / 2 - lift * 0.6),
        r,
        Paint()..color = Palette.inkSoft,
      );
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.t != t;
}

/// Fallback text entry.
///
/// Some devices have no usable recogniser, and the learner shouldn't hit a
/// dead end; it also makes the whole flow usable on a desktop. When a hint is
/// open, its suggestion is offered as a one-tap starting point.
Future<String?> showTypeAnswerSheet(BuildContext context, {String? suggestion}) {
  final controller = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Palette.ink.withValues(alpha: 0.25),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: Palette.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: AppTheme.softShadow(lift: 1.4),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Palette.grayShade,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Type what you would say',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (v) => Navigator.of(context).pop(v),
                decoration: const InputDecoration(hintText: 'En español…'),
              ),
              if (suggestion != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: const Icon(Icons.lightbulb_rounded, size: 18, color: Palette.peachDeep),
                    label: Text(suggestion),
                    backgroundColor: Palette.white,
                    side: const BorderSide(color: Palette.peach),
                    shape: const StadiumBorder(),
                    onPressed: () => controller.text = suggestion,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => _SendButton(
                  enabled: value.text.trim().isNotEmpty,
                  onPressed: () => Navigator.of(context).pop(controller.text),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: Palette.lemon,
        foregroundColor: Palette.ink,
        disabledBackgroundColor: Palette.gray,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.buttonRadius)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
      icon: const Icon(Icons.send_rounded),
      label: const Text('Say it'),
    );
  }
}
