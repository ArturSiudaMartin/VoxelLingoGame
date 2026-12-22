import 'package:flutter/material.dart';
import '../../data/models/world.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// About the selected city, with the way in.
class CityCard extends StatelessWidget {
  const CityCard({super.key, 
    required this.city,
    required this.met,
    required this.unlocked,
    required this.lockReason,
    required this.pathName,
    required this.onEnter,
  });

  final CityDef city;
  final int met;
  final bool unlocked;
  final String lockReason;
  final String? pathName;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final total = city.stations.length;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: VoxelPanel(
        key: ValueKey(city.id),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        radius: 24,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: unlocked ? Palette.lemonLit : Palette.lilac,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: VoxelIcon(
                    iconKey: city.pathId == 'food' ? 'paella' : 'suitcase',
                    size: 30,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        city.name,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [?pathName, ?city.streetName].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Palette.inkSoft,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (unlocked) ...[
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : met / total,
                        minHeight: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$met of $total met',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: Palette.inkSoft,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              VoxelButton(
                label: met == 0
                    ? 'Walk into ${city.name}'
                    : (met == total ? 'Visit again' : 'Keep exploring'),
                materialIcon: Icons.directions_walk_rounded,
                onPressed: onEnter,
              ),
            ] else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Palette.grayLit,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_rounded, color: Palette.inkSoft),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lockReason,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
