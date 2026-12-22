import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../art/art_registry.dart';
import '../../art/avatar_parts.dart' show AvatarPose;
import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/building_route.dart';
import '../../widgets/voxel_ui.dart';
import '../conversation/conversation_screen.dart';
import '../map/station_sheet.dart';
import 'street_layout.dart';
import 'street_painter.dart';
import 'street_walker.dart';
import 'street_look.dart';
import 'quest_tracker.dart';
import 'talk_bubble.dart';
import 'walk_pad.dart';

/// A city as one street, walked like a third-person adventure game.
///
/// * Hold ▶ to walk on, ◀ to step back, or drag along the street.
/// * Tap anyone on the route bar (or in the scene) and you walk there.
/// * "Next" takes you to whoever you should talk to next.
/// * Let go near someone and you step up in front of them.
/// * The eye button swaps between over-the-shoulder and first-person view.
///
/// Walking drives a [ValueNotifier] that only the street canvas and the
/// player listen to, so a frame of walking repaints the scene without
/// rebuilding the rest of the screen.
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

  /// Bumped every frame the street moves; the canvas repaints on it.
  final ValueNotifier<int> _frame = ValueNotifier(0);

  StreetLayout? _layout;
  StreetWalker? _walker;

  /// Smoothed camera, trailing the player a touch for a softer follow.
  double _cameraZ = 0;

  bool _busy = false;
  bool _firstPerson = false;

  /// The stop currently in reach, for rebuilding the prompt only when it
  /// changes.
  String? _inReachId;

  /// When each stop's person last noticed you, for their little hop.
  final Map<String, Duration> _noticedAt = {};
  Duration _now = Duration.zero;

  /// Generated NPC art, decoded for the painter, by asset path.
  final Map<String, ui.Image> _images = {};

  Map<String, StopLook>? _looks;
  Object? _looksKey;

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  // --- set-up -----------------------------------------------------------------

  void _ensureLayout(CityDef city, Session session) {
    if (_layout != null) return;
    final layout = StreetLayout.forCity(city);
    _layout = layout;
    final objective = _nextObjective(session, city);
    final start = layout.arrivalZ(objective) + StreetCamera.playerAhead;
    _walker = StreetWalker(length: layout.length - 2, start: start);
    _cameraZ = _targetCameraZ();
    for (final stop in layout.stops) {
      final npc = session.world.npc(stop.station.npcId);
      if (npc != null) _loadArt(npc.assetKey ?? npc.sprite);
    }
  }

  /// The painter can't draw an asset straight from its path, so generated
  /// art is decoded up front. Until it arrives the painted version stands in.
  void _loadArt(String key) {
    final path = ArtRegistry.instance.pathFor(key);
    if (path == null || _images.containsKey(path)) return;
    final stream = AssetImage(path).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      stream.removeListener(listener);
      if (!mounted) {
        info.dispose();
        return;
      }
      setState(() {
        _images[path] = info.image;
        _looks = null;
      });
    }, onError: (_, _) => stream.removeListener(listener));
    stream.addListener(listener);
  }

  // --- the walk loop ----------------------------------------------------------

  double _targetCameraZ() {
    final walker = _walker!;
    return _firstPerson ? walker.z : walker.z - StreetCamera.playerAhead;
  }

  void _wake() {
    if (_ticker.isActive) return;
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final walker = _walker;
    final layout = _layout;
    if (walker == null || layout == null) return;
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _now += Duration(microseconds: (dt * 1e6).round());

    final wasMoving = walker.isMoving || walker.isTravelling;
    walker.update(dt);

    // Let go near someone: step up in front of them.
    if (!walker.isTravelling && walker.input == 0) {
      final near = layout.stopInReach(walker.z);
      if (near != null) walker.magnetTo(StreetLayout.standZ(near), radius: 6);
    }

    // The camera eases after the player rather than being bolted to them.
    final target = _targetCameraZ();
    final follow = 1 - math.exp(-dt * 10);
    _cameraZ += (target - _cameraZ) * follow;
    if ((target - _cameraZ).abs() < 0.002) _cameraZ = target;

    // Someone new in reach: they notice you.
    final inReach = layout.stopInReach(walker.z)?.station.id;
    if (inReach != _inReachId) {
      if (inReach != null) {
        _noticedAt[inReach] = _now;
        HapticFeedback.selectionClick();
      }
      setState(() => _inReachId = inReach);
    }

    _frame.value++;

    final hopping = _noticedAt.values.any(
      (t) => _now - t < const Duration(milliseconds: 520),
    );
    final settled =
        !walker.isMoving &&
        !walker.isTravelling &&
        _cameraZ == target &&
        !hopping;
    if (settled) {
      _ticker.stop();
      if (wasMoving) setState(() {}); // controls that depend on position
    }
  }

  void _hold(int direction) {
    if (_busy) return;
    _walker?.hold(direction);
    _wake();
  }

  void _release() {
    _walker?.release();
    _wake();
  }

  void _travelToStop(StreetStop stop) {
    if (_busy) return;
    _walker?.travelTo(StreetLayout.standZ(stop));
    _wake();
  }

  double _hopOf(String stationId) {
    if (_reduceMotion) return 0;
    final at = _noticedAt[stationId];
    if (at == null) return 0;
    final t = (_now - at).inMilliseconds / 520;
    if (t < 0 || t >= 1) return 0;
    return 0.12 * math.sin(t * math.pi);
  }

  // --- data -------------------------------------------------------------------

  /// The first unlocked, unfinished stop in street order.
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

  /// Built once per change in progress or art, not once per frame.
  Map<String, StopLook> _looksFor(
    StreetLayout layout,
    Session session,
    StationDef? next,
  ) {
    final key = (
      session.progress.stations.length,
      session.progress.badges.length,
      _images.length,
      next?.id,
    );
    final cached = _looks;
    if (cached != null && key == _looksKey) return cached;
    _looksKey = key;
    return _looks = {
      for (final stop in layout.stops)
        if (session.world.npc(stop.station.npcId) case final npc?)
          stop.station.id: StopLook(
            spriteKey: npc.sprite,
            name: npc.name,
            image:
                _images[ArtRegistry.instance.pathFor(
                  npc.assetKey ?? npc.sprite,
                )],
            done: session.progress.hasCompleted(stop.station.id),
            locked: !session.progression.isStationUnlocked(
              stop.station,
              session.progress,
            ),
            next: stop.station.id == next?.id,
          ),
    };
  }

  StreetCamera _camera(Size viewport) => _firstPerson
      ? StreetCamera.firstPerson(viewport: viewport, playerZ: _cameraZ)
      : StreetCamera(viewport: viewport, cameraZ: _cameraZ);

  Future<void> _openStation(StationDef station, Session session) async {
    final npc = session.world.npc(station.npcId);
    if (npc == null || _busy) return;

    _walker?.stop();
    setState(() => _busy = true);

    if (!session.progression.isStationUnlocked(station, session.progress)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              session.progression.lockReasonForStation(station, session.world),
            ),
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

  // --- build ------------------------------------------------------------------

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

    _ensureLayout(city, session);
    final street = _layout!;
    final walker = _walker!;
    final objective = _nextObjective(session, city);
    final looks = _looksFor(street, session, objective);
    final inReach = street.stopInReach(walker.z);
    final theme = StreetTheme.of(city.theme);
    StreetStop? objectiveStop;
    for (final stop in street.stops) {
      if (stop.station.id == objective?.id) objectiveStop = stop;
    }

    return Scaffold(
      backgroundColor: Palette.cream,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          final padding = MediaQuery.paddingOf(context);
          final controlsBottom = padding.bottom + layout.s(16);

          return Stack(
            fit: StackFit.expand,
            children: [
              // The street itself. Drag along it to walk.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tapScene(
                  d.localPosition,
                  street,
                  viewport,
                  looks,
                  session,
                ),
                onVerticalDragUpdate: (d) {
                  if (_busy) return;
                  final dir = d.delta.dy < -1 ? 1 : (d.delta.dy > 1 ? -1 : 0);
                  if (dir != 0) _hold(dir);
                },
                onVerticalDragEnd: (_) => _release(),
                onVerticalDragCancel: _release,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: StreetPainter(
                      layout: street,
                      cameraOf: _camera,
                      looks: looks,
                      theme: theme,
                      hopOf: _hopOf,
                      repaint: _frame,
                    ),
                  ),
                ),
              ),

              // The player, over the shoulder.
              if (!_firstPerson)
                ValueListenableBuilder<int>(
                  valueListenable: _frame,
                  builder: (context, _, _) =>
                      _player(_camera(viewport), session),
                ),

              // Floating speech bubble over whoever's in reach.
              ValueListenableBuilder<int>(
                valueListenable: _frame,
                builder: (context, _, _) {
                  if (inReach == null || _busy) return const SizedBox.shrink();
                  final look = looks[inReach.station.id];
                  if (look == null) return const SizedBox.shrink();
                  final rect = personRect(
                    inReach,
                    look,
                    _camera(viewport),
                    hop: _hopOf(inReach.station.id),
                  );
                  if (rect == null) return const SizedBox.shrink();
                  return TalkBubble(
                    key: ValueKey(inReach.station.id),
                    anchor: Offset(rect.center.dx, rect.top - 30),
                    viewport: viewport,
                    name: look.name,
                    done: look.done,
                    locked: look.locked,
                    onTap: () => _openStation(inReach.station, session),
                  );
                },
              ),

              // Top: back, quest tracker and route, camera toggle.
              Positioned(
                left: layout.s(12),
                right: layout.s(12),
                top: padding.top + layout.s(8),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back to the map',
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: ValueListenableBuilder<int>(
                                valueListenable: _frame,
                                builder: (context, _, _) => QuestTracker(
                                  street: street,
                                  playerZ: walker.z,
                                  looks: looks,
                                  objective: objectiveStop,
                                  streetName: city.streetName ?? city.name,
                                  cityName: city.name,
                                  onStopTap: _travelToStop,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        RoundIconButton(
                          icon: _firstPerson
                              ? Icons.person_rounded
                              : Icons.visibility_rounded,
                          tooltip: _firstPerson
                              ? 'Third-person view'
                              : 'First-person view',
                          onPressed: () {
                            setState(() => _firstPerson = !_firstPerson);
                            _wake();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Bottom: walk pad and "next".
              Positioned(
                left: layout.s(16),
                right: layout.s(16),
                bottom: controlsBottom,
                child: WalkPad(
                  size: layout.s(76).clamp(60.0, 92.0),
                  enabled: !_busy,
                  onHold: _hold,
                  onRelease: _release,
                  nextLabel: objectiveStop == null
                      ? null
                      : (inReach?.station.id == objectiveStop.station.id
                            ? null
                            : 'Go to ${looks[objectiveStop.station.id]?.name ?? 'next'}'),
                  onNext: objectiveStop == null
                      ? null
                      : () => _travelToStop(objectiveStop!),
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
    Size viewport,
    Map<String, StopLook> looks,
    Session session,
  ) {
    final camera = _camera(viewport);
    StreetStop? hit;
    for (final stop in street.stops) {
      final look = looks[stop.station.id];
      if (look == null) continue;
      final rect = personRect(stop, look, camera);
      if (rect != null && rect.inflate(14).contains(at)) {
        // The nearest wins when two overlap.
        if (hit == null || stop.z < hit.z) hit = stop;
      }
    }
    if (hit == null) return;
    // Close enough to talk: open them. Otherwise walk over.
    if (street.stopInReach(_walker!.z)?.station.id == hit.station.id) {
      _openStation(hit.station, session);
    } else {
      _travelToStop(hit);
    }
  }

  Widget _player(StreetCamera camera, Session session) {
    final walker = _walker!;
    final avatar = session.avatar;
    final height = StreetLayout.personHeight * camera.scaleAt(camera.playerZ);
    final feet = camera.project(0, 0, camera.playerZ);
    // One stride every 1.4 m walked, so feet match the ground.
    final stride = walker.distance / 1.4 * 2;
    final moving = walker.isMoving;
    final pose = !moving
        ? AvatarPose.idle
        : switch ((stride % 2).floor()) {
            0 => AvatarPose.strideA,
            _ => AvatarPose.strideB,
          };
    final bob = moving && !_reduceMotion
        ? 2.4 * math.sin(stride * math.pi).abs()
        : 0.0;
    final width = AvatarSprite.widthFor(avatar, height: height);
    return Positioned(
      left: feet.dx - width / 2,
      top: feet.dy - height * AvatarSprite.feetFraction(avatar) - bob,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              bottom:
                  height * (1 - AvatarSprite.feetFraction(avatar)) -
                  height * 0.04 +
                  bob,
              child: Container(
                width: width * 0.7,
                height: height * 0.08,
                decoration: BoxDecoration(
                  color: Palette.shadow,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
            AvatarSprite(
              config: avatar,
              cosmeticSprites: session.equippedSprites,
              height: height,
              // Walking back towards the camera, you face the camera.
              flip: walker.velocity < -0.05,
              pose: pose,
            ),
          ],
        ),
      ),
    );
  }
}

/// Exposed for tests: the walker in charge of a street.
@visibleForTesting
StreetWalker? debugWalkerOf(State state) =>
    state is _StreetScreenState ? state._walker : null;
