import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/grid_painter.dart';
import '../../widgets/voxel_sprite.dart';
import 'city_ground_art.dart';
import 'city_view_model.dart';

/// The openable map of the city, with the outstanding tasks under it.
///
/// A window onto the city rather than the whole city at once: close enough
/// that each landmark is its own recognisable sprite, and dragged to look
/// around. It opens centred on the player. Movement is frozen while this is
/// up — it's a map you stop to read, not a HUD you walk with.
class CityMiniMap extends StatefulWidget {
  const CityMiniMap({
    super.key,
    required this.geometry,
    required this.player,
    required this.session,
    required this.onClose,
  });

  final CityGeometry geometry;
  final Offset player;
  final Session session;
  final VoidCallback onClose;

  /// How many city blocks fit across the map window. Eight is the point
  /// where a street plan is still readable and a hotel is still a hotel.
  static const double blocksAcross = 8;

  /// Shape of the window. Not the world's own shape: a wide city would
  /// otherwise give a short letterbox that shows nothing.
  static const double aspect = 1.45;

  @override
  State<CityMiniMap> createState() => _CityMiniMapState();
}

class _CityMiniMapState extends State<CityMiniMap> {
  /// World point under the map's top-left corner. Set on the first layout
  /// (centred on the player) and then moved by dragging.
  Offset? _origin;

  double _scaleFor(Size view) => view.width / (BlockGrid.pitch * CityMiniMap.blocksAcross);

  Offset _clamp(Offset origin, Size view, double scale) {
    final world = widget.geometry.worldSize;
    final maxX = math.max(0.0, world.width - view.width / scale);
    final maxY = math.max(0.0, world.height - view.height / scale);
    return Offset(origin.dx.clamp(0.0, maxX), origin.dy.clamp(0.0, maxY));
  }

