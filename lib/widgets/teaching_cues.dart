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
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// Finds the highlighted word's character range, comparing normalised forms
  /// so "Café" matches a target of "cafe".
  (int, int)? _range() {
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
        const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.3);
    final range = _range();

    if (range == null) {
      return Text(widget.text, textAlign: widget.textAlign, style: baseStyle);
    }

    final (start, end) = range;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final glow = 0.55 + 0.45 * _pulse.value;
        return RichText(
          textAlign: widget.textAlign,
          text: TextSpan(
            style: baseStyle.copyWith(color: Palette.ink),
            children: [
              TextSpan(text: widget.text.substring(0, start)),
              TextSpan(
                text: widget.text.substring(start, end),
                style: baseStyle.copyWith(
                  color: Palette.ink,
                  fontWeight: FontWeight.w900,
                  background: Paint()
                    ..color = Palette.highlight.withValues(alpha: glow)
                    ..strokeJoin = StrokeJoin.round,
                  decoration: TextDecoration.underline,
                  decorationThickness: 3,
                  decorationColor: Palette.ink,
                ),
              ),
              TextSpan(text: widget.text.substring(end)),
            ],
          ),
        );
      },
    );
  }
}

/// The name badge that pops above an avatar's head when they introduce
/// themselves — the brief's example of teaching without translation.
class NameBadge extends StatelessWidget {
  const NameBadge({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Palette.lemon,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: Palette.ink, width: AppTheme.outline),
          boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const VoxelIcon(iconKey: 'person', size: 16),
            const SizedBox(width: 8),
            Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15,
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
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Palette.white,
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: Palette.ink, width: AppTheme.outline),
          boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
        ),
        child: VoxelIcon(iconKey: iconKey, size: 34),
      ),
    );
  }
}
