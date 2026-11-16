import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../art/voxel_characters.dart';
import '../../art/voxel_icons.dart';
import '../../art/voxel_props.dart';
import '../../data/models/world.dart';
import '../../theme/palette.dart';
import '../../widgets/grid_painter.dart';
import 'street_layout.dart';

/// How a stop's person should be drawn.
class StopLook {
  const StopLook({
    required this.spriteKey,
    required this.name,
    this.image,
    this.done = false,
    this.locked = false,
  });

  final String spriteKey;
  final String name;

  /// Generated art, once loaded. Null = draw the painted voxel character.
  final ui.Image? image;

  final bool done;
  final bool locked;

  double get aspect {
    final image = this.image;
    if (image != null) return image.width / image.height;
    final character = voxelCharacter(spriteKey);
    return character.width / character.height;
  }
}

/// Facade and sky colours per city theme, all from the brief's palette.
class StreetTheme {
  const StreetTheme({
    required this.facades,
    required this.walkway,
    required this.skyTop,
  });

  final List<Color> facades;
  final Color walkway;
  final Color skyTop;

  static StreetTheme of(String theme) => switch (theme) {
        'seafront' => const StreetTheme(
            facades: [Palette.white, Palette.grayLit, Palette.cream, Palette.lemonLit],
            walkway: Palette.creamDeep,
            skyTop: Palette.oceanLit,
          ),
        'market' => const StreetTheme(
            facades: [Palette.lemonLit, Palette.cream, Palette.creamDeep, Palette.white],
            walkway: Palette.gray,
            skyTop: Color(0xFF8CC3E6),
          ),
        _ => const StreetTheme(
            facades: [Palette.cream, Palette.creamDeep, Palette.grayLit, Palette.lemonLit],
            walkway: Palette.creamDeep,
            skyTop: Color(0xFF8CC3E6),
          ),
      };

  /// Haze at the horizon, which far buildings fade into.
  Color get haze => Palette.grayLit;
}

/// Where a stop's person is on screen, for tapping and for placing the
/// objective arrow over them. Null when they're behind the camera.
Rect? personRect(StreetStop stop, StopLook look, StreetCamera camera) {
  if (!camera.visible(stop.z)) return null;
  final feet = camera.project(stop.sign * StreetLayout.personX, 0, stop.z);
  final height = StreetLayout.personHeight * camera.scaleAt(stop.z);
  final width = height * look.aspect;
  return Rect.fromLTWH(feet.dx - width / 2, feet.dy - height, width, height);
}

/// Draws the street: sky, buildings, landmarks and the people along it.
///
/// Everything is painted back to front, in two bands. First whatever stands
/// on or behind the building line (buildings and landmarks), then whatever
/// stands on the pavement in front of it (people, lamps, trees). Something
/// on the pavement is always nearer the walkway than any wall at the same
/// depth, so it can never be hidden by one — which is what lets the two
/// bands be sorted separately.
class StreetPainter extends CustomPainter {
  StreetPainter({
    required this.layout,
    required this.camera,
    required this.looks,
    required this.theme,
  });

  final StreetLayout layout;
  final StreetCamera camera;

  /// By station id.
  final Map<String, StopLook> looks;

  final StreetTheme theme;

  /// Beyond this, nothing but the skyline is drawn.
  static const double drawDistance = 280;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    _sky(canvas, size);
    _ground(canvas, size);

    // --- Building line, back to front --------------------------------------
    final behind = <(double, void Function())>[];
    for (final building in layout.buildings) {
      if (building.far - camera.cameraZ < StreetCamera.nearClip) continue;
      if (building.near - camera.cameraZ > drawDistance) continue;
      behind.add((building.near, () => _building(canvas, building)));
    }
    for (final stop in layout.stops) {
      if (stop.landmarkArt == null || !camera.visible(stop.landmarkZ)) continue;
      if (stop.landmarkZ - camera.cameraZ > drawDistance) continue;
      behind.add((stop.landmarkZ, () => _landmark(canvas, stop)));
    }
    behind.sort((a, b) => b.$1.compareTo(a.$1));
    for (final item in behind) {
      item.$2();
    }

