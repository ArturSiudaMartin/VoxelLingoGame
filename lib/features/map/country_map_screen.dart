import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/building_route.dart';
import '../../widgets/voxel_ui.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../street/street_screen.dart';
import 'country_shapes.dart';
import 'geography.dart';
import 'landmass_painter.dart';
import 'route_painter.dart';
import 'city_pin.dart';
import 'city_card.dart';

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

    final card = CityCard(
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
                painter: RoutePainter(
                  points: [for (final c in world.cities) positions[c.id]!],
                  reached: [
                    for (final c in world.cities)
                      session.progression.isCityUnlocked(c, session.progress),
                  ],
                ),
              ),
            ),
            for (final city in world.cities)
              CityPin(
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
