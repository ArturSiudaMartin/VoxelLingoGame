import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_ui.dart';

/// Hold-to-walk buttons, and a "go to the next person" button between them.
class WalkPad extends StatelessWidget {
  const WalkPad({super.key, 
    required this.size,
    required this.enabled,
    required this.onHold,
    required this.onRelease,
    required this.nextLabel,
    required this.onNext,
  });

  final double size;
  final bool enabled;
  final void Function(int direction) onHold;
  final VoidCallback onRelease;
  final String? nextLabel;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _HoldButton(
          size: size * 0.78,
          icon: Icons.arrow_downward_rounded,
          label: 'Hold to step back',
          colour: Palette.white,
          enabled: enabled,
          onDown: () => onHold(-1),
          onUp: onRelease,
        ),
        Expanded(
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: nextLabel == null || onNext == null
                  ? const SizedBox(key: ValueKey('none'), height: 48)
                  : Padding(
                      key: ValueKey(nextLabel),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: VoxelButton(
                        label: nextLabel!,
                        materialIcon: Icons.directions_walk_rounded,
                        color: Palette.peach,
                        compact: true,
                        expand: false,
                        onPressed: enabled ? onNext : null,
                      ),
                    ),
            ),
          ),
        ),
        _HoldButton(
          size: size,
          icon: Icons.arrow_upward_rounded,
          label: 'Hold to walk forward',
          colour: Palette.lemon,
          enabled: enabled,
          onDown: () => onHold(1),
          onUp: onRelease,
        ),
      ],
    );
  }
}

/// A round button that acts while held, rather than on tap.
class _HoldButton extends StatefulWidget {
  const _HoldButton({
    required this.size,
    required this.icon,
    required this.label,
    required this.colour,
    required this.enabled,
    required this.onDown,
    required this.onUp,
  });

  final double size;
  final IconData icon;
  final String label;
  final Color colour;
  final bool enabled;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  bool _down = false;

  void _press(bool down) {
    if (_down == down) return;
    setState(() => _down = down);
    if (down) {
      HapticFeedback.selectionClick();
      widget.onDown();
    } else {
      widget.onUp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lip = _down || !widget.enabled ? 1.0 : 6.0;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: widget.enabled ? (_) => _press(true) : null,
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: Opacity(
          opacity: widget.enabled ? 1 : 0.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            width: widget.size,
            height: widget.size,
            margin: EdgeInsets.only(top: 6 - lip),
            padding: EdgeInsets.only(bottom: lip),
            decoration: BoxDecoration(
              color: AppTheme.lipFor(widget.colour),
              shape: BoxShape.circle,
              boxShadow: AppTheme.softShadow(lift: 1.1),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: widget.colour,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.icon,
                size: widget.size * 0.42,
                color: Palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
