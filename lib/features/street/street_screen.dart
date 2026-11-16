import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../art/art_registry.dart';
import '../../art/avatar_parts.dart' show AvatarPose;
import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/building_route.dart';
import '../conversation/conversation_screen.dart';
import '../map/objective_markers.dart';
import '../map/station_sheet.dart';
import 'street_layout.dart';
import 'street_painter.dart';

/// A city as one straight street, walked forward.
///
/// Hold the walk button to go, let go to stop. The famous landmarks line the
/// street in order, each with someone standing out front; walk up to them
/// and they offer to talk. There's no turning round — "Back to the start"
/// returns you to the beginning — so the street is a route through the city
/// rather than a place to wander.
class StreetScreen extends StatefulWidget {
  const StreetScreen({super.key, required this.cityId});

  final String cityId;

  @override
  State<StreetScreen> createState() => _StreetScreenState();
}

class _StreetScreenState extends State<StreetScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  StreetLayout? _layout;

  /// The camera's position along the street. The player stands a fixed
  /// distance in front of it.
  double _cameraZ = 0;
  bool _placed = false;

  bool _walking = false;
  bool _busy = false;
  double _stridePhase = 0;

  /// Generated NPC art, decoded for the painter, by asset path.
  final Map<String, ui.Image> _images = {};

  /// Walking pace, metres per second.
  static const double _speed = 7.5;

  @override
  void dispose() {
    _ticker.dispose();
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  StreetLayout _layoutFor(CityDef city, Session session) {
    final existing = _layout;
    if (existing != null) return existing;
    final layout = StreetLayout.forCity(city);
    _layout = layout;
    for (final stop in layout.stops) {
      final npc = session.world.npc(stop.station.npcId);
      if (npc != null) _loadArt(npc.assetKey ?? npc.sprite);
    }
    return layout;
  }

  /// The painter can't draw an asset straight from its path, so generated
  /// art is decoded up front. Until it arrives the painted voxel version
  /// stands in.
  void _loadArt(String key) {
    final path = ArtRegistry.instance.pathFor(key);
    if (path == null || _images.containsKey(path)) return;
    final stream = AssetImage(path).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        stream.removeListener(listener);
        if (!mounted) {
          info.dispose();
          return;
        }
        setState(() => _images[path] = info.image);
      },
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastTick;
    _lastTick = elapsed;
    final layout = _layout;
    if (layout == null || !_walking || _busy) return;

    final seconds = delta.inMicroseconds / 1e6;
    final end = layout.length - StreetCamera.playerAhead;
    final next = math.min(_cameraZ + _speed * seconds, end);
    setState(() {
      _cameraZ = next;
      _stridePhase += seconds * 9;
      if (next >= end) _stopWalking();
    });
  }

  void _startWalking() {
    if (_busy || _walking) return;
    setState(() => _walking = true);
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _stopWalking() {
    _walking = false;
    _stridePhase = 0;
    if (_ticker.isActive) _ticker.stop();
  }

  AvatarPose get _pose {
    if (!_walking) return AvatarPose.idle;
    final quarter = (_stridePhase / math.pi) % 2;
    if (quarter < 0.5) return AvatarPose.strideA;
    if (quarter < 1.0) return AvatarPose.idle;
    if (quarter < 1.5) return AvatarPose.strideB;
    return AvatarPose.idle;
  }

  double get _walkBob => _walking ? 3.2 * math.sin(_stridePhase).abs() : 0;

  /// The first unlocked, unfinished stop in street order.
  StationDef? _nextObjective(Session session, CityDef city) {
    for (final station in city.stations) {
      if (session.progress.hasCompleted(station.id)) continue;
      if (!session.progression.isStationUnlocked(station, session.progress)) continue;
      return station;
    }
    return null;
  }

  Future<void> _openStation(StationDef station, Session session) async {
    final npc = session.world.npc(station.npcId);
    if (npc == null) return;

    setState(() {
      _stopWalking();
      _busy = true;
    });

    if (!session.progression.isStationUnlocked(station, session.progress)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(session.progression.lockReasonForStation(station, session.world)),
        ),
      );
      setState(() => _busy = false);
      return;
    }

    final choice = await showStationSheet(
      context: context,
      station: station,
      npc: npc,
      alreadyDone: session.progress.hasCompleted(station.id),
    );
    if (!mounted) return;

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
        await Navigator.of(context).push<void>(
          BuildingRoute(
            builder: (_) => PastConversationScreen(station: station, npc: npc),
          ),
        );
      case StationChoice.leave:
      case null:
        break;
    }

    if (mounted) setState(() => _busy = false);
  }

  Map<String, StopLook> _looks(StreetLayout layout, Session session) {
    return {
      for (final stop in layout.stops)
        if (session.world.npc(stop.station.npcId) case final npc?)
          stop.station.id: StopLook(
            spriteKey: npc.sprite,
            name: npc.name,
            image: _images[ArtRegistry.instance.pathFor(npc.assetKey ?? npc.sprite)],
            done: session.progress.hasCompleted(stop.station.id),
            locked: !session.progression.isStationUnlocked(stop.station, session.progress),
          ),
    };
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

    final street = _layoutFor(city, session);
    final objective = _nextObjective(session, city);
    if (!_placed) {
      _cameraZ = street.arrivalZ(objective);
      _placed = true;
    }

    return Scaffold(
      backgroundColor: Palette.grayLit,
      appBar: AppBar(title: Text(city.name.toUpperCase())),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          final camera = StreetCamera(viewport: viewport, cameraZ: _cameraZ);
          final looks = _looks(street, session);
          final inReach = street.stopInReach(camera.playerZ);
          final atEnd = _cameraZ >= street.length - StreetCamera.playerAhead - 0.01;

          return Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) =>
                    _tapScene(details.localPosition, street, camera, looks, session),
                child: CustomPaint(
                  painter: StreetPainter(
                    layout: street,
                    camera: camera,
                    looks: looks,
                    theme: StreetTheme.of(city.theme),
                  ),
                ),
              ),

              if (objective != null)
                ..._objectiveArrow(street, camera, looks, objective),

              _player(camera, session),

              // Route along the top: every stop, what's done, and where you
              // are on the way.
              Positioned(
                left: layout.s(12),
                right: layout.s(12),
                top: layout.s(10),
                child: _RouteBar(
                  street: street,
                  playerZ: camera.playerZ,
                  looks: looks,
                  objectiveId: objective?.id,
                  streetName: city.streetName ?? city.name,
                  onRestart: _cameraZ > 0.5 && !_busy
                      ? () => setState(() {
                            _stopWalking();
                            _cameraZ = 0;
                          })
                      : null,
                ),
              ),

              // Walk-up prompt.
              Positioned(
                left: layout.s(14),
                right: layout.s(150),
                bottom: layout.s(30),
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
                  child: inReach != null && !_busy
                      ? _TalkPrompt(
                          key: ValueKey(inReach.station.id),
                          look: looks[inReach.station.id],
                          done: session.progress.hasCompleted(inReach.station.id),
                          onTap: () => _openStation(inReach.station, session),
                        )
                      : atEnd
                          ? _EndOfStreet(
                              key: const ValueKey('end'),
                              streetName: city.streetName ?? city.name,
                            )
                          : const SizedBox.shrink(),
                ),
              ),

              Positioned(
                right: layout.s(16),
                bottom: layout.s(18),
                child: _WalkButton(
                  size: layout.s(120),
                  enabled: !_busy && !atEnd,
                  walking: _walking,
                  onDown: _startWalking,
                  onUp: () => setState(_stopWalking),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _tapScene(
    Offset at,
    StreetLayout street,
    StreetCamera camera,
    Map<String, StopLook> looks,
    Session session,
  ) {
    // Only people close enough to talk to — tapping someone far down the
    // street would skip the walk the screen is built around.
    for (final stop in street.stops) {
      final ahead = stop.z - camera.playerZ;
      if (ahead > 16 || ahead < -StreetLayout.reachBehind) continue;
      final look = looks[stop.station.id];
      if (look == null) continue;
      final rect = personRect(stop, look, camera);
      if (rect != null && rect.inflate(12).contains(at)) {
        _openStation(stop.station, session);
        return;
      }
    }
  }

  List<Widget> _objectiveArrow(
    StreetLayout street,
    StreetCamera camera,
    Map<String, StopLook> looks,
    StationDef objective,
  ) {
    for (final stop in street.stops) {
      if (stop.station.id != objective.id) continue;
      final look = looks[stop.station.id];
      if (look == null) return const [];
      final depth = stop.z - camera.cameraZ;
      if (depth > 90) return const [];
      final rect = personRect(stop, look, camera);
      if (rect == null) return const [];
      final size = (camera.scaleAt(stop.z) * 0.5).clamp(14.0, 30.0);
      // Above the name tag the painter draws over their head.
      final tagRoom = (camera.scaleAt(stop.z) * 0.22).clamp(8.0, 13.0) * 1.8 + 8;
      return [
        Positioned(
          left: rect.center.dx - size / 2,
          top: rect.top - tagRoom - size,
          child: IgnorePointer(child: ObjectiveArrow(size: size)),
        ),
      ];
    }
    return const [];
  }

  Widget _player(StreetCamera camera, Session session) {
    final avatar = session.avatar;
    final height = StreetLayout.personHeight * camera.scaleAt(camera.playerZ);
    final feet = camera.project(0, 0, camera.playerZ);
    return Positioned(
      left: feet.dx - AvatarSprite.widthFor(avatar, height: height) / 2,
      top: feet.dy - height * AvatarSprite.feetFraction(avatar) - _walkBob,
      child: IgnorePointer(
        child: AvatarSprite(
          config: avatar,
          cosmeticSprites: session.equippedSprites,
          height: height,
          pose: _pose,
        ),
      ),
    );
  }
}

/// Press and hold to walk. A held button rather than a tap-to-go so stopping
/// is just letting go, next to whoever caught your eye.
class _WalkButton extends StatelessWidget {
  const _WalkButton({
    required this.size,
    required this.enabled,
    required this.walking,
    required this.onDown,
    required this.onUp,
  });

  final double size;
  final bool enabled;
  final bool walking;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  Widget build(BuildContext context) {
    final offset = walking || !enabled ? 0.0 : 4.0;
    return Semantics(
      button: true,
      label: 'Hold to walk forward',
      child: Listener(
        onPointerDown: enabled ? (_) => onDown() : null,
        onPointerUp: (_) => onUp(),
        onPointerCancel: (_) => onUp(),
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 60),
            width: size,
            height: size,
            transform: Matrix4.translationValues(4 - offset, 4 - offset, 0),
            decoration: BoxDecoration(
              color: walking ? Palette.lemonShade : Palette.lemon,
              shape: BoxShape.circle,
              border: Border.all(color: Palette.ink, width: AppTheme.outline),
              boxShadow: offset > 0 ? AppTheme.blockShadow(dx: offset, dy: offset) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.directions_walk_rounded, size: size * 0.38, color: Palette.ink),
                Text(
                  walking ? 'Walking' : 'Hold to walk',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Palette.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.11,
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

class _TalkPrompt extends StatelessWidget {
  const _TalkPrompt({
    super.key,
    required this.look,
    required this.done,
    required this.onTap,
  });

  final StopLook? look;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = look?.name ?? 'them';
    final locked = look?.locked ?? false;
    final label = locked
        ? '$name is busy'
        : done
            ? 'Talk to $name again'
            : 'Talk to $name';
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        excludeSemantics: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: locked ? Palette.gray : Palette.lemon,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: Palette.ink, width: AppTheme.outline),
              boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  locked ? Icons.lock_rounded : Icons.record_voice_over_rounded,
                  size: 20,
                  color: Palette.ink,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w900),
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

class _EndOfStreet extends StatelessWidget {
  const _EndOfStreet({super.key, required this.streetName});

  final String streetName;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: Palette.ink, width: AppTheme.outline),
        ),
        child: Text(
          'End of $streetName.\nTap ↺ at the top to walk it again.',
          style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
    );
  }
}

/// The whole street as one line: a dot per stop, filled in once you've
/// talked to them, and a marker for where you are.
class _RouteBar extends StatelessWidget {
  const _RouteBar({
    required this.street,
    required this.playerZ,
    required this.looks,
    required this.objectiveId,
    required this.streetName,
    required this.onRestart,
  });

  final StreetLayout street;
  final double playerZ;
  final Map<String, StopLook> looks;
  final String? objectiveId;
  final String streetName;
  final VoidCallback? onRestart;

  @override
  Widget build(BuildContext context) {
    final done = street.stops.where((s) => looks[s.station.id]?.done ?? false).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 10),
      decoration: BoxDecoration(
        color: Palette.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: Palette.ink, width: AppTheme.outline),
        boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  streetName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                '$done/${street.stops.length} met',
                style: const TextStyle(
                  color: Palette.inkSoft,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              IconButton(
                onPressed: onRestart,
                tooltip: 'Back to the start',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.replay_rounded),
                color: Palette.ink,
                disabledColor: Palette.grayShade,
              ),
            ],
          ),
          SizedBox(
            height: 18,
            child: CustomPaint(
              painter: _RouteLinePainter(
                street: street,
                playerZ: playerZ,
                looks: looks,
                objectiveId: objectiveId,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteLinePainter extends CustomPainter {
  _RouteLinePainter({
    required this.street,
    required this.playerZ,
    required this.looks,
    required this.objectiveId,
  });

  final StreetLayout street;
  final double playerZ;
  final Map<String, StopLook> looks;
  final String? objectiveId;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const inset = 8.0;
    final width = size.width - inset * 2;
    double xFor(double z) => inset + width * (z / street.length).clamp(0.0, 1.0);

    final line = Paint()
      ..color = Palette.ink
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(inset, y), Offset(inset + width, y), line);

    for (final stop in street.stops) {
      final look = looks[stop.station.id];
      final centre = Offset(xFor(stop.z), y);
      final isObjective = stop.station.id == objectiveId;
      final fill = (look?.done ?? false)
          ? Palette.lemon
          : (look?.locked ?? false)
              ? Palette.grayShade
              : Palette.white;
      final radius = isObjective ? 6.5 : 5.0;
      canvas.drawCircle(centre, radius, Paint()..color = fill);
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = isObjective ? 3 : 2,
      );
    }

    // You are here.
    final here = Offset(xFor(playerZ), y);
    final marker = Path()
      ..moveTo(here.dx, here.dy + 2)
      ..lineTo(here.dx - 6, here.dy - 9)
      ..lineTo(here.dx + 6, here.dy - 9)
      ..close();
    canvas.drawPath(marker, Paint()..color = Palette.highlight);
    canvas.drawPath(
      marker,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_RouteLinePainter old) =>
      old.playerZ != playerZ || old.looks != looks || old.objectiveId != objectiveId;
}
