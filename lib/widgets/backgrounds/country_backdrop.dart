import 'package:flutter/material.dart';

import '../../art/voxel_icons.dart';
import '../../features/map/country_shapes.dart';
import '../../features/map/landmass_painter.dart';
import '../../features/map/geography.dart';
import '../../theme/palette.dart';
import '../voxel_sprite.dart';

/// The still country picture shown once a language has been chosen.
///
/// Same landmass geometry as the playable map — both project real lat/long —
/// so the backdrop and the map agree about where the country is. Each playable city
/// gets the voxel icon of what it's known for.
class CountryBackdrop extends StatelessWidget {
  const CountryBackdrop({super.key, this.countryId = 'spain', this.child});

  final String countryId;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final geography = CountryGeography.of(countryId);
    final outline = countryShape(geography.id);

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: Palette.gray,
            child: outline == null
                ? null
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final size = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      // One fitted box, shared by the outline and the icons,
                      // so they can never drift apart.
                      final box = geography.projection.fitInto(size);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: LandmassPainter(
                                outline,
                                box,
                                muted: true,
                              ),
                            ),
                          ),
                          for (final mark in geography.landmarks)
                            _LandmarkIcon(
                              mark: mark,
                              box: box,
                              projection: geography.projection,
                            ),
                        ],
                      );
                    },
                  ),
          ),
        ),
        if (child != null) Positioned.fill(child: child!),
      ],
    );
  }
}

class _LandmarkIcon extends StatelessWidget {
  const _LandmarkIcon({
    required this.mark,
    required this.box,
    required this.projection,
  });

  final PlaceMark mark;
  final Rect box;
  final MapProjection projection;

  @override
  Widget build(BuildContext context) {
    const size = 42.0;
    final at = projection.placeIn(box, mark.position);
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size / 2,
      child: SizedBox(
        width: size,
        height: size,
        child: voxelIcon(mark.icon) == null
            ? const SizedBox.shrink()
            : VoxelIcon(
                iconKey: mark.icon,
                size: size,
                // Yellow across the board, so the landmarks read as one set
                // against the green land.
                legend: lemonIconLegend,
              ),
      ),
    );
  }
}
