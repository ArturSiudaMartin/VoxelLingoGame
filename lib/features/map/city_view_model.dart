import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../art/voxel_props.dart';
import '../../data/models/world.dart';

/// Geometry for one walkable city.
///
/// Converts the authored 0..1 layout into world pixels once, so the screen,
/// the mini-map and the collision checks all measure against the same numbers
/// instead of each recomputing them.
class CityGeometry {
  CityGeometry({required this.city, required this.worldSize});

  /// Builds a world sized off the viewport: tall enough to fill the screen,
  /// wide enough that there's somewhere to walk to, and no bigger. Scenery
  /// is sized in absolute world pixels (see [CityScale]), so a larger world
  /// is genuinely more ground between the same-sized buildings, not the same
  /// city blown up.
  factory CityGeometry.forViewport(CityDef city, Size viewport) {
    final height = math.max(viewport.height * 2.2, 1000.0);
    return CityGeometry(
      city: city,
      worldSize: Size(height * city.worldAspect, height),
    );
  }

  final CityDef city;
  final Size worldSize;

  Offset place(double x, double y) =>
      Offset(x * worldSize.width, y * worldSize.height);

  Offset stationPosition(StationDef station) => place(station.x, station.y);

  /// Scenery rectangles in world coordinates, biggest first so the ones behind
  /// are drawn first.
  ///
  /// Computed once: the screen asks for this every frame (to draw, and again
  /// inside every collision check), and rebuilding and re-sorting the list
  /// each time was a steady per-frame cost that showed up as judder while
  /// walking.
  late final List<PlacedProp> placedProps = _placeProps();

  List<PlacedProp> _placeProps() {
    final defs = <PropDef>[];
    final arts = <VoxelProp>[];
    final rects = <Rect>[];
    for (final prop in city.props) {
      final art = voxelProp(prop.sprite);
      if (art == null) continue;
      // Props are sized against the street grid, not the world: a building
      // is under a block deep, so it sits between the streets rather than
      // sprawling across several of them.
      final height = CityScale.propUnit * prop.scale;
      final width = height * (art.width / art.height);
      final anchor = place(prop.x, prop.y);
      defs.add(prop);
      arts.add(art);
      // Props are anchored at their base, which is what makes them sit on
      // the ground rather than float.
      rects.add(Rect.fromLTWH(anchor.dx - width / 2, anchor.dy - height, width, height));
    }

    final pinned = _snapLandmarks(defs, arts, rects);
    _settle(arts, rects, pinned);

    final placed = [
      for (var i = 0; i < defs.length; i++)
        PlacedProp(def: defs[i], art: arts[i], rect: rects[i]),
    ];
    placed.sort((a, b) => a.rect.bottom.compareTo(b.rect.bottom));
    return placed;
  }

  /// Puts every named landmark inside a block of the street fabric.
  ///
  /// The lanes between blocks are the roads the eye reads, so a building
  /// has to sit between them, not across one. Each landmark takes the
  /// nearest free block to where it was authored (or a pair of blocks if
  /// it's too big for one and the grid is square to the screen), shrunk
  /// until its base fits, and only if that leaves it clear of the named
  /// streets and the people. Returns which props were pinned this way.
  /// Set to log why each landmark landed where it did.
  static bool debugSnap = false;

