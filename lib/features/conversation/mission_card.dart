import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';

/// What you're here to do, and how far through it you are — the quest
/// tracker from an adventure game, in one line.
class MissionCard extends StatelessWidget {
  const MissionCard({super.key, 
    required this.title,
    required this.place,
    required this.planned,
    required this.answered,
  });

  final String title;
  final String? place;
  final int planned;
  final int answered;

  @override
  Widget build(BuildContext context) {
    final dots = planned.clamp(1, 8);
    final filled = (answered / planned * dots).round().clamp(0, dots);
    return Semantics(
      label: 'Mission: $title. $answered of $planned answers.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
        decoration: BoxDecoration(
          color: Palette.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppTheme.softShadow(lift: 0.6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.flag_rounded,
                  size: 15,
                  color: Palette.peachDeep,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title.isEmpty ? (place ?? 'Conversation') : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < dots; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      height: 6,
                      margin: EdgeInsets.only(right: i == dots - 1 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: i < filled ? Palette.lemonShade : Palette.gray,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
