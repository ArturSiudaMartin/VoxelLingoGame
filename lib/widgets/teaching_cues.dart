import 'package:flutter/material.dart';

import '../services/judging/text_normalizer.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'voxel_sprite.dart';

/// Caption text with one word made unmissable.
///
/// This is the core of the "correct by repetition, never by explanation"
/// mechanic: the learner's mistaken word glows in their own line, and the same
/// word — fixed — glows in the avatar's reply. No translation, no "wrong"
/// label, just the two forms visually tied together.
class HighlightedCaption extends StatefulWidget {
  const HighlightedCaption({
    super.key,
    required this.text,
    this.highlight,
    this.style,
    this.textAlign = TextAlign.center,
  });

  final String text;

  /// Word to glow, matched case- and accent-insensitively.
  final String? highlight;

  final TextStyle? style;
  final TextAlign textAlign;

  @override
  State<HighlightedCaption> createState() => _HighlightedCaptionState();
}

class _HighlightedCaptionState extends State<HighlightedCaption>
    with SingleTickerProviderStateMixin {
  /// Created only when there's something to glow — most captions have
  /// nothing highlighted, and each idle repeating controller still costs a
  /// frame callback.
  AnimationController? _pulse;
  (int, int)? _range;

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(HighlightedCaption old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.highlight != widget.highlight) _update();
  }

  void _update() {
    _range = _findRange();
    final reduce = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (_range != null && !reduce) {
      _pulse ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..repeat(reverse: true);
    } else {
      _pulse?.dispose();
      _pulse = null;
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  /// Finds the highlighted word's character range, comparing normalised forms
  /// so "Café" matches a target of "cafe".
  (int, int)? _findRange() {
    final target = widget.highlight;
    if (target == null || target.trim().isEmpty) return null;
    final wantedTokens = TextNormalizer.tokenize(target, dropFillers: false);
    if (wantedTokens.isEmpty) return null;
    final wanted = wantedTokens.join(' ');

    // Walk word boundaries in the original string so we can highlight the
    // exact substring, accents and capitals intact.
    final matches = RegExp(r'[^\s]+').allMatches(widget.text).toList();
    for (var i = 0; i < matches.length; i++) {
      for (var span = 1; span <= wantedTokens.length && i + span <= matches.length; span++) {
        final start = matches[i].start;
        final end = matches[i + span - 1].end;
        final candidate = TextNormalizer.tokenize(
          widget.text.substring(start, end),
          dropFillers: false,
        ).join(' ');
        if (candidate == wanted) return (start, end);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.style ??
        const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.3, color: Palette.ink);
    final range = _range;

    if (range == null) {
      return Text(widget.text, textAlign: widget.textAlign, style: baseStyle);
    }

    final (start, end) = range;
    Widget build(double glow) => RichText(
          textAlign: widget.textAlign,
          textScaler: MediaQuery.textScalerOf(context),
          text: TextSpan(
            style: baseStyle.copyWith(color: Palette.ink),
            children: [
              TextSpan(text: widget.text.substring(0, start)),
              TextSpan(
                text: widget.text.substring(start, end),
                style: baseStyle.copyWith(
                  color: Palette.ink,
                  fontWeight: FontWeight.w800,
                  background: Paint()
                    ..color = Palette.highlight.withValues(alpha: glow)
                    ..strokeWidth = 8
                    ..strokeJoin = StrokeJoin.round
                    ..style = PaintingStyle.fill,
                  decoration: TextDecoration.underline,
                  decorationThickness: 2.5,
                  decorationColor: Palette.lemonShade,
                ),
              ),
              TextSpan(text: widget.text.substring(end)),
            ],
          ),
        );

    final pulse = _pulse;
    if (pulse == null) return build(0.8);
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) => build(0.45 + 0.45 * pulse.value),
    );
  }
}

/// The name badge that pops above an avatar's head when they introduce
/// themselves — teaching without translation.
class NameBadge extends StatelessWidget {
  const NameBadge({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Palette.lemon, width: 2.5),
          boxShadow: AppTheme.softShadow(lift: 0.7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Palette.lemonLit, shape: BoxShape.circle),
              child: const VoxelIcon(iconKey: 'person', size: 14),
            ),
            const SizedBox(width: 8),
            Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A concrete-noun icon that pops in beside the avatar as the word is spoken.
class CueIconBubble extends StatelessWidget {
  const CueIconBubble({super.key, required this.iconKey});

  final String iconKey;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 480),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Palette.white,
          shape: BoxShape.circle,
          boxShadow: AppTheme.softShadow(),
        ),
        child: VoxelIcon(iconKey: iconKey, size: 40),
      ),
    );
  }
}