  List<bool> _snapLandmarks(List<PropDef> defs, List<VoxelProp> arts, List<Rect> rects) {
    final pinned = List<bool>.filled(rects.length, false);
    void log(String message) {
      if (debugSnap) debugPrint(message);
    }
    final taken = <(int, int)>{};
    final streets = _streets;
    final people = [for (final station in city.stations) stationPosition(station)];
    final spans = blocks.rotated
        ? const [(1, 1)]
        : const [(1, 1), (2, 1), (1, 2), (2, 2)];
    const maxShift = CityScale.block * 1.6;
    // A rotated block is a diamond, which a wide base fits worse; accept a
    // smaller stadium there rather than one straddling the lanes.
    final minFit = blocks.rotated ? 0.45 : 0.55;
    const streetClearance = CityScale.street / 2 + 2;
    const personClearance = 30.0;

    // Biggest first, so a stadium gets the pair of blocks it needs before
    // a kiosk takes one of them.
    final order = [
      for (var i = 0; i < defs.length; i++)
        if (defs[i].label != null && arts[i].solid) i,
    ]..sort((a, b) => defs[b].scale.compareTo(defs[a].scale));

    for (final i in order) {
      final want = rects[i];
      log('${defs[i].label}: want ${want.width.round()}x${want.height.round()} at ${want.bottomCenter}');
      final anchor = Offset(want.center.dx, want.bottom);
      final baseShare = 1 - arts[i].solidTop;
      final baseAspect = want.width / (want.height * baseShare);
      final candidates = [
        for (final cell in blocks.cells)
          if ((cell.centre - anchor).distance <= maxShift) cell,
      ]..sort((a, b) =>
          (a.centre - anchor).distance.compareTo((b.centre - anchor).distance));

      Rect? best;
      var bestScore = double.negativeInfinity;
      List<(int, int)> bestCells = const [];
      for (final cell in candidates) {
        // Best way to use this block: the span that shrinks the landmark
        // least, with a single block preferred when it's close.
        Rect? cellBest;
        var cellFit = 0.0;
        var cellCells = const <(int, int)>[];
        for (final (sx, sy) in spans) {
          final cells = [
            for (var dj = 0; dj < sy; dj++)
              for (var di = 0; di < sx; di++) (cell.i + di, cell.j + dj),
          ];
          if (cells.any(taken.contains)) {
            log('  ${cell.i},${cell.j} x$sx,$sy taken');
            continue;
          }
          final found = [for (final c in cells) blocks.cellAt(c.$1, c.$2)];
          if (found.any((q) => q == null)) continue;
          final quads = found.cast<BlockCell>();
          final boxes = [for (final q in quads) q.innerFor(baseAspect)];
          var region = boxes.first;
          for (final box in boxes.skip(1)) {
            region = region.expandToInclude(box);
          }
          final fit = math.min(
            1.0,
            math.min(
              (region.width - 4) / want.width,
              (region.height - 4) / (want.height * baseShare),
            ),
          );
          if (fit < minFit || fit <= cellFit + 0.05) {
            log('  ${cell.i},${cell.j} x$sx,$sy fit ${fit.toStringAsFixed(2)} skipped (region $region)');
            continue;
          }
          final width = want.width * fit;
          final height = want.height * fit;
          final baseHeight = height * baseShare;
          // Streets are authored to run right up to their landmarks, so the
          // middle of the nearest block is often exactly where the street
          // is. Try the base against each side of the block too.
          for (final (ax, ay) in _anchors) {
            final base = Rect.fromLTWH(
              region.left + (region.width - width) * ax,
              region.top + (region.height - baseHeight) * ay,
              width,
              baseHeight,
            );
            final clear = streets.every((s) =>
                    _pushClear(base, s.$1, s.$2, streetClearance) == Offset.zero) &&
                people.every((p) => _pushClear(base, p, p, personClearance) == Offset.zero);
            if (!clear) {
              log('  ${cell.i},${cell.j} x$sx,$sy at $ax,$ay blocked by street/person');
              continue;
            }
            // On the blocks, not in the lane between them: a span is for
            // a landmark too big for one block, not a way to straddle two.
            if (_onBlockShare(base, boxes) < 0.6) {
              log('  ${cell.i},${cell.j} x$sx,$sy at $ax,$ay in the lane');
              continue;
            }
            final rect = Rect.fromLTWH(base.left, base.bottom - height, width, height);
            final crowded =
                order.any((k) => pinned[k] && _overlapShare(rect, rects[k]) >= 0.15);
            if (crowded) {
              log('  ${cell.i},${cell.j} x$sx,$sy at $ax,$ay crowded');
              continue;
            }
            cellBest = rect;
            cellFit = fit;
            cellCells = [
              for (var k = 0; k < quads.length; k++)
                if (base.overlaps(boxes[k])) (quads[k].i, quads[k].j),
            ];
            break;
          }
        }
        if (cellBest == null) continue;
        // Nearer beats bigger, mildly: a landmark a block over at full size
        // is better than one on its own square at half size, but not at a
        // quarter of it.
        final distance = (cell.centre - anchor).distance / maxShift;
        final score = cellFit - 0.3 * distance;
        if (score > bestScore) {
          best = cellBest;
          bestScore = score;
          bestCells = cellCells;
        }
        if (cellFit >= 0.85) break;
      }

      if (best == null) {
        log('  -> nowhere to put it');
        continue;
      }
      log('  -> $bestCells fit score ${bestScore.toStringAsFixed(2)} rect $best');
      rects[i] = best;
      pinned[i] = true;
      taken.addAll(bestCells);
    }
    return pinned;
  }

