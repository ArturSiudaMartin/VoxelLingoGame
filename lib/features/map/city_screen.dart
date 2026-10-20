import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/building_route.dart';
import '../../widgets/grid_painter.dart';
import '../../widgets/joystick.dart';
import '../../widgets/voxel_sprite.dart';
import '../conversation/conversation_screen.dart';
import 'city_ground_painter.dart';
import 'city_mini_map.dart';
import 'city_view_model.dart';
import 'objective_markers.dart';
import 'player_controller.dart';
import 'station_sheet.dart';

/// A walkable city.
///
/// The world is larger than the screen and the camera follows the player, who
/// is driven by the joystick bottom-right. Paths link the stations, buildings
/// block movement, and the person you need next is signposted — a yellow arrow
/// over their head when they're in view, an edge arrow pointing the way when
/// they aren't.
class CityScreen extends StatefulWidget {
  const CityScreen({super.key, required this.cityId});

  final String cityId;

  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  bool _mapOpen = false;
  bool _busy = false;

  CityGeometry? _geometry;
  PlayerController? _player;

  /// The player and every NPC render at this same height, so they read as one
  /// consistent cast rather than the player looming over (or shrinking next
  /// to) whoever they're talking to.
  static const double _characterHeight = CityScale.character;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _player?.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastTick;
    _lastTick = elapsed;

