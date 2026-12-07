import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../art/voxel_characters.dart';
import '../../art/voxel_icons.dart';
import '../../art/voxel_palette.dart';
import '../../art/voxel_props.dart';
import '../../data/models/world.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/sprite_pictures.dart';
import 'street_layout.dart';

/// How a stop's person should be drawn.
class StopLook {
  const StopLook({
    required this.spriteKey,
    required this.name,
    this.image,
    this.done = false,
    this.locked = false,
    this.next = false,
  });

  final String spriteKey;
  final String name;

  /// Generated art, once loaded. Null = draw the painted voxel character.
  final ui.Image? image;

  final bool done;
  final bool locked;

  /// The person to talk to next. Gets a warm glow on the ground.
  final bool next;

  double get aspect {
    final image = this.image;
    if (image != null) return image.width / image.height;
    final character = voxelCharacter(spriteKey);
    return character.width / character.height;
  }
}

/// Pastel facades and sky per city theme.
class StreetTheme {
  const StreetTheme({
    required this.facades,
    required this.awnings,
    required this.walkway,
    required this.pavement,
    required this.skyTop,
  });

  final List<Color> facades;
  final List<Color> awnings;
  final Color walkway;
  final Color pavement;
  final Color skyTop;

  static StreetTheme of(String theme) => switch (theme) {
    'seafront' => const StreetTheme(
      facades: [
        Color(0xFFFFFBF2),
        Color(0xFFE9F3F8),
        Color(0xFFFFF0D9),
        Color(0xFFF4ECE0),
      ],
      awnings: [Color(0xFF9FD0EC), Color(0xFFFFD65C), Color(0xFFFFB59E)],
      walkway: Color(0xFFF3E5C9),
      pavement: Color(0xFFF7EEDD),
      skyTop: Color(0xFF94CDEE),
    ),
    'market' => const StreetTheme(
      facades: [
        Color(0xFFFFE9C7),
        Color(0xFFFDE0D4),
        Color(0xFFF2EBD9),
        Color(0xFFE4EED9),
      ],
      awnings: [Color(0xFFFFB59E), Color(0xFF9CCB8F), Color(0xFFFFD65C)],
      walkway: Color(0xFFEADBC4),
      pavement: Color(0xFFF1E6D3),
      skyTop: Color(0xFFA9D7F1),
    ),
    // Gamla stan and Haga: soft ochre, falu-red, butter and sage plaster
    // under a cooler northern sky.
    'nordic' => const StreetTheme(
      facades: [
        Color(0xFFF8D9A8),
        Color(0xFFF2C1B2),
        Color(0xFFFFEFC4),
        Color(0xFFDCE8D2),
      ],
      awnings: [Color(0xFF8DB8DA), Color(0xFFFFD65C), Color(0xFFE59A8A)],
      walkway: Color(0xFFE6DDD0),
      pavement: Color(0xFFEFE9DF),
      skyTop: Color(0xFF8FC3E8),
    ),
    _ => const StreetTheme(
      facades: [
        Color(0xFFFFF3DD),
        Color(0xFFF6E3D4),
        Color(0xFFEDE8F4),
        Color(0xFFFFEBC2),
      ],
      awnings: [Color(0xFFFFD65C), Color(0xFFFFB59E), Color(0xFF9CCB8F)],
      walkway: Color(0xFFEFE2CC),
      pavement: Color(0xFFF6EEDF),
      skyTop: Palette.sky,
    ),
  };

  /// Haze at the horizon, which far buildings fade into.
  Color get haze => const Color(0xFFF4F1EC);
}

/// Where a stop's person is on screen, for tapping and for placing UI over
/// them. Null when they're behind the camera.
Rect? personRect(
  StreetStop stop,
  StopLook look,
  StreetCamera camera, {
  double hop = 0,
}) {
  if (!camera.visible(stop.z)) return null;
  final feet = camera.project(stop.sign * StreetLayout.personX, 0, stop.z);
  final height = StreetLayout.personHeight * camera.scaleAt(stop.z);
  final width = height * look.aspect;
  return Rect.fromLTWH(
    feet.dx - width / 2,
    feet.dy - height - hop * height,
    width,
    height,
  );
}

/// Draws the street: sky, buildings, landmarks and the people along it.
///
/// Painted back to front in two bands: whatever stands on or behind the
/// building line, then whatever stands on the pavement in front of it.
/// Something on the pavement is always nearer the walkway than any wall at
/// the same depth, so the two bands can be sorted separately.
///
/// Driven by [repaint] — the walk loop ticks it every frame — so moving
/// repaints this canvas only, not the screen's widgets.
class StreetPainter extends CustomPainter {
  StreetPainter({
    required this.layout,
    required this.cameraOf,
    required this.looks,
    required this.theme,
    required this.hopOf,
    super.repaint,
  });

