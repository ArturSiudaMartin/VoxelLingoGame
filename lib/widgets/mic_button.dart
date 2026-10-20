import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';

enum MicState { idle, listening, disabled, busy }

/// The single "speak now" control. Big, central, and the only thing to press
/// during a conversation — the brief asks for minimal chrome while talking.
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

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.state == MicState.listening) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listening = widget.state == MicState.listening;
    final disabled = widget.state == MicState.disabled || widget.onTap == null;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final ring = listening ? 1 + 0.18 * _pulse.value : 1.0;
        return GestureDetector(
          onTap: disabled ? null : widget.onTap,
          child: SizedBox(
            width: widget.size * 1.35,
            height: widget.size * 1.35,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (listening)
                  Transform.scale(
                    scale: ring,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Palette.ink.withValues(alpha: 0.35),
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                Opacity(
                  opacity: disabled ? 0.4 : 1,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: listening ? Palette.ink : Palette.lemon,
                      shape: BoxShape.circle,
                      border: Border.all(color: Palette.ink, width: AppTheme.outline),
                      boxShadow: AppTheme.blockShadow(dx: 0, dy: 5),
                    ),
                    child: Icon(
                      widget.state == MicState.busy
                          ? Icons.hourglass_bottom_rounded
                          : (listening ? Icons.stop_rounded : Icons.mic_rounded),
                      size: widget.size * 0.45,
                      color: listening ? Palette.lemon : Palette.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Fallback text entry.
///
/// Two reasons this exists rather than being a debug-only affordance: some
/// devices have no usable recogniser (and the learner shouldn't hit a dead
/// end), and it makes the whole conversation flow exercisable on a desktop
/// without a microphone.
Future<String?> showTypeAnswerSheet(BuildContext context) {
  final controller = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Palette.white,
          border: Border(top: BorderSide(color: Palette.ink, width: 4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Type what you would say',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.of(context).pop(v),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Palette.gray,
                        border: Border.all(color: Palette.ink, width: 3),
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(controller.text),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Palette.lemon,
                        border: Border.all(color: Palette.ink, width: 3),
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                      ),
                      child: const Text(
                        'Send',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