    final player = _player;
    if (player == null) return;
    // Only redraw when the controller says something moved: a standing
    // player costs no frames.
    if (player.tick(delta)) setState(() {});
  }

  /// Frozen while the map is up or a sheet is open. Routed through the
  /// controller so held input is dropped at the same moment, and the ticker
  /// is muted so a city sitting behind a conversation doesn't wake every
  /// frame to confirm nobody moved.
  void _setFrozen() {
    final frozen = _mapOpen || _busy;
    _player?.frozen = frozen;
    _ticker?.muted = frozen;
  }

  /// The station the learner should visit next: the first unlocked, unfinished
  /// one in authored order.
  StationDef? _nextObjective(Session session, CityDef city) {
    for (final station in city.stations) {
      if (session.progress.hasCompleted(station.id)) continue;
      if (!session.progression.isStationUnlocked(station, session.progress)) {
        continue;
      }
      return station;
    }
    return null;
  }

  Future<void> _openStation(StationDef station, Session session) async {
    final npc = session.world.npc(station.npcId);
    if (npc == null) return;

    setState(() {
      _busy = true;
      _setFrozen();
    });
    final choice = await showStationSheet(
      context: context,
      station: station,
      npc: npc,
      alreadyDone: session.progress.hasCompleted(station.id),
    );
    if (!mounted) return;

    // Going in and coming back out are the same door: the route fades and
    // settles on push and plays backwards on pop, and the NPC's sprite is
    // Hero-linked to the conversation stage.
    switch (choice) {
      case StationChoice.talk:
        await Navigator.of(context).push<ConversationOutcome>(
          BuildingRoute(
            builder: (_) => ConversationScreen(
              conversationId: station.conversationId,
              stationId: station.id,
            ),
          ),
        );
      case StationChoice.review:
        if (!mounted) return;
        await Navigator.of(context).push<void>(
          BuildingRoute(
            builder: (_) => PastConversationScreen(station: station, npc: npc),
          ),
        );
      case StationChoice.leave:
      case null:
        break;
    }

    if (mounted) {
      setState(() {
        _busy = false;
        _setFrozen();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final layout = Layout.of(context);
    final city = session.world.city(widget.cityId);

    if (city == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('City')),
        body: const Center(child: Text('City not found in content.')),
      );
    }

    return Scaffold(
      backgroundColor: Palette.white,
      appBar: AppBar(title: Text(city.name.toUpperCase())),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);

          // Built once per city/viewport, and the player is dropped at the
          // arrival point the first time.
          final geometry = _geometry ??= CityGeometry.forViewport(city, viewport);
          final player = _player ??= PlayerController(geometry: geometry);

          final camera = geometry.cameraFor(player.position, viewport);
          final objective = _nextObjective(session, city);
          final inReach = player.stationInReach(
            (station) =>
                session.progression.isStationUnlocked(station, session.progress),
          );

          return Stack(
            // Every child here is Positioned, and positioned children don't
            // size a Stack — without this the Stack collapses to nothing and
            // the whole city vanishes, leaving the bare Scaffold behind.
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: CityGroundPainter(geometry: geometry, camera: camera),
                ),
              ),

              // Scenery, people and the player, all drawn back to front by
              // world y-position so a tall building in front of the player
              // actually occludes them instead of the player always winning.
              ..._worldLayer(geometry, camera, session, objective, player, inReach),

              // Signpost to the next person when they're off screen.
              if (objective != null)
                _offScreenPointer(geometry, camera, viewport, objective, session),

              // Walk-up prompt. Animated in and out so it reads as the
              // person noticing you, not a button flickering as you pass.
              Positioned(
                left: 0,
                right: 0,
                bottom: layout.s(26),
                child: IgnorePointer(
                  ignoring: inReach == null || _mapOpen,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.85, end: 1.0).animate(animation),
                        child: child,
                      ),
                    ),
                    child: inReach != null && !_mapOpen
                        ? _interactPrompt(inReach, session, layout)
                        : const SizedBox.shrink(),
                  ),
                ),
              ),

              // HUD.
              if (!_mapOpen)
                Positioned(
                  right: layout.s(14),
                  top: layout.s(14),
                  child: _MapButton(
                    onTap: () => setState(() {
                      _mapOpen = true;
                      _setFrozen();
                    }),
                  ),
                ),
              if (!_mapOpen)
                Positioned(
                  right: layout.s(18),
                  bottom: layout.s(18),
                  child: Joystick(
                    size: layout.s(118),
                    enabled: !_busy,
                    onChanged: player.setInput,
                  ),
                ),

              if (_mapOpen)
                Positioned.fill(
                  child: CityMiniMap(
                    geometry: geometry,
                    player: player.position,
                    session: session,
                    onClose: () => setState(() {
                      _mapOpen = false;
                      _setFrozen();
                    }),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Props and NPCs, sorted by how far down the world they sit so that
  /// standing behind a building actually looks like it.
  List<Widget> _worldLayer(
    CityGeometry geometry,
    Offset camera,
    Session session,
    StationDef? objective,
    PlayerController player,
    StationDef? inReach,
  ) {
    final items = <({double depth, Widget widget})>[];

    for (final prop in geometry.placedProps) {
      final art = prop.art;
      final label = prop.def.label;
      items.add((
        depth: prop.rect.bottom,
        widget: Positioned(
          left: prop.rect.left - camera.dx,
          top: prop.rect.top - camera.dy,
          width: prop.rect.width,
          height: prop.rect.height,
          // clipBehavior none so a landmark's name tag, positioned above
          // this exact box, isn't cut off at the box's own edge.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: CustomPaint(painter: VoxelGridPainter(art.rows))),
              if (label != null)
                Positioned(
                  top: -22,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Palette.ink,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Palette.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ));
    }

    for (final station in geometry.city.stations) {
      final npc = session.world.npc(station.npcId);
      final at = geometry.stationPosition(station);
      final unlocked =
          session.progression.isStationUnlocked(station, session.progress);
      final done = session.progress.hasCompleted(station.id);
      final spriteWidth = VoxelSprite.widthFor(
        npc?.sprite ?? 'civilian',
        assetKey: npc?.assetKey,
        height: _characterHeight,
      );
      // Someone you've walked up to turns to face you — sprites are drawn
      // facing right, so they flip when the player is on their left.
      final facesPlayer =
          inReach?.id == station.id && player.position.dx < at.dx;

      items.add((
        depth: at.dy,
        widget: Positioned(
          // Same nominal height as the player (_characterHeight), and
          // centred on the sprite's real width rather than a fixed guess —
          // painted and generated art aren't the same width for the same
          // height, so a single constant can't centre both.
          left: at.dx - camera.dx - spriteWidth / 2,
          top: at.dy - camera.dy - _characterHeight * (96 / 84),
          child: Opacity(
            opacity: unlocked ? 1 : 0.45,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (objective?.id == station.id)
                  const ObjectiveArrow()
                else if (done)
                  const VoxelIcon(iconKey: 'star', size: 18)
                else if (!unlocked)
                  const Icon(Icons.lock_rounded, size: 20, color: Palette.ink),
                Hero(
                  tag: npcHeroTag(station.npcId),
                  child: VoxelSprite(
                    spriteKey: npc?.sprite ?? 'civilian',
                    assetKey: npc?.assetKey,
                    height: _characterHeight,
                    flip: facesPlayer,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Palette.ink,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    npc?.name ?? station.name,
                    style: const TextStyle(
                      color: Palette.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ));
    }

    // The player belongs in the same depth order as everyone else — without
    // this a tall building "in front of" the player would still be drawn
    // behind them, looking like the player is standing on its roof.
    final at = player.position;
    final avatar = session.avatar;
    items.add((
      depth: at.dy,
      widget: Positioned(
        left: at.dx - camera.dx -
            AvatarSprite.widthFor(avatar, height: _characterHeight) / 2,
        // Feet on the position, so the player stands where the collision
        // body is rather than floating a head above it.
        top: at.dy - camera.dy -
            _characterHeight * AvatarSprite.feetFraction(avatar) -
            player.walkBob,
        child: AvatarSprite(
          config: avatar,
          cosmeticSprites: session.equippedSprites,
          height: _characterHeight,
          flip: player.facingLeft,
          pose: player.pose,
          nameTag: session.requireProfile.displayName,
        ),
      ),
    ));

    items.sort((a, b) => a.depth.compareTo(b.depth));
    return [for (final item in items) item.widget];
  }

  Widget _offScreenPointer(
    CityGeometry geometry,
    Offset camera,
    Size viewport,
    StationDef objective,
    Session session,
  ) {
    final at = geometry.stationPosition(objective) - camera;
    final onScreen = at.dx > 0 &&
        at.dx < viewport.width &&
        at.dy > 0 &&
        at.dy < viewport.height;
    if (onScreen) return const SizedBox.shrink();

    return OffScreenPointer(
      target: at,
      viewport: viewport,
      label: session.world.npc(objective.npcId)?.name ?? objective.name,
    );
  }

  Widget _interactPrompt(StationDef station, Session session, Layout layout) {
    final npc = session.world.npc(station.npcId);
    final done = session.progress.hasCompleted(station.id);

    return Center(
      // Keyed per station so switching from one person to another animates
      // as a new prompt rather than the old one changing its label.
      key: ValueKey(station.id),
      child: Semantics(
        button: true,
        // One node for the whole prompt: the text inside says the same thing.
        excludeSemantics: true,
        label: 'Talk to ${npc?.name ?? station.name}',
        child: GestureDetector(
          onTap: () => _openStation(station, session),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: layout.s(18),
              vertical: layout.s(12),
            ),
            margin: EdgeInsets.only(right: layout.s(150)),
            decoration: BoxDecoration(
              color: Palette.lemon,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: Palette.ink, width: AppTheme.outline),
              boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.record_voice_over_rounded, size: 20),
                const SizedBox(width: 8),
                // Flexible: the prompt shares the bottom edge with the
                // joystick, and a long name on a narrow phone has to
                // truncate rather than spill under the stick.
                Flexible(
                  child: Text(
                    done
                        ? 'Talk to ${npc?.name ?? station.name} again'
                        : 'Talk to ${npc?.name ?? station.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open the city map',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Palette.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(color: Palette.ink, width: AppTheme.outline),
            boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
          ),
          child: const VoxelIcon(iconKey: 'map', size: 30),
        ),
      ),
    );
  }
}