  /// How much of [base] lies on the blocks' inner [boxes] rather than in
  /// the lanes between them.
  static double _onBlockShare(Rect base, List<Rect> boxes) {
    var covered = 0.0;
    for (final box in boxes) {
      final overlap = base.intersect(box.inflate(3));
      if (overlap.width > 0 && overlap.height > 0) {
        covered += overlap.width * overlap.height;
      }
    }
    return covered / (base.width * base.height);
  }

  /// Where within a block a base may sit: the middle first, then the
  /// sides, then the corners.
  static const List<(double, double)> _anchors = [
    (0.5, 0.5),
    (0.5, 1), (0.5, 0), (0, 0.5), (1, 0.5),
    (0, 1), (1, 1), (0, 0), (1, 0),
  ];

  static double _overlapShare(Rect a, Rect b) {
    final overlap = a.intersect(b);
    if (overlap.width <= 0 || overlap.height <= 0) return 0;
    final smaller = math.min(a.width * a.height, b.width * b.height);
    return overlap.width * overlap.height / smaller;
  }

  late final List<(Offset, Offset)> _streets = [
    for (final line in city.paths)
      for (var i = 1; i < line.points.length; i++)
        (
          place(line.points[i - 1].$1, line.points[i - 1].$2),
          place(line.points[i].$1, line.points[i].$2),
        ),
  ];

  /// The block fabric this city's ground is drawn with, shared with the
  /// painter so buildings are placed between the very lanes that get drawn.
  late final BlockGrid blocks = BlockGrid(
    worldSize: worldSize,
    angleDegrees: city.blockAngle,
    jitter: city.blockJitter,
  );

  /// Nudges the scenery into the gaps: off the named streets, out from
  /// under each other, and away from where the people stand.
  ///
  /// The layouts are authored by eye against a tourist map, and at that
  /// precision a building lands half across a street more often than not.
  /// Rather than demand pixel-perfect JSON, each solid prop is pushed the
  /// shortest way clear, a little at a time, until nothing overlaps or it
  /// has moved as far as a landmark can go and still be where the map says
  /// it is.
  void _settle(List<VoxelProp> arts, List<Rect> rects, List<bool> pinned) {
    final origins = List<Rect>.from(rects);
    final labelled = [for (final prop in city.props) if (voxelProp(prop.sprite) != null) prop.label != null];
    final streets = _streets;
    final people = [for (final station in city.stations) stationPosition(station)];
    const streetClearance = CityScale.street / 2 + 4;
    const personClearance = 34.0;
    const maxShift = CityScale.block * 0.9;

    for (var round = 0; round < 12; round++) {
      var moved = false;
      for (var i = 0; i < rects.length; i++) {
        if (!arts[i].solid || pinned[i]) continue;
        // The base of the building is what has to sit between the streets;
        // its upper storeys may rise in front of whatever is behind.
        final base = _base(rects[i], arts[i]);
        var push = Offset.zero;
        for (final (a, b) in streets) {
          push += _pushClear(base, a, b, streetClearance);
        }
        for (final at in people) {
          push += _pushClear(base, at, at, personClearance);
        }
        for (var j = 0; j < rects.length; j++) {
          if (j == i || !arts[j].solid) continue;
          // Two named landmarks keep their whole silhouettes apart, so
          // each can be recognised; anything else only needs its base
          // clear, and may stand in front of a taller neighbour.
          final whole = labelled[i] && labelled[j];
          push += _separate(
                whole ? rects[i] : base,
                whole ? rects[j] : _base(rects[j], arts[j]),
              ) /
              2;
        }
        if (push.distance < 0.5) continue;

        var next = rects[i].shift(push);
        // Never far from the authored spot: a landmark that wanders off its
        // square stops being that landmark.
        final drift = next.center - origins[i].center;
        if (drift.distance > maxShift) {
          next = origins[i].shift(drift / drift.distance * maxShift);
        }
        next = next.shift(Offset(
          next.left < 0
              ? -next.left
              : (next.right > worldSize.width ? worldSize.width - next.right : 0),
          next.bottom > worldSize.height ? worldSize.height - next.bottom : 0,
        ));
        if ((next.center - rects[i].center).distance < 0.5) continue;
        rects[i] = next;
        moved = true;
      }
      if (!moved) break;
    }
  }

