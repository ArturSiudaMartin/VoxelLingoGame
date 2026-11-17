import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'voxel_sprite.dart';

/// The app's main button: a soft pillow of colour sitting on a darker lip of
/// the same colour. Pressing squashes it down onto the lip, so it still feels
/// physical — without a black outline or a hard black shadow.
class VoxelButton extends StatefulWidget {
  const VoxelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Palette.lemon,
    this.textColor = Palette.ink,
    this.icon,
    this.materialIcon,
    this.expand = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;

  /// Voxel icon key drawn to the left of the label.
  final String? icon;

  /// A plain icon, for actions that aren't things (play, back, lock).
  final IconData? materialIcon;

  final bool expand;
  final bool compact;

  @override
  State<VoxelButton> createState() => _VoxelButtonState();
}

class _VoxelButtonState extends State<VoxelButton> {
  bool _down = false;

  void _set(bool down) {
    if (_down == down) return;
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final lip = enabled && !_down ? AppTheme.lip : 1.0;
    final face = enabled
        ? widget.color
        : Color.lerp(widget.color, Palette.gray, 0.55)!;
    final textColor = enabled ? widget.textColor : Palette.inkSoft;
    final radius = BorderRadius.circular(
      widget.compact ? 14 : AppTheme.buttonRadius,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          width: widget.expand ? double.infinity : null,
          // The lip is a coloured band under the face; it shrinks on press
          // while the face drops by the same amount, so the button's footprint
          // never changes and nothing around it jumps.
          margin: EdgeInsets.only(top: AppTheme.lip - lip),
          padding: EdgeInsets.only(bottom: lip),
          decoration: BoxDecoration(
            color: enabled ? AppTheme.lipFor(widget.color) : Palette.grayShade,
            borderRadius: radius,
            boxShadow: enabled && !_down
                ? AppTheme.softShadow(lift: 0.6)
                : null,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 16 : 22,
              vertical: widget.compact ? 11 : 16,
            ),
            decoration: BoxDecoration(color: face, borderRadius: radius),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  VoxelIcon(
                    iconKey: widget.icon!,
                    size: widget.compact ? 18 : 22,
                  ),
                  const SizedBox(width: 10),
                ],
                if (widget.materialIcon != null) ...[
                  Icon(
                    widget.materialIcon,
                    size: widget.compact ? 18 : 22,
                    color: textColor,
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w800,
                      fontSize: widget.compact ? 14.5 : 16.5,
                      letterSpacing: 0.1,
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

/// A soft card: white (or any tint), rounded, hairline edge, floating on a
/// warm shadow.
class VoxelPanel extends StatelessWidget {
  const VoxelPanel({
    super.key,
    required this.child,
    this.color = Palette.white,
    this.padding = const EdgeInsets.all(18),
    this.shadow = true,
    this.onTap,
    this.radius = AppTheme.radius,
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final bool shadow;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Palette.line.withValues(alpha: 0.8)),
        boxShadow: shadow ? AppTheme.softShadow() : null,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: card,
      ),
    );
  }
}

/// A round, soft icon button for chrome that sits over art: close, replay,
/// settings. White disc, soft shadow, comfortably large hit target.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 44,
    this.color = Palette.white,
    this.iconColor = Palette.ink,
    this.showTooltip = true,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final Color color;
  final Color iconColor;

  /// Off where the button already has a visible label beside it, so the
  /// hover bubble doesn't repeat it (and linger on the web).
  final bool showTooltip;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final button = Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                }
              : null,
          child: Ink(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: enabled ? color : color.withValues(alpha: 0.6),
              shape: BoxShape.circle,
              boxShadow: AppTheme.softShadow(lift: 0.6),
            ),
            child: Icon(
              icon,
              size: size * 0.5,
              color: enabled ? iconColor : Palette.grayShade,
            ),
          ),
        ),
      ),
    );
    return showTooltip ? Tooltip(message: tooltip, child: button) : button;
  }
}

/// A small rounded label: stars, badges, "3 of 12 met".
class SoftPill extends StatelessWidget {
  const SoftPill({
    super.key,
    required this.label,
    this.icon,
    this.materialIcon,
    this.color = Palette.white,
    this.textColor = Palette.ink,
    this.onTap,
  });

  final String label;
  final String? icon;
  final IconData? materialIcon;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: AppTheme.softShadow(lift: 0.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            VoxelIcon(iconKey: icon!, size: 18),
            const SizedBox(width: 6),
          ],
          if (materialIcon != null) ...[
            Icon(materialIcon, size: 17, color: textColor),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return GestureDetector(onTap: onTap, child: pill);
  }
}

/// Small caps label over a group of controls.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        fontSize: 11.5,
        color: Palette.inkSoft,
      ),
    );
  }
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
