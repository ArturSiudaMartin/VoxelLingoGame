import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/progress.dart';
import '../../services/progression_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// End-of-conversation celebration.
///
/// Completion is the achievement; stars and badges are the flourish. There's
/// no failure state on purpose — finishing the conversation at all is what
/// unlocks the next one.
Future<void> showConversationResult(
  BuildContext context, {
  required double accuracy,
  required ProgressionReward reward,
  String? speakerName,
  int hintsUsed = 0,
}) {
  final rank = StationRank.fromAccuracy(accuracy);
  final percent = (accuracy * 100).round();
  HapticFeedback.mediumImpact();

  final headline = switch (rank) {
    StationRank.perfect => '¡Perfecto!',
    StationRank.great => '¡Muy bien!',
    StationRank.good => '¡Bien hecho!',
    StationRank.completed => '¡Lo has conseguido!',
  };

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Palette.ink.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 380),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: Tween(begin: 0.88, end: 1.0).animate(curved), child: child),
      );
    },
    pageBuilder: (context, _, _) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
              decoration: BoxDecoration(
                color: Palette.cream,
                borderRadius: BorderRadius.circular(28),
                boxShadow: AppTheme.softShadow(lift: 1.6),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StarBurst(stars: rank.stars),
                    const SizedBox(height: 12),
                    Text(
                      headline,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      speakerName == null
                          ? 'Conversation complete'
                          : 'You talked with $speakerName',
                      style: const TextStyle(color: Palette.inkSoft, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(value: '$percent%', label: 'understood'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            value: hintsUsed == 0 ? 'None' : '$hintsUsed',
                            label: hintsUsed == 1 ? 'hint used' : 'hints used',
                          ),
                        ),
                      ],
                    ),
                    if (reward.badges.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      for (final badge in reward.badges)
                        _RewardRow(
                          icon: badge.icon,
                          eyebrow: 'New badge',
                          title: badge.name,
                          body: badge.description,
                        ),
                    ],
                    for (final item in reward.cosmetics)
                      _RewardRow(
                        icon: 'badge',
                        eyebrow: 'New to wear',
                        title: item.name,
                        body: 'Find it in your wardrobe.',
                      ),
                    for (final city in reward.unlockedCities)
                      _RewardRow(
                        icon: 'map',
                        eyebrow: 'New city',
                        title: '${city.name} unlocked',
                        body: 'Pick it on the map to travel there.',
                      ),
                    const SizedBox(height: 20),
                    VoxelButton(
                      label: 'Continue',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Palette.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.softShadow(lift: 0.4),
      ),
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: Palette.inkSoft, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _RewardRow extends StatelessWidget {
  const _RewardRow({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  final String icon;
  final String eyebrow;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Palette.lemonLit,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(color: Palette.white, shape: BoxShape.circle),
            child: VoxelIcon(iconKey: icon, size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(eyebrow),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                Text(body, style: const TextStyle(fontSize: 12.5, color: Palette.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Three stars popping in one after another, the earned ones in butter.
class _StarBurst extends StatelessWidget {
  const _StarBurst({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 3; i++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 500 + i * 180),
            curve: Interval(i * 0.25, 1, curve: Curves.elasticOut),
            builder: (context, t, child) => Transform.scale(scale: t, child: child),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: i == 1 ? 0 : 8),
              child: Opacity(
                opacity: i < stars ? 1 : 0.2,
                child: VoxelIcon(iconKey: 'star', size: i == 1 ? 54 : 42),
              ),
            ),
          ),
      ],
    );
  }
}