  static Rect _base(Rect rect, VoxelProp art) => Rect.fromLTRB(
        rect.left,
        rect.top + rect.height * art.solidTop,
        rect.right,
        rect.bottom,
      );

  /// How far to move [rect] so it clears a thick line from [a] to [b]
  /// (a point, when they coincide). Zero when already clear.
  static Offset _pushClear(Rect rect, Offset a, Offset b, double clearance) {
    final segment = b - a;
    final length = segment.distance;
    final centre = rect.center;
    final t = length == 0
        ? 0.0
        : (((centre - a).dx * segment.dx + (centre - a).dy * segment.dy) /
                (length * length))
            .clamp(0.0, 1.0);
    final closest = a + segment * t;
    var away = centre - closest;
    if (away.distance < 0.01) {
      // Dead centre on the line: leave sideways.
      away = length == 0
          ? const Offset(0, 1)
          : Offset(-segment.dy, segment.dx) / length;
    }
    final direction = away / away.distance;
    final extent =
        direction.dx.abs() * rect.width / 2 + direction.dy.abs() * rect.height / 2;
    final overlap = clearance + extent - (centre - closest).distance;
    return overlap > 0 ? direction * overlap : Offset.zero;
  }

  /// How far to move [a] so it no longer overlaps [b], along whichever axis
  /// is the shorter way out.
  static Offset _separate(Rect a, Rect b) {
    final overlap = a.intersect(b);
    if (overlap.width <= 0 || overlap.height <= 0) return Offset.zero;
    if (overlap.width < overlap.height) {
      return Offset(a.center.dx < b.center.dx ? -overlap.width : overlap.width, 0);
    }
    return Offset(0, a.center.dy < b.center.dy ? -overlap.height : overlap.height);
  }

  /// The parts of props the player can't walk through.
  late final List<Rect> obstacles = [
    for (final prop in placedProps)
      if (prop.art.solid) prop.footprint,
  ];

  /// Keeps the player inside the world and out of the scenery.
  ///
  /// Axes are resolved separately so that walking into a wall at an angle
  /// slides along it instead of sticking — the difference between a world that
  /// feels navigable and one that feels like it's fighting you.
  Offset resolveMove(Offset from, Offset step, {double radius = 16}) {
    var position = from;

    Offset clampToWorld(Offset p) => Offset(
          p.dx.clamp(radius, worldSize.width - radius),
          p.dy.clamp(radius, worldSize.height - radius),
        );

    final blockers = obstacles;

    bool blocked(Offset p) {
      final body = Rect.fromCenter(
        center: p,
        width: radius * 1.6,
        height: radius * 1.1,
      );
      for (final rect in blockers) {
        if (rect.overlaps(body)) return true;
      }
      return false;
    }

    final horizontal = clampToWorld(Offset(position.dx + step.dx, position.dy));
    if (!blocked(horizontal)) position = horizontal;

    final vertical = clampToWorld(Offset(position.dx, position.dy + step.dy));
    if (!blocked(vertical)) position = vertical;

    return position;
  }

