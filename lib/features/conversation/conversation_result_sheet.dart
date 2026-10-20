import 'package:flutter/material.dart';

import '../../data/models/progress.dart';
import '../../services/progression_service.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// End-of-conversation celebration.
///
/// Completion is the achievement; stars and badges are the flourish. There's
/// no failure state here on purpose — finishing the conversation at all is
/// what unlocks the next one.
Future<void> showConversationResult(
  BuildContext context, {
  required double accuracy,
  required ProgressionReward reward,
}) {
  final rank = StationRank.fromAccuracy(accuracy);
  final percent = (accuracy * 100).round();

  return showDialog<void>(
    context: context,
    // Tapping outside closes it like any other popup in the app — the
    // reward's already been saved by the time this shows, so dismissing
    // early loses nothing.
    barrierDismissible: true,
    barrierColor: Palette.ink.withValues(alpha: 0.55),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: VoxelPanel(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '¡Bien hecho!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            StarRow(stars: rank.stars, size: 34),
            const SizedBox(height: 8),
            Text(
              rank == StationRank.perfect
                  ? 'Perfect — $percent% understood'
                  : '$percent% understood',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Palette.inkSoft,
              ),
            ),
            if (reward.badges.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Divider(color: Palette.gray, thickness: 2),
              const SizedBox(height: 10),
              const Text(
                'NEW BADGE',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              for (final badge in reward.badges)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      VoxelIcon(iconKey: badge.icon, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              badge.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              badge.description,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Palette.inkSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (reward.cosmetics.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final item in reward.cosmetics)
                Text(
                  'You can now wear: ${item.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
            ],
            if (reward.unlockedCities.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final city in reward.unlockedCities)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const VoxelIcon(iconKey: 'map', size: 20),
                    const SizedBox(width: 8),
                    Text(
                      '${city.name} unlocked',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 20),
            VoxelButton(
              label: 'Continue',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
