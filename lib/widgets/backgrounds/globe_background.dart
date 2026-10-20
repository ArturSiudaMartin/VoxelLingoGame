import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../features/map/geography.dart';
import '../../features/map/world_outlines.dart';
import '../../theme/palette.dart';
import 'flag_palette.dart';

/// Slowly rotating voxel globe, used behind the sign-in and language screens.
///
/// Built out of square tiles on a lat/long grid rather than a smooth sphere,
/// so it reads as the same blocky world as the rest of the app. Countries the
/// app teaches are filled with their flag colours; everything else is ocean.
class GlobeBackground extends StatefulWidget {
  const GlobeBackground({
    super.key,
    this.child,
    this.rotationPeriod = const Duration(seconds: 48),
  });

  final Widget? child;

  /// One full turn. Deliberately slow — this sits behind a sign-up form and
  /// must never pull attention off it.
  final Duration rotationPeriod;

  @override
  State<GlobeBackground> createState() => _GlobeBackgroundState();
}

class _GlobeBackgroundState extends State<GlobeBackground>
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
    // Honour the platform "reduce motion" setting. A slowly rotating globe is
    // exactly the kind of continuous background movement that setting exists
    // to stop — and as a side benefit it keeps the widget settleable, so it
    // doesn't stall anything waiting for animations to finish.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldSpin = !reduceMotion;
    if (shouldSpin == _spinning) return;
    _spinning = shouldSpin;
    if (shouldSpin) {
      _spin.repeat();
    } else {
      _spin.stop();
      // Park it at an angle where both taught countries are visible.
      _spin.value = 0.03;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: Palette.gray,
            child: AnimatedBuilder(
              animation: _spin,
              builder: (context, _) => CustomPaint(
                painter: _GlobePainter(turns: _spin.value),
                isComplex: true,
              ),
            ),
          ),
        ),
        if (widget.child != null) Positioned.fill(child: widget.child!),
      ],
    );
  }
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({required this.turns});

  /// 0..1 of a full rotation.
  final double turns;

  /// Tile resolution in degrees. 6 keeps the block count sane while still
  /// resolving Spain and Germany as recognisable patches.
  static const double _step = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Fill most of the screen, per the brief. Sized off the width and pushed
    // up towards the top third so the globe sits *behind the form* rather
    // than below it — otherwise the translucent panels have nothing to show
    // through them. Slight bleed past the side edges is intentional.
    final radius = math.max(size.width, size.height * 0.52) * 0.54;
    final centre = Offset(size.width / 2, size.height * 0.42);

    // Soft halo so the globe sits on the background rather than being cut out.
    canvas.drawCircle(
      centre,
      radius * 1.06,
      Paint()..color = Palette.oceanLit.withValues(alpha: 0.35),
    );

    // Ocean, lit from the upper left and deepening towards the limb — the
    // cheapest way to make a flat circle read as a sphere.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(centre.dx - radius * 0.3, centre.dy - radius * 0.3),
          radius * 1.35,
          [Palette.oceanLit, Palette.ocean, Palette.oceanDeep],
          [0.0, 0.55, 1.0],
        ),
    );

    final spin = turns * 360.0;
    final paint = Paint()..isAntiAlias = false;

    // Tiles are square, so ones near the limb would otherwise poke out past
    // the rim and break the silhouette.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: radius)));

    // Walk the sphere in lat/long and draw the tiles facing us.
    for (var lat = -84.0; lat <= 84.0; lat += _step) {
      final latRad = lat * math.pi / 180.0;
      final cosLat = math.cos(latRad);
      final sinLat = math.sin(latRad);

      // Keep tiles roughly square: fewer columns near the poles.
      final lonStep = (_step / math.max(cosLat, 0.12)).clamp(_step, 60.0);

      for (var lon = -180.0; lon < 180.0; lon += lonStep) {
        // Rotate east as time passes.
        final lonRad = (lon + spin) * math.pi / 180.0;
        final cosLon = math.cos(lonRad);
        if (cosLon <= 0.04) continue; // facing away from us

        final x = centre.dx + radius * cosLat * math.sin(lonRad);
        final y = centre.dy - radius * sinLat;

        if (!_isLand(lat, lon)) continue;

        // Tile size shrinks towards the limb, which is what gives the
        // curvature away without any real 3D.
        final tile = radius * (_step * math.pi / 180.0) * 1.25;
        final w = tile * cosLon.clamp(0.25, 1.0);
        final h = tile;

        // Darken towards the limb so the sphere reads as lit from the front.
        // Lerping *towards ink* keeps the tile opaque; lerping from a
        // transparent colour would just fade it out.
        final shade = (1.0 - cosLon) * 0.45;
        paint.color = Color.lerp(Palette.green, Palette.oceanDeep, shade)!;

        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, y), width: w + 0.7, height: h + 0.7),
          paint,
        );
      }
    }

    canvas.restore();

    // Outline over the tiles.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    // Flags last. At 6-degree tiles Spain is barely three blocks across, far
    // too small to read as a flag, so each taught country flies one from a
    // pole planted in it.
    for (final entry in _taughtCountries.entries) {
      _drawPlantedFlag(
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

  /// Where each taught country's flagpole is planted, and how tall the pole
  /// stands as a fraction of the globe's radius.
  ///
  /// Kept short so the flag reads as flying *over its country* rather than
  /// hovering in space, and staggered so Spain's and Germany's don't collide —
  /// they're close neighbours at this scale.
  static const Map<String, ({LatLng at, double poleScale})> _taughtCountries = {
    'spain': (at: (lat: 40.0, lon: -3.7), poleScale: 0.09),
    'germany': (at: (lat: 51.0, lon: 10.4), poleScale: 0.17),
  };

  /// A flag on a pole, planted in the country and waving.
  ///
  /// Replaces the old pointer badge: the pole's foot sits on the country's
  /// real position, so the flag travels with the land as the globe turns
  /// rather than floating beside it.
  void _drawPlantedFlag(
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
    if (cosLon <= 0.10) return; // round the back

    // Foot of the pole: the country itself.
    final foot = Offset(
      centre.dx + radius * math.cos(latRad) * math.sin(lonRad),
      centre.dy - radius * math.sin(latRad),
    );

    // Fade and shorten as the country rotates away, so the flag reads as
    // standing on a sphere rather than pasted on the front.
    final presence = ((cosLon - 0.10) / 0.90).clamp(0.0, 1.0);
    final alpha = 0.35 + 0.65 * presence;
    final poleHeight = radius * poleScale * (0.6 + 0.4 * presence);

    // Poles stand along the surface normal, which at this projection is
    // simply "away from the centre of the disc".
    final outward = foot - centre;
    final direction = outward.distance < 1
        ? const Offset(0, -1)
        : outward / outward.distance;
    final top = foot + direction * poleHeight;

    final ink = Paint()
      ..color = Palette.ink.withValues(alpha: alpha)
      ..strokeWidth = math.max(2.0, radius * 0.012)
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(foot, top, ink);
    // A little base so the pole reads as planted rather than floating.
    canvas.drawCircle(foot, math.max(2.5, radius * 0.014), ink);

    _drawWavingFlag(
      canvas: canvas,
      top: top,
      // Flags fly out to the right of the pole, following the spin.
      width: radius * 0.22 * (0.55 + 0.45 * presence),
      height: radius * 0.14 * (0.55 + 0.45 * presence),
      country: country,
      alpha: alpha,
    );
  }

  /// The flag itself: a rectangle bent into a shallow wave.
  ///
  /// Each colour band is drawn as its own wavy strip rather than clipping a
  /// straight flag, so the bands follow the ripple like real cloth.
  void _drawWavingFlag({
    required Canvas canvas,
    required Offset top,
    required double width,
    required double height,
    required String country,
    required double alpha,
  }) {
    final bands = FlagColours.bandsFor(country);
    // Spain's middle band is double height, like the real flag.
    final weights = country == 'spain'
        ? const [0.25, 0.5, 0.25]
        : List<double>.filled(bands.length, 1 / bands.length);

    // Phase is derived from the rotation so the cloth ripples as it turns.
    final phase = turns * math.pi * 8;
    // How far the cloth lifts and falls across its length.
    final amplitude = height * 0.22;

    double waveAt(double t) => math.sin(phase + t * math.pi * 2.2) * amplitude * t;

    var bandTop = 0.0;
    for (var i = 0; i < bands.length; i++) {
      final bandHeight = height * weights[i];
      final path = Path();

      // Top edge, left to right.
      for (var step = 0; step <= 12; step++) {
        final t = step / 12;
        final x = top.dx + width * t;
        final y = top.dy + bandTop + waveAt(t);
        if (step == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      // Bottom edge, right back to left.
      for (var step = 12; step >= 0; step--) {
        final t = step / 12;
        path.lineTo(
          top.dx + width * t,
          top.dy + bandTop + bandHeight + waveAt(t),
        );
      }
      path.close();

      canvas.drawPath(path, Paint()..color = bands[i].withValues(alpha: alpha));
      bandTop += bandHeight;
    }

    // Outline the whole flag so it keeps the app's chunky look.
    final outline = Path();
    for (var step = 0; step <= 12; step++) {
      final t = step / 12;
      final x = top.dx + width * t;
      final y = top.dy + waveAt(t);
      if (step == 0) {
        outline.moveTo(x, y);
      } else {
        outline.lineTo(x, y);
      }
    }
    for (var step = 12; step >= 0; step--) {
      final t = step / 12;
      outline.lineTo(top.dx + width * t, top.dy + height + waveAt(t));
    }
    outline.close();

    canvas.drawPath(
      outline,
      Paint()
        ..color = Palette.ink.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, width * 0.055)
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Real coastlines rather than the rectangles this used to use, so the
  /// continents are recognisable as themselves while the globe turns.
  bool _isLand(double lat, double lon) {
    for (final landmass in worldLandmasses) {
      if (_pointInPolygon(lat, lon, landmass)) return true;
    }
    // The taught countries are drawn in more detail than the continent they
    // sit in, so check them too — a tile can fall in Spain but outside the
    // coarse Europe outline.
    if (_pointInPolygon(lat, lon, spainOutline)) return true;
    if (_pointInPolygon(lat, lon, germanyOutline)) return true;
    return false;
  }

  /// Ray casting in lat/long space.
  bool _pointInPolygon(double lat, double lon, List<LatLng> polygon) {
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i];
      final b = polygon[j];
      final intersects = (a.lat > lat) != (b.lat > lat) &&
          lon <
              (b.lon - a.lon) * (lat - a.lat) / (b.lat - a.lat) + a.lon;
      if (intersects) inside = !inside;
    }
    return inside;
  }

  @override
  bool shouldRepaint(_GlobePainter old) => old.turns != turns;
}
