import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/avatar.dart';
import '../../data/models/rewards.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// Your character, your record, your wardrobe.
///
/// Badges live here (they're a record of what you did); things to wear are
/// put on here and then show up on your character out in the world.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final profile = session.profile;
    // Signing out clears the session while this screen is still on its way
    // off-stage, so it has to survive a frame with no profile.
    if (profile == null) return const Scaffold(body: SizedBox.expand());
    final content = session.services.content;
    final progress = session.progress;

    final owned = progress.cosmetics
        .map(content.cosmetic)
        .whereType<CosmeticItem>()
        .toList();
    final met = progress.stations.length;

    return Scaffold(
      appBar: AppBar(title: const Text('You')),
      body: SafeArea(
        child: ReadableWidth(
          maxWidth: 640,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              // Hero card.
              Container(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Palette.lemonLit, Color(0xFFFFF4E4)],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: AppTheme.softShadow(),
                ),
                child: Row(
                  children: [
                    AvatarSprite(
                      config: profile.avatar,
                      cosmeticSprites: session.equippedSprites,
                      height: 132,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${profile.language.englishName} · ${profile.level.label}',
                            style: const TextStyle(
                              color: Palette.inkSoft,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              SoftPill(
                                label: '${progress.streakDays(DateTime.now())}',
                                materialIcon:
                                    Icons.local_fire_department_rounded,
                              ),
                              SoftPill(
                                label: '${progress.totalStars}',
                                icon: 'star',
                              ),
                              SoftPill(
                                label: '$met met',
                                materialIcon: Icons.people_alt_rounded,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const _Heading('Badges'),
              if (content.badgesFor(session.language).isEmpty)
                const Text('No badges yet.')
              else
                LayoutBuilder(
                  builder: (context, c) {
                    final columns = c.maxWidth > 460 ? 3 : 2;
                    final width = (c.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final badge in content.badgesFor(session.language))
                          SizedBox(
                            width: width,
                            child: _BadgeTile(
                              badge: badge,
                              earned: progress.hasBadge(badge.id),
                            ),
                          ),
                      ],
                    );
                  },
                ),

              const _Heading('Wardrobe'),
              if (owned.isEmpty)
                const VoxelPanel(
                  child: Text(
                    'Finish conversations to earn things to wear.',
                    style: TextStyle(color: Palette.inkSoft),
                  ),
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
                        equipped: progress.equipped[item.slot.id] == item.id,
                        onTap: () {
                          final isOn =
                              progress.equipped[item.slot.id] == item.id;
                          session.equip(item.slot.id, isOn ? null : item.id);
                        },
                      ),
                  ],
                ),
              const SizedBox(height: 28),
              VoxelButton(
                label: 'Sign out',
                materialIcon: Icons.logout_rounded,
                color: Palette.grayLit,
                onPressed: () async {
                  // Leave this screen *before* clearing the session: signing
                  // out swaps in the sign-in screen, which disposes this one.
                  final navigator = Navigator.of(context);
                  navigator.popUntil((route) => route.isFirst);
                  await session.signOut();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
      child: SectionLabel(text),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.earned});

  final BadgeDef badge;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          '${badge.name}, ${earned ? 'earned' : 'not earned yet'}. ${badge.description}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: earned ? Palette.white : Palette.grayLit,
          borderRadius: BorderRadius.circular(20),
          boxShadow: earned ? AppTheme.softShadow(lift: 0.6) : null,
          border: Border.all(color: Palette.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: earned ? Palette.lemonLit : Palette.gray,
                shape: BoxShape.circle,
              ),
              child: Opacity(
                opacity: earned ? 1 : 0.35,
                child: VoxelIcon(iconKey: badge.icon, size: 32),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              badge.name,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: earned ? Palette.ink : Palette.inkSoft,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              badge.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: Palette.inkSoft,
                height: 1.3,
              ),
            ),
          ],
        ),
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

  /// The player's own avatar, so the preview shows the item on *them*.
  final AvatarConfig config;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: equipped,
      label: '${item.name}, ${equipped ? 'worn' : 'tap to wear'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 108,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: equipped ? Palette.lemonLit : Palette.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: equipped ? Palette.lemonShade : Palette.line,
              width: 1.5,
            ),
            boxShadow: AppTheme.softShadow(lift: 0.5),
          ),
          child: Column(
            children: [
              CosmeticPreview(config: config, sprite: item.sprite, height: 64),
              const SizedBox(height: 8),
              Text(
                item.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              Text(
                equipped ? 'Wearing' : 'Tap to wear',
                style: const TextStyle(fontSize: 11, color: Palette.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
