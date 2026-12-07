import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../features/map/geography.dart';
import '../../features/map/world_outlines.dart';
import '../../theme/palette.dart';
import 'flag_palette.dart';

/// A slowly turning voxel globe, sized to whatever box it's given.
///
/// Built from square tiles on a lat/long grid so it reads as the same blocky
/// world as everything else. The countries the app teaches fly their flags.
///
/// Which tiles are land is worked out once for the whole app ([_LandMask])
/// — it used to be a point-in-polygon test against every coastline, for
/// every tile, on every frame, behind the sign-in form.
class SpinningGlobe extends StatefulWidget {
  const SpinningGlobe({
    super.key,
    this.rotationPeriod = const Duration(seconds: 60),
  });

  final Duration rotationPeriod;

  @override
  State<SpinningGlobe> createState() => _SpinningGlobeState();
}

class _SpinningGlobeState extends State<SpinningGlobe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: widget.rotationPeriod,
  );

  bool _spinning = false;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Honour "reduce motion": park the globe where both taught countries
    // face the viewer.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldSpin = !reduceMotion;
    if (shouldSpin == _spinning) return;
    _spinning = shouldSpin;
    if (shouldSpin) {
      _spin.value = 0.02;
      _spin.repeat();
    } else {
      _spin.stop();
      _spin.value = 0.02;
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _spin,
        builder: (context, _) => CustomPaint(
          painter: _GlobePainter(turns: _spin.value),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Kept for the screens that put content over a globe: a soft sky with the
/// globe rising from the bottom, and [child] on top.
class GlobeBackground extends StatelessWidget {
  const GlobeBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: _SoftSky()),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) {
              final size = math.min(c.maxWidth * 1.15, c.maxHeight * 0.75);
              return Stack(
                children: [
                  Positioned(
                    left: (c.maxWidth - size) / 2,
                    bottom: -size * 0.28,
                    width: size,
                    height: size,
                    child: const SpinningGlobe(),
                  ),
                ],
              );
            },
          ),
        ),
        if (child != null) Positioned.fill(child: child!),
      ],
    );
  }
}

class _SoftSky extends StatelessWidget {
  const _SoftSky();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF8EC), Color(0xFFEAF5FB)],
        ),
      ),
    );
  }
}

/// Land/sea for every tile on the globe's grid, computed once.
class _LandMask {
  _LandMask._();

  static const double step = 6.0;

  /// Rows of (latitude, longitude step, land flags per column).
  static final List<({double lat, double lonStep, List<bool> land})> rows =
      _build();

  static List<({double lat, double lonStep, List<bool> land})> _build() {
    final out = <({double lat, double lonStep, List<bool> land})>[];
    for (var lat = -84.0; lat <= 84.0; lat += step) {
      final cosLat = math.cos(lat * math.pi / 180.0);
      // Keep tiles roughly square: fewer columns near the poles.
      final lonStep = (step / math.max(cosLat, 0.12)).clamp(step, 60.0);
      final land = <bool>[];
      for (var lon = -180.0; lon < 180.0; lon += lonStep) {
        land.add(_isLand(lat, lon));
      }
      out.add((lat: lat, lonStep: lonStep, land: land));
    }
    return out;
  }

  static bool _isLand(double lat, double lon) {
    for (final landmass in worldLandmasses) {
      if (_inside(lat, lon, landmass)) return true;
    }
    // The taught countries are traced in more detail than their continent.
    return _inside(lat, lon, spainOutline) ||
        _inside(lat, lon, swedenOutline) ||
        _inside(lat, lon, germanyOutline);
  }

