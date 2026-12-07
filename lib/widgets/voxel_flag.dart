import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'backgrounds/flag_palette.dart';

/// A country's flag as a small chunky block.
///
/// Same colour source as the flags flying on the globe, so the one you pick
/// here is visibly the one planted in that country on the sign-in screen.
class VoxelFlag extends StatelessWidget {
  const VoxelFlag({super.key, required this.countryId, this.height = 34});

  /// 'spain', 'sweden' or 'germany': matches [FlagColours].
  final String countryId;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: height * 1.5,
      height: height,
      decoration: BoxDecoration(
        border: Border.all(
          color: Palette.ink.withValues(alpha: 0.12),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(height * 0.18),
        boxShadow: AppTheme.softShadow(lift: 0.4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height * 0.16),
        child: CustomPaint(painter: _FlagPainter(countryId)),
      ),
    );
  }
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.countryId);

  final String countryId;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in FlagColours.patchesFor(countryId)) {
      canvas.drawRect(
        Rect.fromLTRB(
          p.left * size.width,
          p.top * size.height,
          p.right * size.width,
          p.bottom * size.height,
        ),
        Paint()..color = p.color,
      );
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.countryId != countryId;
}

/// The flag with the language and country beside it, as one tappable block.
class LanguageFlagRow extends StatelessWidget {
  const LanguageFlagRow({
    super.key,
    required this.countryId,
    required this.languageName,
    required this.countryName,
    this.enabled = true,
  });

  final String countryId;
  final String languageName;
  final String countryName;

  /// False for a language that isn't ready yet: no arrow, nothing to tap.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        VoxelFlag(countryId: countryId, height: 38),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                languageName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Palette.ink,
                ),
              ),
              Text(
                countryName,
                style: const TextStyle(
                  color: Palette.inkSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (enabled)
          const Icon(
            Icons.arrow_forward_rounded,
            size: 24,
            color: Palette.inkSoft,
          ),
      ],
    );
  }
}

/// Panel colour for rows that carry body text over artwork.
///
/// Nearly opaque on purpose: the translucent default is fine behind a heading
/// but makes small text fight whatever the globe puts behind it.
const Color readableSurface = Color(0xFAFFFFFF);

/// Keeps the outline weight consistent with the rest of the chunky UI.
const double flagOutline = AppTheme.outline;
