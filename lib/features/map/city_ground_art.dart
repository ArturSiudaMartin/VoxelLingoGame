import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/models/world.dart';
import '../../theme/palette.dart';
import 'city_view_model.dart';

/// Paints the ground a city sits on, in world coordinates.
///
/// One painter for the walkable city and the openable map, so the two are
/// the same drawing at different sizes rather than two interpretations of
/// the same data. The layout is modelled on the illustrated tourist maps in
/// `MapImages/`: a fabric of city blocks with lighter lanes between them,
/// the named streets as bold routes, parks in green, the sea and rivers in
/// blue, beaches in sand, and neighbourhood names lettered across the
/// ground.
///
/// Everything here is recorded into a [ui.Picture] once per geometry and
/// replayed each frame. Laying out a dozen street signs and district names
/// per frame while the camera pans was measurable; replaying a picture is
/// not.
class CityGroundArt {
  const CityGroundArt._();

  static final _detailed = Expando<ui.Picture>('city-ground-detailed');
  static final _plain = Expando<ui.Picture>('city-ground-plain');

  /// The ground for [geometry], in world pixels. [detailed] adds the text
  /// layer (street signs, park and district names), which only makes sense
  /// at full size.
  static ui.Picture pictureFor(CityGeometry geometry, {required bool detailed}) {
    final cache = detailed ? _detailed : _plain;
    return cache[geometry] ??= _record(geometry, detailed: detailed);
  }