  /// Ray casting in lat/long space.
  static bool _inside(double lat, double lon, List<LatLng> polygon) {
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i];
      final b = polygon[j];
      final crosses =
          (a.lat > lat) != (b.lat > lat) &&
          lon < (b.lon - a.lon) * (lat - a.lat) / (b.lat - a.lat) + a.lon;
      if (crosses) inside = !inside;
    }
    return inside;
  }
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({required this.turns});

  /// 0..1 of a full rotation.
  final double turns;

  /// Where each taught country's flagpole stands, and how tall it is as a
  /// fraction of the radius. Staggered so close neighbours don't collide.
  static const Map<String, ({LatLng at, double poleScale})> _taught = {
    'spain': (at: (lat: 40.0, lon: -3.7), poleScale: 0.10),
    'sweden': (at: (lat: 61.5, lon: 15.0), poleScale: 0.15),
    'germany': (at: (lat: 51.0, lon: 10.4), poleScale: 0.19),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2 * 0.86;
    final centre = size.center(Offset.zero);

    // Soft halo.
    canvas.drawCircle(
      centre,
      radius * 1.1,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          radius * 1.1,
          [
            Palette.oceanLit.withValues(alpha: 0.6),
            Palette.oceanLit.withValues(alpha: 0),
          ],
          [0.85, 1.0],
        ),
    );

    // Ocean, lit from the upper left.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(centre.dx - radius * 0.3, centre.dy - radius * 0.35),
          radius * 1.4,
          const [Color(0xFFD4ECF8), Palette.ocean, Palette.oceanDeep],
          const [0.0, 0.55, 1.0],
        ),
    );

    final spin = turns * 360.0;
    final paint = Paint()..isAntiAlias = false;
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
    );

    final tile = radius * (_LandMask.step * math.pi / 180.0) * 1.25;
    for (final row in _LandMask.rows) {
      final latRad = row.lat * math.pi / 180.0;
      final cosLat = math.cos(latRad);
      final y = centre.dy - radius * math.sin(latRad);
      for (var i = 0; i < row.land.length; i++) {
        if (!row.land[i]) continue;
        final lon = -180.0 + i * row.lonStep;
        final lonRad = (lon + spin) * math.pi / 180.0;
        final cosLon = math.cos(lonRad);
        if (cosLon <= 0.04) continue; // round the back
        final x = centre.dx + radius * cosLat * math.sin(lonRad);
        final shade = (1.0 - cosLon) * 0.4;
        paint.color = Color.lerp(Palette.green, Palette.oceanDeep, shade)!;
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(x, y),
            width: tile * cosLon.clamp(0.25, 1.0) + 0.7,
            height: tile + 0.7,
          ),
          paint,
        );
      }
    }
    canvas.restore();

    // Soft rim light instead of a black outline.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..color = Palette.white.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2, radius * 0.015),
    );

    for (final entry in _taught.entries) {
      _plantedFlag(
        canvas,
        centre,
        radius,
        spin,
        entry.key,
        entry.value.at,
        entry.value.poleScale,
      );
    }
  }

  void _plantedFlag(
    Canvas canvas,
    Offset centre,
    double radius,
    double spin,
    String country,
    LatLng at,
    double poleScale,
  ) {
    final latRad = at.lat * math.pi / 180.0;
    final lonRad = (at.lon + spin) * math.pi / 180.0;
    final cosLon = math.cos(lonRad);
    if (cosLon <= 0.10) return;

    final foot = Offset(
      centre.dx + radius * math.cos(latRad) * math.sin(lonRad),
      centre.dy - radius * math.sin(latRad),
    );
    final presence = ((cosLon - 0.10) / 0.90).clamp(0.0, 1.0);
    final alpha = 0.4 + 0.6 * presence;
    final poleHeight = radius * poleScale * (0.6 + 0.4 * presence);
    final outward = foot - centre;
    final direction = outward.distance < 1
        ? const Offset(0, -1)
        : outward / outward.distance;
    final top = foot + direction * poleHeight;

    final pole = Paint()
      ..color = Palette.ink.withValues(alpha: alpha * 0.8)
      ..strokeWidth = math.max(2.0, radius * 0.012)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(foot, top, pole);
    canvas.drawCircle(foot, math.max(2.5, radius * 0.014), pole);

    _wavingFlag(
      canvas,
      top: top,
      width: radius * 0.22 * (0.55 + 0.45 * presence),
      height: radius * 0.14 * (0.55 + 0.45 * presence),
      country: country,
      alpha: alpha,
    );
  }

  /// Each colour patch is its own wavy piece, so the bands and crosses
  /// follow the ripple like real cloth.
  void _wavingFlag(
    Canvas canvas, {
    required Offset top,
    required double width,
    required double height,
    required String country,
    required double alpha,
  }) {
    final phase = turns * math.pi * 10;
    final amplitude = height * 0.2;
    double waveAt(double t) =>
        math.sin(phase + t * math.pi * 2.2) * amplitude * t;

    // One patch of cloth: its top and bottom edges follow the ripple.
    Path patch(double x0, double x1, double from, double to) {
      final path = Path();
      for (var s = 0; s <= 12; s++) {
        final t = x0 + (x1 - x0) * s / 12;
        final p = Offset(top.dx + width * t, top.dy + from + waveAt(t));
        s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      for (var s = 12; s >= 0; s--) {
        final t = x0 + (x1 - x0) * s / 12;
        path.lineTo(top.dx + width * t, top.dy + to + waveAt(t));
      }
      return path..close();
    }

    Path strip(double from, double to) => patch(0, 1, from, to);

    for (final p in FlagColours.patchesFor(country)) {
      canvas.drawPath(
        patch(p.left, p.right, height * p.top, height * p.bottom),
        Paint()..color = p.color.withValues(alpha: alpha),
      );
    }
    canvas.drawPath(
      strip(0, height),
      Paint()
        ..color = Palette.ink.withValues(alpha: alpha * 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, width * 0.04)
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlobePainter old) => old.turns != turns;
}