  final StreetLayout layout;

  /// Reads the current camera; called at paint time so every frame uses the
  /// latest position without rebuilding the painter.
  final StreetCamera Function(Size size) cameraOf;

  /// By station id.
  final Map<String, StopLook> looks;

  final StreetTheme theme;

  /// How high a stop's person is hopping (0..1 of their height) right now.
  final double Function(String stationId) hopOf;

  /// Beyond this, nothing but the skyline is drawn.
  static const double drawDistance = 280;

  late StreetCamera camera;

  @override
  void paint(Canvas canvas, Size size) {
    camera = cameraOf(size);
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
      if (!camera.visible(item.z) || item.z - camera.cameraZ > drawDistance) {
        continue;
      }
      front.add((item.z, () => _furniture(canvas, item)));
    }
    for (final stop in layout.stops) {
      if (!camera.visible(stop.z) || stop.z - camera.cameraZ > drawDistance) {
        continue;
      }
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
          [theme.skyTop, const Color(0xFFE7F3FA), const Color(0xFFFFF0DA)],
          const [0.0, 0.7, 1.0],
        ),
    );

    // Soft clouds that drift a little as you walk, for parallax.
    final cloud = Paint()..color = Palette.white.withValues(alpha: 0.8);
    final drift = (camera.cameraZ * 0.6) % (size.width * 1.6);
    for (final (fx, fy, fw) in const [
      (0.15, 0.25, 0.3),
      (0.7, 0.12, 0.22),
      (1.15, 0.42, 0.18),
    ]) {
      final w = size.width * fw;
      var x = size.width * fx - drift;
      if (x < -w) x += size.width * 1.6;
      final c = Offset(x, horizon * fy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: w, height: w * 0.26),
          Radius.circular(w),
        ),
        cloud,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: c + Offset(-w * 0.1, -w * 0.11),
            width: w * 0.5,
            height: w * 0.26,
          ),
          Radius.circular(w),
        ),
        cloud,
      );
    }

    // A distant skyline along the horizon, so the far end of the street is
    // a city rather than a line. Seeded per city, so it never shimmers.
    final random = math.Random(
      layout.city.id.length * 7919 + layout.city.id.codeUnitAt(0),
    );
    final paint = Paint()..color = const Color(0xFFDCD6EC);
    var x = 0.0;
    while (x < size.width) {
      final width = 14 + random.nextDouble() * 34;
      final height = 8 + random.nextDouble() * horizon * 0.16;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, horizon - height, width + 1, height + 1),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        paint,
      );
      x += width;
    }
  }

  void _ground(Canvas canvas, Size size) {
    final horizon = camera.horizon;
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, size.height),
      Paint()..color = theme.pavement,
    );

    final near = camera.cameraZ + StreetCamera.nearClip;
    final far = camera.cameraZ + 600;

    // Open squares in front of the landmarks: paler paving.
    final plaza = Paint()..color = const Color(0xFFFFFBF3);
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

    // Paving joints across the walkway: they stream towards you as you move,
    // which is what makes walking visible.
    const step = 2.5;
    final joint = Paint()..color = const Color(0xFFDCCAB0);
    var z = (near / step).ceil() * step;
    for (; z < camera.cameraZ + 140; z += step) {
      joint.strokeWidth = (camera.scaleAt(z) * 0.04).clamp(0.5, 1.6);
      canvas.drawLine(
        camera.project(-half, 0, z),
        camera.project(half, 0, z),
        joint,
      );
    }

    // Soft kerbs.
    final kerb = Paint()
      ..color = const Color(0xFFD6C3A5)
      ..strokeWidth = 2;
    for (final x in [-half, half]) {
      canvas.drawLine(
        camera.project(x, 0, near),
        camera.project(x, 0, far),
        kerb,
      );
    }
  }

  // --- Building line ----------------------------------------------------------

  void _building(Canvas canvas, StreetBuilding building) {
    final near = math.max(
      building.near,
      camera.cameraZ + StreetCamera.nearClip,
    );
    final far = building.far;
    final x = building.x;
    final h = building.height;
    final sign = x.sign;
    final depth = near - camera.cameraZ;
    final base = theme.facades[building.tone % theme.facades.length];
    final colour = _fogged(base, depth);
    final edge = _fogged(
      Color.lerp(base, const Color(0xFF8C7E92), 0.35)!,
      depth,
    );
    final outline = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = (camera.scaleAt(near) * 0.04).clamp(0.5, 1.6)
      ..strokeJoin = StrokeJoin.round;

    // The end wall facing you, only when the building's real near end is in
    // view.
    if (building.near >= camera.cameraZ + StreetCamera.nearClip) {
      final corner = [
        camera.project(x, 0, near),
        camera.project(x + sign * 12, 0, near),
        camera.project(x + sign * 12, h, near),
        camera.project(x, h, near),
      ];
      _quad(
        canvas,
        corner,
        Paint()..color = Color.lerp(colour, const Color(0xFF6D6380), 0.12)!,
      );
      _quad(canvas, corner, outline);
    }

    final front = [
      camera.project(x, 0, near),
      camera.project(x, 0, far),
      camera.project(x, h, far),
      camera.project(x, h, near),
    ];
    _quad(canvas, front, Paint()..color = colour);

    // Roof line: a slightly darker band along the top.
    _quad(canvas, [
      camera.project(x, h - 0.6, near),
      camera.project(x, h - 0.6, far),
      camera.project(x, h, far),
      camera.project(x, h, near),
    ], Paint()..color = Color.lerp(colour, edge, 0.5)!);

    // Windows, floor by floor, catching a little sky. Skipped once they'd
    // be under a couple of pixels.
    if (camera.scaleAt(far) * 1.4 > 2) {
      final glass = Paint()..color = _fogged(const Color(0xFFA9C7DA), depth);
      for (var y = 3.6; y + 1.5 < h - 0.8; y += 3.0) {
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

    // Shop awning along the ground floor, a different colour per shop.
    final awning = Paint()
      ..color = _fogged(
        theme.awnings[building.tone % theme.awnings.length],
        depth,
      );
    _quad(canvas, [
      camera.project(x, 2.4, near),
      camera.project(x, 2.4, far),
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
    SpritePictures.draw(canvas, art.rows, rect, legend: softSceneryLegend);
  }

  void _landmarkSign(Canvas canvas, StreetStop stop) {
    final landmark = stop.landmark;
    if (landmark == null || stop.landmarkArt == null) return;
    final depth = stop.landmarkZ - camera.cameraZ;
    if (depth < StreetCamera.nearClip || depth > 110) return;
    final scale = camera.scaleAt(stop.landmarkZ);
    final top = camera.project(
      stop.landmarkX,
      stop.landmarkSize.height,
      stop.landmarkZ,
    );
    final fontSize = (scale * 0.9).clamp(10.0, 16.0);
    _tag(
      canvas,
      landmark.label,
      Offset(top.dx, top.dy - 6),
      fontSize: fontSize,
      fill: Palette.ink.withValues(alpha: 0.82),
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
    _billboard(
      canvas,
      art.rows,
      x,
      stop.z + 0.6,
      StreetLayout.propHeight * 0.8,
    );
  }

  void _billboard(
    Canvas canvas,
    List<String> rows,
    double x,
    double z,
    double height,
  ) {
    final scale = camera.scaleAt(z);
    final base = camera.project(x, 0, z);
    final h = height * scale;
    final w = h * rows.first.length / rows.length;
    canvas.drawOval(
      Rect.fromCenter(center: base, width: w * 0.8, height: w * 0.16),
      Paint()..color = Palette.shadow,
    );
    SpritePictures.draw(
      canvas,
      rows,
      Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h),
      legend: softSceneryLegend,
    );
  }

  void _person(Canvas canvas, StreetStop stop, StopLook look) {
    final hop = hopOf(stop.station.id);
    final rect = personRect(stop, look, camera, hop: hop);
    if (rect == null) return;
    final feet = Offset(rect.center.dx, rect.bottom + hop * rect.height);

    // Warm glow on the ground under whoever you should talk to next.
    if (look.next) {
      canvas.drawOval(
        Rect.fromCenter(
          center: feet,
          width: rect.width * 1.9,
          height: rect.width * 0.55,
        ),
        Paint()
          ..shader = ui.Gradient.radial(feet, rect.width, [
            Palette.peach.withValues(alpha: 0.75),
            Palette.peach.withValues(alpha: 0),
          ]),
      );
    }

    // A soft shadow that shrinks as they hop.
    canvas.drawOval(
      Rect.fromCenter(
        center: feet,
        width: rect.width * 0.85 * (1 - hop),
        height: rect.width * 0.2 * (1 - hop),
      ),
      Paint()..color = Palette.shadow,
    );

    if (look.locked) {
      canvas.saveLayer(
        rect.inflate(2),
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0x8CE9E4F2),
            BlendMode.srcATop,
          ),
      );
    }

    // Everyone faces the walkway: sprites face right, so the people on the
    // right pavement are mirrored.
    final mirrored = stop.side == StreetSide.right;
    final image = look.image;
    if (image != null) {
      if (mirrored) {
        canvas.save();
        canvas.translate(rect.center.dx, 0);
        canvas.scale(-1, 1);
        canvas.translate(-rect.center.dx, 0);
      }
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.none,
      );
      if (mirrored) canvas.restore();
    } else {
      SpritePictures.draw(
        canvas,
        voxelCharacter(look.spriteKey).rows,
        rect,
        flipX: mirrored,
      );
    }
    if (look.locked) canvas.restore();
  }

  void _nameTag(Canvas canvas, StreetStop stop, StopLook look) {
    final depth = stop.z - camera.cameraZ;
    if (depth < StreetCamera.nearClip || depth > 60) return;
    final rect = personRect(stop, look, camera, hop: hopOf(stop.station.id));
    if (rect == null) return;
    final fontSize = (camera.scaleAt(stop.z) * 0.22).clamp(9.0, 14.0);
    final tag = _tag(
      canvas,
      look.name,
      Offset(rect.center.dx, rect.top - 5),
      fontSize: fontSize,
      fill: look.next ? Palette.peach : Palette.white,
      text: Palette.ink,
      opacity: ((60 - depth) / 15).clamp(0.0, 1.0),
    );

    // Finished: a star. Locked: a padlock.
    final badge = fontSize * 1.5;
    final at = Offset(tag.center.dx, tag.top - badge / 2 - 3);
    if (look.done) {
      final star = voxelIcon('star');
      if (star != null) {
        SpritePictures.draw(
          canvas,
          star,
          Rect.fromCenter(center: at, width: badge, height: badge),
        );
      }
    } else if (look.locked) {
      final painter = _textPainter(
        String.fromCharCode(Icons.lock_rounded.codePoint),
        TextStyle(
          fontFamily: Icons.lock_rounded.fontFamily,
          package: Icons.lock_rounded.fontPackage,
          fontSize: badge,
          color: Palette.inkSoft,
        ),
      );
      painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
    }
  }

  // --- Helpers ----------------------------------------------------------------

  /// Laid-out text, kept between frames: the same handful of names are drawn
  /// every frame, and laying text out is the expensive part of drawing it.
  static final Map<(String, TextStyle), TextPainter> _textCache = {};

  static TextPainter _textPainter(String text, TextStyle style) {
    if (_textCache.length > 200) _textCache.clear();
    return _textCache.putIfAbsent(
      (text, style),
      () => TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 260),
    );
  }

  /// A rounded pill with text, centred on [bottomCentre]'s x and sitting on
  /// its y. Returns where it was drawn.
  Rect _tag(
    Canvas canvas,
    String label,
    Offset bottomCentre, {
    required double fontSize,
    required Color fill,
    required Color text,
    double opacity = 1,
  }) {
    // Font size rounded to a half point so the cache isn't defeated by
    // every fractional size during a walk.
    final size = (fontSize * 2).roundToDouble() / 2;
    final painter = _textPainter(
      label,
      TextStyle(
        color: text,
        fontSize: size,
        fontWeight: FontWeight.w800,
        fontFamily: AppTheme.fontFamily,
      ),
    );
    final padH = size * 0.6;
    final padV = size * 0.25;
    final rect = Rect.fromLTWH(
      bottomCentre.dx - painter.width / 2 - padH,
      bottomCentre.dy - painter.height - padV * 2,
      painter.width + padH * 2,
      painter.height + padV * 2,
    );
    if (opacity <= 0) return rect;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    final layer = opacity < 1;
    if (layer) {
      canvas.saveLayer(
        rect.inflate(4),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
    canvas.drawRRect(
      rrect.shift(const Offset(0, 1.5)),
      Paint()..color = Palette.shadow,
    );
    canvas.drawRRect(rrect, Paint()..color = fill);
    painter.paint(canvas, Offset(rect.left + padH, rect.top + padV));
    if (layer) canvas.restore();
    return rect;
  }

  void _quad(Canvas canvas, List<Offset> points, Paint paint) {
    canvas.drawPath(Path()..addPolygon(points, true), paint);
  }

  /// Blends towards the horizon haze with distance — the cheapest depth cue
  /// there is, and it stops far buildings competing with near ones.
  Color _fogged(Color colour, double depth) =>
      Color.lerp(colour, theme.haze, (depth / drawDistance).clamp(0.0, 0.75))!;

  @override
  bool shouldRepaint(StreetPainter old) =>
      old.looks != looks || old.layout != layout || old.theme != theme;
}