  static ui.Picture _record(CityGeometry geometry, {required bool detailed}) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paint(canvas, geometry, detailed: detailed);
    return recorder.endRecording();
  }

  /// Draws straight onto [canvas] in world coordinates. Prefer [pictureFor].
  static void paint(Canvas canvas, CityGeometry geometry, {required bool detailed}) {
    final city = geometry.city;
    final world = Offset.zero & geometry.worldSize;

    // Lanes between blocks.
    canvas.drawRect(world, Paint()..color = Palette.white);

    _paintBlocks(canvas, geometry);

    for (final area in city.areas) {
      _paintArea(canvas, geometry, area);
    }

    for (final line in city.paths) {
      _paintStreet(canvas, geometry, line);
    }

    if (detailed) {
      for (final district in city.districts) {
        _drawDistrictName(canvas, district.name, geometry.place(district.x, district.y));
      }
      for (final area in city.areas) {
        final label = area.label;
        if (label != null) _drawSign(canvas, label, _centroid(geometry, area.points));
      }
      for (final line in city.paths) {
        final name = line.name;
        if (name == null || line.points.length < 2) continue;
        _drawSign(canvas, name, _midpoint(geometry, line.points));
      }
    }

    // World edge, so it's obvious where the city stops.
    canvas.drawRect(
      world,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
  }

  // --- Blocks ---------------------------------------------------------------

  /// The block fabric, read off the geometry's [BlockGrid] so the lanes
  /// drawn here are the ones buildings are placed between. Painted in the
  /// grid's own frame: the canvas is rotated, so the lane inset can be
  /// applied along the grid's axes rather than the screen's.
  static void _paintBlocks(Canvas canvas, CityGeometry geometry) {
    final world = Offset.zero & geometry.worldSize;
    final grid = geometry.blocks;
    final fill = Paint()..color = Palette.creamDeep;
    final edge = Paint()
      ..color = Palette.lemonShade.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.save();
    canvas.clipRect(world);
    final centre = world.center;
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(grid.angleDegrees * math.pi / 180);

    const inset = CityScale.lane / 2;
    for (var j = 0; j < grid.count; j++) {
      for (var i = 0; i < grid.count; i++) {
        final a = grid.localCorner(i, j);
        final b = grid.localCorner(i + 1, j);
        final c = grid.localCorner(i + 1, j + 1);
        final d = grid.localCorner(i, j + 1);
        final path = Path()
          ..moveTo(a.dx + inset, a.dy + inset)
          ..lineTo(b.dx - inset, b.dy + inset)
          ..lineTo(c.dx - inset, c.dy - inset)
          ..lineTo(d.dx + inset, d.dy - inset)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, edge);
      }
    }
    canvas.restore();
  }

  // --- Areas ----------------------------------------------------------------

  static void _paintArea(Canvas canvas, CityGeometry geometry, AreaDef area) {
    if (area.points.length < 3) return;
    final path = _polygon(geometry, area.points);
    final bounds = path.getBounds();

    switch (area.kind) {
      case AreaKind.park:
        canvas.drawPath(path, Paint()..color = Palette.green);
        canvas.save();
        canvas.clipPath(path);
        _mottle(canvas, bounds, Palette.greenShade.withValues(alpha: 0.4), 46, 7);
        canvas.restore();
        canvas.drawPath(path, _outline(Palette.greenShade, 4));
      case AreaKind.water:
        canvas.drawPath(path, Paint()..color = Palette.ocean);
        canvas.save();
        canvas.clipPath(path);
        _waves(canvas, bounds);
        canvas.restore();
        canvas.drawPath(path, _outline(Palette.oceanDeep, 4));
      case AreaKind.sand:
        canvas.drawPath(path, Paint()..color = Palette.lemonLit);
        canvas.save();
        canvas.clipPath(path);
        _mottle(canvas, bounds, Palette.lemonShade.withValues(alpha: 0.35), 30, 4);
        canvas.restore();
        canvas.drawPath(path, _outline(Palette.lemonShade, 3));
      case AreaKind.plaza:
        canvas.drawPath(path, Paint()..color = Palette.grayLit);
        canvas.drawPath(path, _outline(Palette.grayShade, 3));
    }
  }

  static Paint _outline(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round;

  /// Small offset squares, the same treatment the old all-grass ground had.
  static void _mottle(Canvas canvas, Rect bounds, Color color, double step, double size) {
    final paint = Paint()..color = color;
    var row = 0;
    for (var y = bounds.top; y < bounds.bottom; y += step) {
      final inset = row.isEven ? 0.0 : step / 2;
      for (var x = bounds.left + inset; x < bounds.right; x += step) {
        canvas.drawRect(Rect.fromLTWH(x, y, size, size), paint);
      }
      row++;
    }
  }

  /// Short horizontal dashes, staggered, so the sea reads as water and not a
  /// blue floor.
  static void _waves(Canvas canvas, Rect bounds) {
    final paint = Paint()
      ..color = Palette.oceanLit
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const step = 44.0;
    var row = 0;
    for (var y = bounds.top + step / 2; y < bounds.bottom; y += step) {
      final inset = row.isEven ? 0.0 : step / 2;
      for (var x = bounds.left + inset; x < bounds.right; x += step) {
        canvas.drawLine(Offset(x, y), Offset(x + 16, y), paint);
      }
      row++;
    }
  }

  // --- Streets --------------------------------------------------------------

  /// A named route: dark casing, a grey kerb, and a white surface, so it
  /// reads as the main road through the block fabric rather than one more
  /// lane.
  static void _paintStreet(Canvas canvas, CityGeometry geometry, PathDefLine line) {
    if (line.points.length < 2) return;
    final path = _polyline(geometry, line.points);

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const width = CityScale.street;
    canvas.drawPath(path, stroke(Palette.ink.withValues(alpha: 0.35), width));
    canvas.drawPath(path, stroke(Palette.grayShade, width - 6));
    canvas.drawPath(path, stroke(Palette.white, width - 14));
  }

  // --- Text -----------------------------------------------------------------

  /// A small sign pill: used for street names and for named parks.
  static void _drawSign(Canvas canvas, String name, Offset at) {
    final painter = TextPainter(
      text: TextSpan(
        text: name.toUpperCase(),
        style: const TextStyle(
          color: Palette.ink,
          fontWeight: FontWeight.w900,
          fontSize: 22,
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = Rect.fromCenter(
      center: at,
      width: painter.width + 24,
      height: painter.height + 12,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(rrect, Paint()..color = Palette.cream.withValues(alpha: 0.94));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  /// Neighbourhood names are lettered straight onto the ground, faint and
  /// widely spaced, the way the reference maps do it — a texture you read
  /// in passing, not a sign competing with the people.
  static void _drawDistrictName(Canvas canvas, String name, Offset at) {
    final painter = TextPainter(
      text: TextSpan(
        text: name.toUpperCase(),
        style: TextStyle(
          color: Palette.ink.withValues(alpha: 0.30),
          fontWeight: FontWeight.w900,
          fontSize: 30,
          letterSpacing: 4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  // --- Geometry helpers -----------------------------------------------------

  static Path _polygon(CityGeometry geometry, List<(double, double)> points) =>
      _polyline(geometry, points)..close();

  static Path _polyline(CityGeometry geometry, List<(double, double)> points) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final (px, py) = points[i];
      final point = geometry.place(px, py);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path;
  }

  static Offset _centroid(CityGeometry geometry, List<(double, double)> points) {
    var x = 0.0, y = 0.0;
    for (final (px, py) in points) {
      x += px;
      y += py;
    }
    return geometry.place(x / points.length, y / points.length);
  }

  /// Halfway along the route by distance, so a sign lands on the road even
  /// when the vertices are unevenly spaced.
  static Offset _midpoint(CityGeometry geometry, List<(double, double)> points) {
    final placed = [for (final (px, py) in points) geometry.place(px, py)];
    var total = 0.0;
    for (var i = 1; i < placed.length; i++) {
      total += (placed[i] - placed[i - 1]).distance;
    }
    var remaining = total / 2;
    for (var i = 1; i < placed.length; i++) {
      final segment = placed[i] - placed[i - 1];
      final length = segment.distance;
      if (remaining <= length) {
        return placed[i - 1] + segment * (length == 0 ? 0 : remaining / length);
      }
      remaining -= length;
    }
    return placed.last;
  }
}
