import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';

/// A light thumb-stick for walking around a city.
///
/// Reports a direction vector with a magnitude of 0..1, so a small nudge walks
/// slowly and a full push runs. Deliberately translucent: it sits over the
/// world and shouldn't hide it.
class Joystick extends StatefulWidget {
  const Joystick({
    super.key,
    required this.onChanged,
    this.size = 116,
    this.enabled = true,
  });

  /// Called on every change, including [Offset.zero] on release.
  final ValueChanged<Offset> onChanged;

  final double size;
  final bool enabled;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset _knob = Offset.zero;

  double get _radius => widget.size / 2;

  /// Below this fraction of the pad radius, a touch is treated as accidental
  /// thumb drift rather than an intended nudge.
  static const double _deadzone = 0.15;

  @override
  void didUpdateWidget(Joystick old) {
    super.didUpdateWidget(old);
    // Disabled mid-drag (a sheet opened under the thumb): the pointer-up will
    // never reach us, so let go now rather than leave the knob displaced and
    // the player walking into the sheet.
    if (old.enabled && !widget.enabled && _knob != Offset.zero) {
      _knob = Offset.zero;
      widget.onChanged(Offset.zero);
    }
  }

  void _update(Offset local) {
    // Measured from the centre of the pad.
    var delta = local - Offset(_radius, _radius);
    final distance = delta.distance;
    if (distance > _radius) {
      delta = delta / distance * _radius;
    }
    setState(() => _knob = delta);

    final raw = (distance / _radius).clamp(0.0, 1.0);
    // A touch dead on the centre has no direction to normalise; it's the
    // deadzone case whichever way you look at it.
    if (raw < _deadzone || distance == 0) {
      widget.onChanged(Offset.zero);
      return;
    }

    // Remapped from the deadzone edge (not from raw zero) so crossing it
    // doesn't jump straight to 15% speed, then eased so a light push creeps
    // and only a firm push reaches full speed — finer control near the
    // centre is what makes walking feel deliberate instead of skittish.
    final eased = math.pow((raw - _deadzone) / (1 - _deadzone), 1.05).toDouble();
    // Unit direction times eased magnitude: the vector the controller sees
    // is always normalised, so speed depends only on how far the stick is
    // pushed, never on the pad's pixel size.
    widget.onChanged((delta / distance) * eased);
  }

  void _release() {
    if (!mounted) return;
    setState(() => _knob = Offset.zero);
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final active = _knob != Offset.zero;

    return Opacity(
      opacity: widget.enabled ? 1 : 0.35,
      child: IgnorePointer(
        ignoring: !widget.enabled,
        child: GestureDetector(
          // Respond from the touch-down itself rather than after the drag
          // slop is exceeded: a thumb that lands off-centre should start the
          // walk, not wait to be dragged a few more pixels first.
          dragStartBehavior: DragStartBehavior.down,
          onPanDown: (d) => _update(d.localPosition),
          onPanStart: (d) => _update(d.localPosition),
          onPanUpdate: (d) => _update(d.localPosition),
          onPanEnd: (_) => _release(),
          onPanCancel: _release,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Pad.
                Container(
                  decoration: BoxDecoration(
                    color: Palette.white.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Palette.ink.withValues(alpha: 0.55),
                      width: AppTheme.outline,
                    ),
                  ),
                ),
                // Faint cross, so the pad reads as a control at a glance.
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: const _CrossPainter(),
                ),
                // Knob.
                Transform.translate(
                  offset: _knob,
                  child: Container(
                    width: widget.size * 0.42,
                    height: widget.size * 0.42,
                    decoration: BoxDecoration(
                      color: active ? Palette.ink : Palette.lemon,
                      shape: BoxShape.circle,
                      border: Border.all(color: Palette.ink, width: AppTheme.outline),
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

class _CrossPainter extends CustomPainter {
  const _CrossPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Palette.ink.withValues(alpha: 0.20)
      ..strokeWidth = 2;
    final c = size.width / 2;
    final arm = size.width * 0.22;
    canvas.drawLine(Offset(c - arm, c), Offset(c + arm, c), paint);
    canvas.drawLine(Offset(c, c - arm), Offset(c, c + arm), paint);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => false;
}

/// Converts a joystick vector into a step, in world units, for one frame.
///
/// Well above the original 190px/s — the eased response above is what kills
/// the "sliding" feel (fine control near the centre, no deadzone jump), so
/// top speed itself can go up a lot without movement turning back into a
/// skate. The world is also bigger now, so a brisk pace matters more.
Offset joystickStep(Offset direction, Duration delta, {double speed = 680}) {
  if (direction == Offset.zero) return Offset.zero;
  final seconds = delta.inMicroseconds / Duration.microsecondsPerSecond;
  // Cap the step so a stalled frame can't teleport the player through a wall.
  // Tighter than one 30fps frame now that speed itself is much higher.
  final capped = math.min(seconds, 1 / 60);
  return direction * speed * capped;
}
