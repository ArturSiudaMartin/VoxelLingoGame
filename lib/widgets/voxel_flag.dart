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

  /// 'spain' or 'germany' — matches [FlagColours].
  final String countryId;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bands = FlagColours.bandsFor(countryId);
    // Spain's middle band is double height, like the real flag; Germany's are
    // even thirds.
    final weights = countryId == 'spain'
        ? const [0.25, 0.5, 0.25]
        : List<double>.filled(bands.length, 1 / bands.length);

    return Container(
      width: height * 1.5,
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: Palette.ink.withValues(alpha: 0.12), width: 1),
        borderRadius: BorderRadius.circular(height * 0.18),
        boxShadow: AppTheme.softShadow(lift: 0.4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height * 0.16),
        child: Column(
          children: [
            for (var i = 0; i < bands.length; i++)
              Expanded(
                flex: (weights[i] * 100).round(),
                child: ColoredBox(
                  color: bands[i],
                  child: const SizedBox(width: double.infinity),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The flag with the language and country beside it, as one tappable block.
class LanguageFlagRow extends StatelessWidget {
  const LanguageFlagRow({
    super.key,
    required this.countryId,
    required this.languageName,
    required this.countryName,
  });

  final String countryId;
  final String languageName;
  final String countryName;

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
        const Icon(Icons.arrow_forward_rounded, size: 24, color: Palette.inkSoft),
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
