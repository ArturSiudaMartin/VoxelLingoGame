import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/avatar.dart';
import '../../data/models/rewards.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/dotted_surface.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// Character, badges and wardrobe.
///
/// Badges live here (they're a record of what you did); cosmetics are equipped
/// here and then show up on the character out in the world.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final profile = session.profile;
    // Signing out clears the session while this screen is still on its way
    // off-stage, so it has to survive a frame with no profile.
    if (profile == null) return const DottedScaffold(body: SizedBox.expand());
    final content = session.services.content;

    final owned = session.progress.cosmetics
        .map(content.cosmetic)
        .whereType<CosmeticItem>()
        .toList();

    final equippedSprites = session.equippedSprites;

    return DottedScaffold(
      appBar: AppBar(title: const Text('PROFILE')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            VoxelPanel(
              child: Row(
                children: [
                  AvatarSprite(
                    config: profile.avatar,
                    cosmeticSprites: equippedSprites,
                    height: 130,
                    nameTag: profile.displayName,
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.displayName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${profile.language.englishName} · ${profile.level.label}',
                          style: const TextStyle(color: Palette.inkSoft),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const VoxelIcon(iconKey: 'star', size: 20),
                            const SizedBox(width: 6),
                            Text(
                              '${session.progress.totalStars}',
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(width: 14),
                            const VoxelIcon(iconKey: 'badge', size: 20),
                            const SizedBox(width: 6),
                            Text(
                              '${session.progress.badges.length}',
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const _SectionTitle('BADGES'),
            const SizedBox(height: 10),
            if (content.badges.isEmpty)
              const Text('No badges defined yet.')
            else
              ...content.badges.map((badge) {
                final earned = session.progress.hasBadge(badge.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: VoxelPanel(
                    color: earned ? Palette.white : Palette.grayShade,
                    shadow: earned,
                    child: Row(
                      children: [
                        Opacity(
                          opacity: earned ? 1 : 0.35,
                          child: VoxelIcon(iconKey: badge.icon, size: 40),
                        ),
                        const SizedBox(width: 14),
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
                        if (earned)
                          const Icon(Icons.check_circle_rounded, color: Palette.ink),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 24),
            const _SectionTitle('WARDROBE'),
            const SizedBox(height: 10),
            if (owned.isEmpty)
              const Text(
                'Finish conversations to earn things to wear.',
                style: TextStyle(color: Palette.inkSoft),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in owned)
                    _CosmeticChip(
                      item: item,
                      config: profile.avatar,
                      equipped: session.progress.equipped[item.slot.id] == item.id,
                      onTap: () {
                        final isOn =
                            session.progress.equipped[item.slot.id] == item.id;
                        session.equip(item.slot.id, isOn ? null : item.id);
                      },
                    ),
                ],
              ),
            const SizedBox(height: 30),
            VoxelButton(
              label: 'Sign out',
              color: Palette.white,
              onPressed: () async {
                // Leave this screen *before* clearing the session. Signing out
                // makes the root router swap in the auth screen, which disposes
                // this one — touching its Navigator afterwards would be a use
                // of a deactivated context.
                final navigator = Navigator.of(context);
                navigator.popUntil((route) => route.isFirst);
                await session.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        letterSpacing: 1.8,
        fontSize: 13,
      ),
    );
  }
}

class _CosmeticChip extends StatelessWidget {
  const _CosmeticChip({
    required this.item,
    required this.config,
    required this.equipped,
    required this.onTap,
  });

  final CosmeticItem item;

  /// The player's own avatar, so the preview shows the item on *them* rather
  /// than on a generic body.
  final AvatarConfig config;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 104,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: equipped ? Palette.lemon : Palette.white,
          border: Border.all(color: Palette.ink, width: 3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            CosmeticPreview(config: config, sprite: item.sprite, height: 64),
            const SizedBox(height: 8),
            Text(
              item.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
            ),
            Text(
              equipped ? 'Worn' : 'Tap to wear',
              style: const TextStyle(fontSize: 10, color: Palette.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}
