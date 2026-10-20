import 'package:flutter/material.dart';

import '../../art/voxel_icons.dart';
import '../../features/map/country_shapes.dart';
import '../../features/map/geography.dart';
import '../../theme/palette.dart';
import '../voxel_sprite.dart';

/// The still country picture shown once a language has been chosen.
///
/// Same landmass geometry as the playable map — both project real lat/long —
/// so the backdrop and the map agree about where Spain is. Each playable city
/// gets the voxel icon of what it's known for.
class CountryBackdrop extends StatelessWidget {
  const CountryBackdrop({
    super.key,
    this.countryId = 'spain',
    this.child,
    this.landmarks = spainLandmarks,
  });

  final String countryId;
  final Widget? child;
  final List<PlaceMark> landmarks;

  @override
  Widget build(BuildContext context) {
    final outline = countryShape(countryId);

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
                      final box = MapProjection.spain.fitInto(size);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _LandmassPainter(outline, box),
                            ),
                          ),
                          for (final mark in landmarks)
                            _LandmarkIcon(mark: mark, box: box),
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

class _LandmassPainter extends CustomPainter {
  const _LandmassPainter(this.points, this.box);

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

    // Hard offset shadow: the same extrusion trick used everywhere else.
    canvas.drawPath(
      path.shift(const Offset(7, 9)),
      Paint()..color = Palette.ink.withValues(alpha: 0.55),
    );
    canvas.drawPath(path, Paint()..color = Palette.green);

    // Block texture clipped to the country.
    canvas.save();
    canvas.clipPath(path);
    final grid = Paint()
      ..color = Palette.greenShade.withValues(alpha: 0.35)
      ..strokeWidth = 1.5;
    const step = 24.0;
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
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LandmassPainter old) =>
      old.points != points || old.box != box;
}

class _LandmarkIcon extends StatelessWidget {
  const _LandmarkIcon({required this.mark, required this.box});

  final PlaceMark mark;
  final Rect box;

  @override
  Widget build(BuildContext context) {
    const size = 42.0;
    final at = MapProjection.spain.placeIn(box, mark.position);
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