  @override
  Widget build(BuildContext context) {
    final city = widget.geometry.city;

    return ColoredBox(
      color: Palette.ink.withValues(alpha: 0.55),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      city.name.toUpperCase(),
                      style: const TextStyle(
                        color: Palette.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Close the map',
                    child: GestureDetector(
                      onTap: widget.onClose,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Palette.white,
                          borderRadius: BorderRadius.circular(AppTheme.radius),
                          border: Border.all(color: Palette.ink, width: AppTheme.outline),
                          boxShadow: AppTheme.blockShadow(dx: 2, dy: 2),
                        ),
                        child: const Icon(Icons.close_rounded, color: Palette.ink, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AspectRatio(
                aspectRatio: CityMiniMap.aspect,
                child: Container(
                  decoration: BoxDecoration(
                    color: Palette.white,
                    border: Border.all(color: Palette.ink, width: AppTheme.outline),
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final view = Size(constraints.maxWidth, constraints.maxHeight);
                      final scale = _scaleFor(view);
                      final origin = _origin ??
                          _clamp(
                            widget.player - Offset(view.width, view.height) / (2 * scale),
                            view,
                            scale,
                          );
                      Offset onMap(Offset world) => (world - origin) * scale;

                      return Semantics(
                        label: 'Map of ${city.name}. Drag to look around.',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: (details) => setState(() {
                            _origin = _clamp(origin - details.delta / scale, view, scale);
                          }),
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _MiniMapPainter(
                                    geometry: widget.geometry,
                                    origin: origin,
                                    scale: scale,
                                  ),
                                ),
                              ),
                              for (final station in city.stations)
                                _stationPin(station, onMap),
                              // The player, so "where am I" is answerable at
                              // a glance.
                              Positioned(
                                key: const Key('minimap-player'),
                                left: onMap(widget.player).dx - 7,
                                top: onMap(widget.player).dy - 7,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: Palette.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Palette.ink, width: 3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Drag the map to look around',
                style: TextStyle(
                  color: Palette.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(child: _TaskList(city: city, session: widget.session)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stationPin(StationDef station, Offset Function(Offset) onMap) {
    final session = widget.session;
    final done = session.progress.hasCompleted(station.id);
    final locked = !session.progression.isStationUnlocked(station, session.progress);
    final at = onMap(widget.geometry.stationPosition(station));

    return Positioned(
      left: at.dx - 9,
      top: at.dy - 9,
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: locked
              ? Palette.grayShade
              : (done ? Palette.lemon : Palette.white),
          shape: BoxShape.circle,
          border: Border.all(color: Palette.ink, width: 3),
        ),
        child: done
            ? const Icon(Icons.check, size: 10, color: Palette.ink)
            : (locked
                ? const Icon(Icons.lock, size: 9, color: Palette.ink)
                : null),
      ),
    );
  }
}

class _MiniMapPainter extends CustomPainter {
  const _MiniMapPainter({
    required this.geometry,
    required this.origin,
    required this.scale,
  });

  final CityGeometry geometry;
  final Offset origin;
  final double scale;

  /// Smallest a labelled landmark is drawn on the map, in screen pixels.
  static const double _landmarkIcon = 22;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-origin.dx, -origin.dy);

    // The same ground as the walkable city, scaled down: blocks, parks,
    // sea, streets. Without the text layer — the pins and the task list
    // carry the names instead.
    canvas.drawPicture(CityGroundArt.pictureFor(geometry, detailed: false));

    // Every building as its own sprite, so the map is read the way the
    // street is: the hotel is the yellow one, the cathedral has two towers.
    // Landmarks get a floor size so a small tower is still a silhouette.
    final visible = Rect.fromLTWH(
      origin.dx,
      origin.dy,
      size.width / scale,
      size.height / scale,
    ).inflate(CityScale.propUnit);
    for (final prop in geometry.placedProps) {
      if (!prop.art.solid && prop.def.label == null) continue;
      if (!prop.rect.overlaps(visible)) continue;
      final floor = prop.def.label != null ? _landmarkIcon / scale : 0.0;
      final height = math.max(prop.rect.height, floor);
      final width = height * prop.art.width / prop.art.height;
      final icon = Rect.fromLTWH(
        prop.rect.center.dx - width / 2,
        prop.rect.bottom - height,
        width,
        height,
      );
      VoxelGridPainter.paintRows(canvas, prop.art.rows, icon);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MiniMapPainter old) =>
      old.geometry != geometry || old.origin != origin || old.scale != scale;
}

/// What's left to do in this city.
class _TaskList extends StatelessWidget {
  const _TaskList({required this.city, required this.session});

  final CityDef city;
  final Session session;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Palette.cream,
        border: Border.all(color: Palette.ink, width: AppTheme.outline),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
      ),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text(
            'THINGS TO DO',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              fontSize: 12,
              color: Palette.inkSoft,
            ),
          ),
          const SizedBox(height: 8),
          for (final station in city.stations)
            _TaskRow(
              station: station,
              npc: session.world.npc(station.npcId),
              done: session.progress.hasCompleted(station.id),
              locked: !session.progression
                  .isStationUnlocked(station, session.progress),
              lockReason: session.progression
                  .lockReasonForStation(station, session.world),
            ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.station,
    required this.npc,
    required this.done,
    required this.locked,
    required this.lockReason,
  });

  final StationDef station;
  final NpcDef? npc;
  final bool done;
  final bool locked;
  final String lockReason;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: locked ? 0.55 : 1,
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: done ? Palette.lemon : Palette.white,
                shape: BoxShape.circle,
                border: Border.all(color: Palette.ink, width: 2.5),
              ),
              child: done
                  ? const Icon(Icons.check, size: 14, color: Palette.ink)
                  : (locked
                      ? const Icon(Icons.lock, size: 12, color: Palette.ink)
                      : null),
            ),
            const SizedBox(width: 10),
            if (npc != null) ...[
              VoxelSprite(
                spriteKey: npc!.sprite,
                assetKey: npc!.assetKey,
                height: 34,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    station.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Palette.ink,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    locked ? lockReason : (npc?.name ?? ''),
                    style: const TextStyle(fontSize: 12, color: Palette.inkSoft),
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
