import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/building_route.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../street/street_screen.dart';
import 'country_shapes.dart';
import 'geography.dart';
import 'landmass_painter.dart';

/// The world map: the country, its cities, and the road between them.
///
/// Reads like the overworld of an adventure game: cities are pins joined by
/// a dashed travel route that fills in as you go, each pin shows how many
/// people you've met there, and tapping one opens a card about it rather
/// than throwing you straight in — so a locked city can explain itself.
class CountryMapScreen extends StatefulWidget {
  const CountryMapScreen({super.key});

  @override
  State<CountryMapScreen> createState() => _CountryMapScreenState();
}

class _CountryMapScreenState extends State<CountryMapScreen> {
  String? _selectedId;

  CityDef _defaultCity(Session session) {
    final cities = session.world.cities;
    for (final city in cities) {
      final unlocked = session.progression.isCityUnlocked(
        city,
        session.progress,
      );
      if (unlocked && _met(session, city) < city.stations.length) return city;
    }
    return cities.first;
  }

  static int _met(Session session, CityDef city) =>
      city.stations.where((s) => session.progress.hasCompleted(s.id)).length;

  void _enter(CityDef city) {
    Navigator.of(
      context,
    ).push(BuildingRoute<void>(builder: (_) => StreetScreen(cityId: city.id)));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final world = session.world;
    final layout = Layout.of(context);
    final selected = world.city(_selectedId ?? '') ?? _defaultCity(session);
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final card = _CityCard(
      city: selected,
      met: _met(session, selected),
      unlocked: session.progression.isCityUnlocked(selected, session.progress),
      lockReason: session.progression.lockReasonForCity(selected),
      pathName: world.paths
          .where((p) => p.id == selected.pathId)
          .map((p) => p.name)
          .firstOrNull,
      onEnter: () => _enter(selected),
    );

    final map = LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final geography = CountryGeography.of(world.countryId);
        final box = geography.projection.fitInto(size, margin: 0.07);
        final outline = countryShape(geography.id)!;
        final positions = {
          for (final city in world.cities)
            city.id: geography.projection.placeIn(
              box,
              geography.cities[city.id] ??
                  _fallback(city, geography.projection),
            ),
        };
        final pinSize = (math.min(size.width, size.height) * 0.13).clamp(
          44.0,
          72.0,
        );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: LandmassPainter(outline, box)),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RoutePainter(
                  points: [for (final c in world.cities) positions[c.id]!],
                  reached: [
                    for (final c in world.cities)
                      session.progression.isCityUnlocked(c, session.progress),
                  ],
                ),
              ),
            ),
            for (final city in world.cities)
              _CityPin(
                city: city,
                at: positions[city.id]!,
                size: pinSize,
                selected: city.id == selected.id,
                unlocked: session.progression.isCityUnlocked(
                  city,
                  session.progress,
                ),
                met: _met(session, city),
                onTap: () => setState(() => _selectedId = city.id),
              ),
            // You: standing by the city you're about to visit.
            Positioned(
              left: positions[selected.id]!.dx + pinSize * 0.45,
              top: positions[selected.id]!.dy - pinSize * 1.25,
              child: IgnorePointer(
                child: AvatarSprite(
                  config: session.avatar,
                  cosmeticSprites: session.equippedSprites,
                  height: pinSize * 1.05,
                ),
              ),
            ),
          ],
        );
      },
    );

    return Scaffold(
      backgroundColor: Palette.oceanLit,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                layout.s(14),
                layout.s(8),
                layout.s(14),
                0,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.person_rounded,
                    tooltip: 'Profile and wardrobe',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen(),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          world.countryName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Where to next?',
                          style: TextStyle(
                            color: Palette.ink.withValues(alpha: 0.6),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Settings',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                SoftPill(
                  label:
                      '${session.progress.streakDays(DateTime.now())} day streak',
                  materialIcon: Icons.local_fire_department_rounded,
                  textColor: Palette.ink,
                ),
                SoftPill(label: '${session.progress.totalStars}', icon: 'star'),
                SoftPill(label: '${session.badgeCount}', icon: 'badge'),
              ],
            ),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: map),
                        SizedBox(
                          width: 380,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: card,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: map),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            layout.s(14),
                            0,
                            layout.s(14),
                            MediaQuery.paddingOf(context).bottom + layout.s(14),
                          ),
                          child: card,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  static LatLng _fallback(CityDef city, MapProjection p) {
    // Content-file fraction back to lat/long, for a city without real
    // coordinates yet.
    return (
      lat: p.north - city.mapY * (p.north - p.south),
      lon: p.west + city.mapX * (p.east - p.west),
    );
  }
}

/// The road between cities: dashed, butter where you've reached, pale where
/// you haven't.
class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.points, required this.reached});

  final List<Offset> points;
  final List<bool> reached;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i + 1 < points.length; i++) {
      final a = points[i];
      final b = points[i + 1];
      // A gentle curve rather than a ruler line.
      final mid = Offset.lerp(a, b, 0.5)!;
      final normal = Offset(-(b - a).dy, (b - a).dx);
      final control = mid + normal / normal.distance * (b - a).distance * 0.18;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(control.dx, control.dy, b.dx, b.dy);

      final open = reached[i + 1];
      final paint = Paint()
        ..color = open
            ? Palette.lemonShade
            : Palette.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 14) {
          canvas.drawPath(
            metric.extractPath(d, math.min(d + 7, metric.length)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      !_listEq(old.points, points) || !_listEq(old.reached, reached);

  static bool _listEq<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _CityPin extends StatelessWidget {
  const _CityPin({
    required this.city,
    required this.at,
    required this.size,
    required this.selected,
    required this.unlocked,
    required this.met,
    required this.onTap,
  });

  final CityDef city;
  final Offset at;
  final double size;
  final bool selected;
  final bool unlocked;
  final int met;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = city.stations.length;
    final progress = total == 0 ? 0.0 : met / total;
    final scale = selected ? 1.15 : 1.0;
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size / 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: '${city.name}${unlocked ? ', $met of $total met' : ', locked'}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: progress,
                      active: unlocked,
                      selected: selected,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(size * 0.14),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: unlocked ? Palette.white : Palette.lilac,
                          boxShadow: AppTheme.softShadow(
                            lift: selected ? 1.0 : 0.6,
                          ),
                        ),
                        child: Center(
                          child: unlocked
                              ? VoxelIcon(
                                  iconKey: city.pathId == 'food'
                                      ? 'paella'
                                      : 'suitcase',
                                  size: size * 0.4,
                                )
                              : Icon(
                                  Icons.lock_rounded,
                                  size: size * 0.32,
                                  color: Palette.inkSoft,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? Palette.ink : Palette.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: AppTheme.softShadow(lift: 0.4),
                  ),
                  child: Text(
                    city.name,
                    style: TextStyle(
                      color: selected ? Palette.white : Palette.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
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

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.active,
    required this.selected,
  });

  final double progress;
  final bool active;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.08;
    final ring = rect.deflate(stroke / 2 + 1);
    canvas.drawCircle(
      rect.center,
      size.width / 2,
      Paint()
        ..color = (selected ? Palette.peach : Palette.white).withValues(
          alpha: selected ? 0.55 : 0.35,
        ),
    );
    canvas.drawArc(
      ring,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Palette.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (active && progress > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..shader = ui.Gradient.sweep(ring.center, const [
            Palette.lemon,
            Palette.lemonShade,
          ])
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.active != active ||
      old.selected != selected;
}

/// About the selected city, with the way in.
class _CityCard extends StatelessWidget {
  const _CityCard({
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
