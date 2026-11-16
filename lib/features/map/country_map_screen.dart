import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/building_route.dart';
import '../../widgets/dotted_surface.dart';
import '../../widgets/voxel_sprite.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../street/street_screen.dart';
import 'country_shapes.dart';
import 'geography.dart';

/// Top-level map: pick a city.
class CountryMapScreen extends StatelessWidget {
  const CountryMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final world = session.world;

    return DottedScaffold(
      appBar: AppBar(
        title: Text(world.countryName.toUpperCase()),
        leading: IconButton(
          icon: const Icon(Icons.person_rounded),
          tooltip: 'Profile',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Row(
                children: [
                  const VoxelIcon(iconKey: 'star', size: 22),
                  const SizedBox(width: 8),
                  Text(
                    '${session.progress.totalStars} stars',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  const VoxelIcon(iconKey: 'badge', size: 22),
                  const SizedBox(width: 8),
                  Text(
                    '${session.progress.badges.length} badges',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  // Aspect-correct box shared by the landmass and the markers.
                  final box = MapProjection.spain.fitInto(size, margin: 0.08);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _CountryPainter(
                            countryShape(world.countryId) ??
                                countryShapes['spain']!,
                            box,
                          ),
                        ),
                      ),
                      for (final city in world.cities)
                        _CityMarker(
                          city: city,
                          // Real coordinates win over whatever the content
                          // file guessed, so markers sit on actual Spain.
                          position: projectedCity(city.id) ??
                              (city.mapX, city.mapY),
                          box: box,
                          unlocked:
                              session.progression.isCityUnlocked(city, session.progress),
                          completed: _completedCount(session, city),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _completedCount(Session session, CityDef city) =>
      city.stations.where((s) => session.progress.hasCompleted(s.id)).length;
}

/// Fills the country silhouette and stamps a block grid over it, so the map
/// reads as built out of the same voxels as everything else.
class _CountryPainter extends CustomPainter {
  const _CountryPainter(this.points, this.box);

  final List<(double, double)> points;

  /// Aspect-correct rectangle the country is drawn into.
  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final (px, py) = points[i];
      final point = Offset(
        box.left + box.width * px,
        box.top + box.height * py,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();

    // Hard offset shadow = extruded landmass.
    canvas.drawPath(
      path.shift(const Offset(6, 8)),
      Paint()..color = Palette.ink,
    );
    canvas.drawPath(path, Paint()..color = Palette.green);

    // Block texture, clipped to the country.
    canvas.save();
    canvas.clipPath(path);
    final grid = Paint()
      ..color = Palette.greenShade.withValues(alpha: 0.35)
      ..strokeWidth = 1.5;
    const step = 22.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppTheme.outline
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CountryPainter old) => old.points != points;
}

class _CityMarker extends StatelessWidget {
  const _CityMarker({
    required this.city,
    required this.position,
    required this.box,
    required this.unlocked,
    required this.completed,
  });

  final CityDef city;

  /// Normalised (x, y) within the projection.
  final (double, double) position;

  /// The same aspect-correct rectangle the landmass is drawn into, so markers
  /// land on the coastline rather than somewhere in the sea.
  final Rect box;
  final bool unlocked;
  final int completed;

  @override
  Widget build(BuildContext context) {
    const markerWidth = 116.0;
    final (fx, fy) = position;
    final left = box.left + box.width * fx - markerWidth / 2;
    final top = box.top + box.height * fy - 30;

    final session = context.read<Session>();
    final allDone = completed == city.stations.length && city.stations.isNotEmpty;

    return Positioned(
      // Keep the label on screen even for a city right on the coast.
      left: left.clamp(4.0, box.right + box.left - markerWidth),
      top: top.clamp(4.0, box.bottom),
      width: markerWidth,
      child: GestureDetector(
        onTap: () {
          if (!unlocked) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(session.progression.lockReasonForCity(city)),
                ),
              );
            return;
          }
          // Same door as a station: arriving in a city fades and settles in
          // rather than sliding in like a settings page.
          Navigator.of(context).push(
            BuildingRoute<void>(builder: (_) => StreetScreen(cityId: city.id)),
          );
        },
        child: Opacity(
          opacity: unlocked ? 1 : 0.55,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: unlocked ? Palette.white : Palette.grayShade,
                  border: Border.all(color: Palette.ink, width: AppTheme.outline),
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  boxShadow: AppTheme.blockShadow(dx: 3, dy: 3),
                ),
                child: unlocked
                    ? VoxelIcon(
                        iconKey: city.pathId == 'food' ? 'paella' : 'suitcase',
                        size: 30,
                      )
                    : const Icon(Icons.lock_rounded, size: 30, color: Palette.ink),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: allDone ? Palette.lemon : Palette.ink,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Palette.ink, width: 2),
                ),
                child: Text(
                  city.name,
                  style: TextStyle(
                    color: allDone ? Palette.ink : Palette.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              if (unlocked && city.stations.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '$completed/${city.stations.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: Palette.inkSoft,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