    // --- Pavement, back to front --------------------------------------------
    final front = <(double, void Function())>[];
    for (final item in layout.furniture) {
      if (!camera.visible(item.z) || item.z - camera.cameraZ > drawDistance) continue;
      front.add((item.z, () => _furniture(canvas, item)));
    }
    for (final stop in layout.stops) {
      if (!camera.visible(stop.z) || stop.z - camera.cameraZ > drawDistance) continue;
      final look = looks[stop.station.id];
      if (look == null) continue;
      if (stop.propArt != null) {
        front.add((stop.z + 0.6, () => _prop(canvas, stop)));
      }
      front.add((stop.z, () => _person(canvas, stop, look)));
    }
    front.sort((a, b) => b.$1.compareTo(a.$1));
    for (final item in front) {
      item.$2();
    }

    // Signs last, so a landmark's name is readable even when the building
    // itself is partly behind something nearer.
    for (final stop in layout.stops) {
      _landmarkSign(canvas, stop);
    }
    for (final stop in layout.stops) {
      final look = looks[stop.station.id];
      if (look != null) _nameTag(canvas, stop, look);
    }
  }

  // --- Backdrop ---------------------------------------------------------------

  void _sky(Canvas canvas, Size size) {
    final horizon = camera.horizon;
    final sky = Rect.fromLTWH(0, 0, size.width, horizon + 1);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = ui.Gradient.linear(
          sky.topCenter,
          sky.bottomCenter,
          [theme.skyTop, Color.lerp(theme.skyTop, Palette.white, 0.75)!],
        ),
    );

    // A distant skyline along the horizon, so the far end of the street is
    // a city rather than a line. Seeded per city, so it never shimmers.
    final random = math.Random(layout.city.id.length * 7919 + layout.city.id.codeUnitAt(0));
    final paint = Paint()..color = Color.lerp(Palette.grayShade, Palette.white, 0.45)!;
    var x = 0.0;
    while (x < size.width) {
      final width = 14 + random.nextDouble() * 34;
      final height = 8 + random.nextDouble() * horizon * 0.16;
      canvas.drawRect(Rect.fromLTWH(x, horizon - height, width + 1, height), paint);
      x += width;
    }
  }

  void _ground(Canvas canvas, Size size) {
    final horizon = camera.horizon;
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, size.height),
      Paint()..color = Palette.grayLit,
    );

    final near = camera.cameraZ + StreetCamera.nearClip;
    final far = camera.cameraZ + 600;

    // Open squares in front of the landmarks: paler paving that runs back
    // from the building line.
    final plaza = Paint()..color = Palette.white;
    for (final stop in layout.stops) {
      if (stop.landmarkArt == null) continue;
      final (from, to) = stop.plazaSpan;
      if (to < near || from - camera.cameraZ > drawDistance) continue;
      final z0 = math.max(from, near);
      final inner = stop.sign * StreetLayout.walkwayHalf;
      final outer = stop.sign * 60;
      _quad(canvas, [
        camera.project(inner, 0, z0),
        camera.project(outer, 0, z0),
        camera.project(outer, 0, to),
        camera.project(inner, 0, to),
      ], plaza);
    }

    // The walkway down the middle.
    const half = StreetLayout.walkwayHalf;
    _quad(canvas, [
      camera.project(-half, 0, near),
      camera.project(half, 0, near),
      camera.project(half, 0, far),
      camera.project(-half, 0, far),
    ], Paint()..color = theme.walkway);

    // Paving joints across the walkway. They're what make walking visible:
    // the lines stream towards you as you move.
    const step = 2.5;
    final joint = Paint()
      ..color = Palette.grayShade
      ..strokeWidth = 1;
    var z = (near / step).ceil() * step;
    for (; z < camera.cameraZ + 140; z += step) {
      final a = camera.project(-half, 0, z);
      final b = camera.project(half, 0, z);
      joint.strokeWidth = (camera.scaleAt(z) * 0.05).clamp(0.5, 2.0);
      canvas.drawLine(a, b, joint);
    }

    // Kerbs.
    final kerb = Paint()
      ..color = Palette.ink
      ..strokeWidth = 2;
    for (final x in [-half, half]) {
      canvas.drawLine(camera.project(x, 0, near), camera.project(x, 0, far), kerb);
    }
  }

  // --- Building line ----------------------------------------------------------

  void _building(Canvas canvas, StreetBuilding building) {
    final near = math.max(building.near, camera.cameraZ + StreetCamera.nearClip);
    final far = building.far;
    final x = building.x;
    final h = building.height;
    final sign = x.sign;
    final depth = near - camera.cameraZ;
    final colour = _fogged(theme.facades[building.tone % theme.facades.length], depth);
    final outline = Paint()
      ..color = _fogged(Palette.ink, depth)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (camera.scaleAt(near) * 0.06).clamp(0.6, 2.5)
      ..strokeJoin = StrokeJoin.round;

    // The end wall facing you, only when the building's real near end is in
    // view. Drawn first so the front's outline sits on top of the corner.
    if (building.near >= camera.cameraZ + StreetCamera.nearClip) {
      final corner = [
        camera.project(x, 0, near),
        camera.project(x + sign * 12, 0, near),
        camera.project(x + sign * 12, h, near),
        camera.project(x, h, near),
      ];
      _quad(canvas, corner, Paint()..color = Color.lerp(colour, Palette.ink, 0.16)!);
      _quad(canvas, corner, outline);
    }

    final front = [
      camera.project(x, 0, near),
      camera.project(x, 0, far),
      camera.project(x, h, far),
      camera.project(x, h, near),
    ];
    _quad(canvas, front, Paint()..color = colour);

    // Windows, floor by floor. Skipped once they'd be under a couple of
    // pixels: at that size they're noise and the cost adds up.
    if (camera.scaleAt(far) * 1.4 > 2) {
      final glass = Paint()..color = _fogged(Palette.inkSoft, depth);
      for (var y = 3.6; y + 1.5 < h - 0.6; y += 3.0) {
        for (var z = building.near + 1.2; z + 1.2 < far - 0.8; z += 2.6) {
          if (z - camera.cameraZ < StreetCamera.nearClip) continue;
          if (camera.scaleAt(z + 1.2) * 1.2 < 2) break;
          _quad(canvas, [
            camera.project(x, y, z),
            camera.project(x, y, z + 1.2),
            camera.project(x, y + 1.5, z + 1.2),
            camera.project(x, y + 1.5, z),
          ], glass);
        }
      }
    }

    // Shopfront awning along the ground floor.
    final awning = Paint()..color = _fogged(Palette.lemon, depth);
    _quad(canvas, [
      camera.project(x, 2.5, near),
      camera.project(x, 2.5, far),
      camera.project(x, 3.0, far),
      camera.project(x, 3.0, near),
    ], awning);

    _quad(canvas, front, outline);
  }

  void _landmark(Canvas canvas, StreetStop stop) {
    final art = stop.landmarkArt!;
    final size = stop.landmarkSize;
    final scale = camera.scaleAt(stop.landmarkZ);
    final base = camera.project(stop.landmarkX, 0, stop.landmarkZ);
    final rect = Rect.fromLTWH(
      base.dx - size.width * scale / 2,
      base.dy - size.height * scale,
      size.width * scale,
      size.height * scale,
    );
    VoxelGridPainter.paintRows(canvas, art.rows, rect);
  }

  void _landmarkSign(Canvas canvas, StreetStop stop) {
    final landmark = stop.landmark;
    if (landmark == null || stop.landmarkArt == null) return;
    final depth = stop.landmarkZ - camera.cameraZ;
    if (depth < StreetCamera.nearClip || depth > 110) return;
    final scale = camera.scaleAt(stop.landmarkZ);
    final top = camera.project(stop.landmarkX, stop.landmarkSize.height, stop.landmarkZ);
    final fontSize = (scale * 0.9).clamp(9.0, 16.0);
    _tag(
      canvas,
      landmark.label,
      Offset(top.dx, top.dy - 6),
      fontSize: fontSize,
      fill: Palette.ink,
      text: Palette.white,
      // Fades in as it comes out of the haze, rather than popping.
      opacity: ((110 - depth) / 30).clamp(0.0, 1.0),
    );
  }

  // --- Pavement ---------------------------------------------------------------

  void _furniture(Canvas canvas, StreetFurniture item) {
    final art = voxelProp(item.sprite);
    if (art == null) return;
    _billboard(canvas, art.rows, item.x, item.z, item.height);
  }

  void _prop(Canvas canvas, StreetStop stop) {
    final art = stop.propArt!;
    final x = stop.sign * (StreetLayout.personX + 1.9);
    _billboard(canvas, art.rows, x, stop.z + 0.6, StreetLayout.propHeight * 0.8);
  }

  void _billboard(Canvas canvas, List<String> rows, double x, double z, double height) {
    final scale = camera.scaleAt(z);
    final base = camera.project(x, 0, z);
    final h = height * scale;
    final w = h * rows.first.length / rows.length;
    VoxelGridPainter.paintRows(
      canvas,
      rows,
      Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h),
    );
  }

  void _person(Canvas canvas, StreetStop stop, StopLook look) {
    final rect = personRect(stop, look, camera);
    if (rect == null) return;

    // A soft shadow under the feet grounds the sprite on the pavement.
    canvas.drawOval(
      Rect.fromCenter(
        center: rect.bottomCenter,
        width: rect.width * 0.9,
        height: rect.width * 0.22,
      ),
      Paint()..color = Palette.ink.withValues(alpha: 0.18),
    );

    if (look.locked) {
      canvas.saveLayer(rect.inflate(2), Paint()..color = const Color(0x73000000));
    }

    // Everyone faces the walkway: sprites are drawn facing right, so the
    // people on the right pavement are mirrored.
    final mirrored = stop.side == StreetSide.right;
    if (mirrored) {
      canvas.save();
      canvas.translate(rect.center.dx, 0);
      canvas.scale(-1, 1);
      canvas.translate(-rect.center.dx, 0);
    }
    final image = look.image;
    if (image != null) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.none,
      );
    } else {
      VoxelGridPainter.paintRows(canvas, voxelCharacter(look.spriteKey).rows, rect);
    }
    if (mirrored) canvas.restore();
    if (look.locked) canvas.restore();
  }

  void _nameTag(Canvas canvas, StreetStop stop, StopLook look) {
    final depth = stop.z - camera.cameraZ;
    if (depth < StreetCamera.nearClip || depth > 60) return;
    final rect = personRect(stop, look, camera);
    if (rect == null) return;
    final fontSize = (camera.scaleAt(stop.z) * 0.22).clamp(8.0, 13.0);
    final tag = _tag(
      canvas,
      look.name,
      Offset(rect.center.dx, rect.top - 4),
      fontSize: fontSize,
      fill: Palette.ink,
      text: Palette.white,
      opacity: ((60 - depth) / 15).clamp(0.0, 1.0),
    );

    // Finished: a star. Locked: a padlock.
    final badge = fontSize * 1.5;
    final at = Offset(tag.center.dx, tag.top - badge / 2 - 3);
    if (look.done) {
      final star = voxelIcon('star');
      if (star != null) {
        VoxelGridPainter.paintRows(
          canvas,
          star,
          Rect.fromCenter(center: at, width: badge, height: badge),
        );
      }
    } else if (look.locked) {
      final painter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(Icons.lock_rounded.codePoint),
          style: TextStyle(
            fontFamily: Icons.lock_rounded.fontFamily,
            package: Icons.lock_rounded.fontPackage,
            fontSize: badge,
            color: Palette.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
    }
  }

  // --- Helpers ----------------------------------------------------------------

  /// A dark pill with light text, centred on [bottomCentre]'s x and sitting
  /// on its y. Returns where it was drawn.
  Rect _tag(
    Canvas canvas,
    String label,
    Offset bottomCentre, {
    required double fontSize,
    required Color fill,
    required Color text,
    double opacity = 1,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: text.withValues(alpha: opacity),
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: camera.viewport.width * 0.7);
    final padH = fontSize * 0.5;
    final padV = fontSize * 0.2;
    final rect = Rect.fromLTWH(
      bottomCentre.dx - painter.width / 2 - padH,
      bottomCentre.dy - painter.height - padV * 2,
      painter.width + padH * 2,
      painter.height + padV * 2,
    );
    if (opacity <= 0) return rect;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(fontSize * 0.4)),
      Paint()..color = fill.withValues(alpha: opacity),
    );
    painter.paint(canvas, Offset(rect.left + padH, rect.top + padV));
    return rect;
  }

  void _quad(Canvas canvas, List<Offset> points, Paint paint) {
    canvas.drawPath(Path()..addPolygon(points, true), paint);
  }

  /// Blends towards the horizon haze with distance — the cheapest depth cue
  /// there is, and it stops far buildings competing with near ones.
  Color _fogged(Color colour, double depth) =>
      Color.lerp(colour, theme.haze, (depth / drawDistance).clamp(0.0, 0.7))!;

  @override
  bool shouldRepaint(StreetPainter old) =>
      old.camera.cameraZ != camera.cameraZ ||
      old.camera.viewport != camera.viewport ||
      old.looks != looks ||
      old.layout != layout;
}