  /// Top-left of the camera for a player at [player], clamped so the view
  /// never runs off the edge of the world.
  Offset cameraFor(Offset player, Size viewport) {
    final maxX = math.max(0.0, worldSize.width - viewport.width);
    final maxY = math.max(0.0, worldSize.height - viewport.height);
    return Offset(
      (player.dx - viewport.width / 2).clamp(0.0, maxX),
      (player.dy - viewport.height / 2).clamp(0.0, maxY),
    );
  }

  /// Where the player starts: the arrival point, which is the train station if
  /// the city has one, otherwise the bottom middle.
  Offset get spawn {
    for (final station in city.stations) {
      if (station.prop == 'train_station') {
        final at = stationPosition(station);
        return Offset(
          at.dx,
          math.min(at.dy + CityScale.spawnBelowStation, worldSize.height - 40),
        );
      }
    }
    return Offset(worldSize.width / 2, worldSize.height * 0.86);
  }
}

/// The one ruler every part of a city is measured with, in world pixels.
///
/// Streets, blocks, buildings and people are all sized from here, so they
/// stay in proportion to each other: a building fills a block, a street is
/// a fraction of one, and a person is smaller than a doorway. The openable
/// map draws the same geometry scaled down, so it inherits the proportions.
abstract final class CityScale {
  /// One city block, edge to edge. About three fit across a phone, which is
  /// enough to see the street pattern rather than one wall of building.
  static const double block = 120;

  /// The lane between two blocks.
  static const double lane = 14;

  /// Full width of a named street, kerb to kerb: under a third of a block,
  /// as on the reference maps.
  static const double street = 36;

  /// Height of a prop at `scale: 1.0`. Under a block deep, so a plain
  /// building sits inside its block with street to spare, and even a
  /// stadium at 1.3 stays about a block.
  static const double propUnit = 96;

  /// How tall the player and every NPC stand: a little under a building,
  /// the way the reference maps draw their oversized figures.
  static const double character = 72;

  /// The player arrives this far in front of the station they spawn at: a
  /// few steps' walk up to the person waiting there, not on top of them.
  static const double spawnBelowStation = 270;
}

/// The grid of city blocks a city's ground is drawn as.
///
/// Corners are nudged by a deterministic amount so the lanes wander like an
/// old town's streets, and the whole grid can be rotated for cities laid
/// out on an angle. Both the ground painter and the building placement
/// read the same corners, which is what keeps buildings between the lanes.
class BlockGrid {
  BlockGrid({
    required this.worldSize,
    required this.angleDegrees,
    required this.jitter,
  });

  final Size worldSize;
  final double angleDegrees;
  final double jitter;

  static const double pitch = CityScale.block + CityScale.lane;

  bool get rotated => angleDegrees % 90 != 0;

  /// Half the extent of the grid in local units: the diagonal, so a
  /// rotated grid still covers every corner of the world.
  double get reach => (worldSize.longestSide * 0.75).ceilToDouble();

  int get count => (reach * 2 / pitch).ceil();

  double get _jitterPixels => jitter.clamp(0.0, 1.0) * CityScale.block * 0.28;

  /// Corner (i, j) in the grid's own frame, centred on the world's centre
  /// and not yet rotated.
  Offset localCorner(int i, int j) {
    final base = Offset(-reach + i * pitch, -reach + j * pitch);
    final wobble = _jitterPixels;
    if (wobble == 0) return base;
    return base + Offset(_noise(i, j, 0) * wobble, _noise(i, j, 1) * wobble);
  }

  Offset toWorld(Offset local) {
    final radians = angleDegrees * math.pi / 180;
    final c = math.cos(radians), s = math.sin(radians);
    final centre = Offset(worldSize.width / 2, worldSize.height / 2);
    return centre + Offset(local.dx * c - local.dy * s, local.dx * s + local.dy * c);
  }

  /// Every block whose centre lands inside the world.
  late final List<BlockCell> cells = _buildCells();

  late final Map<(int, int), BlockCell> _byIndex = {
    for (final cell in cells) (cell.i, cell.j): cell,
  };

  BlockCell? cellAt(int i, int j) => _byIndex[(i, j)];

  List<BlockCell> _buildCells() {
    final world = Offset.zero & worldSize;
    final out = <BlockCell>[];
    for (var j = 0; j < count; j++) {
      for (var i = 0; i < count; i++) {
        final corners = [
          toWorld(localCorner(i, j)),
          toWorld(localCorner(i + 1, j)),
          toWorld(localCorner(i + 1, j + 1)),
          toWorld(localCorner(i, j + 1)),
        ];
        final cell = BlockCell(i: i, j: j, corners: corners);
        if (world.contains(cell.centre)) out.add(cell);
      }
    }
    return out;
  }

  /// Deterministic -1..1 noise per grid corner, so the crooked streets are
  /// the same every time the city is drawn.
  static double _noise(int i, int j, int salt) {
    var h = (i * 73856093) ^ (j * 19349663) ^ (salt * 83492791);
    h = (h ^ (h >> 13)) * 1274126177;
    h = h ^ (h >> 16);
    return ((h & 0xFFFF) / 0xFFFF) * 2 - 1;
  }
}

/// One city block: a quad in world space, with the biggest screen-aligned
/// rectangle that fits inside it once the lane is kept clear.
class BlockCell {
  BlockCell({required this.i, required this.j, required this.corners});

  final int i;
  final int j;
  final List<Offset> corners;

  late final Offset centre = corners.reduce((a, b) => a + b) / corners.length.toDouble();

  static const double _inset = CityScale.lane / 2 + 3;

  /// Where a building's base may go: inside the block, off the lane.
  late final Rect inner = _inscribe(_inset);

  /// The biggest box of the given width:height [aspect] that fits inside
  /// the block. On a rotated grid a block is a diamond, and a wide, shallow
  /// base fits it far better than the square [inner] would suggest.
  Rect innerFor(double aspect) =>
      _byAspect[aspect] ??= _inscribe(_inset, aspect: aspect);

  final Map<double, Rect> _byAspect = {};

  Rect _inscribe(double inset, {double? aspect}) {
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final c in corners) {
      left = math.min(left, c.dx);
      right = math.max(right, c.dx);
      top = math.min(top, c.dy);
      bottom = math.max(bottom, c.dy);
    }
    var width = right - left, height = bottom - top;
    if (aspect != null) {
      // Start from a box of the wanted shape that contains the block.
      width = math.max(width, height * aspect);
      height = width / aspect;
    }
    // Shrink a screen-aligned box about the centre until its corners, pushed
    // out by the lane inset, all lie inside the quad. Good enough for a
    // nudged square or a rotated one; a block is never a stranger shape.
    for (var f = 1.0; f > 0.05; f -= 0.01) {
      final rect = Rect.fromCenter(center: centre, width: width * f, height: height * f);
      final grown = rect.inflate(inset);
      final ok = [grown.topLeft, grown.topRight, grown.bottomRight, grown.bottomLeft]
          .every(_contains);
      if (ok) return rect;
    }
    return Rect.fromCenter(center: centre, width: width * 0.05, height: height * 0.05);
  }

  bool _contains(Offset p) {
    var sign = 0.0;
    for (var k = 0; k < corners.length; k++) {
      final a = corners[k], b = corners[(k + 1) % corners.length];
      final cross = (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);
      if (cross == 0) continue;
      if (sign == 0) {
        sign = cross.sign;
      } else if (cross.sign != sign) {
        return false;
      }
    }
    return true;
  }
}

/// A prop with its world rectangle worked out.
class PlacedProp {
  const PlacedProp({required this.def, required this.art, required this.rect});

  final PropDef def;
  final VoxelProp art;
  final Rect rect;

  /// The solid base. A building blocks at its footprint, not its full height,
  /// so the player can walk in front of an upper storey.
  Rect get footprint => Rect.fromLTRB(
        rect.left + rect.width * 0.08,
        rect.top + rect.height * art.solidTop,
        rect.right - rect.width * 0.08,
        rect.bottom,
      );
}
