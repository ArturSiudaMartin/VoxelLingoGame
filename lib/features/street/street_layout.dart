import 'dart:math' as math;
import 'dart:ui';

import '../../art/voxel_props.dart';
import '../../data/models/world.dart';

/// Where everything stands on one city's street, in metres.
///
/// The street runs straight away from the camera along +z, with x across it
/// (negative is the left pavement) and y up. Built once per city: the screen
/// reads from it every frame, and the tests check it without drawing
/// anything.
class StreetLayout {
  StreetLayout._({
    required this.city,
    required this.stops,
    required this.buildings,
    required this.furniture,
    required this.length,
  });

  factory StreetLayout.forCity(CityDef city) {
    final random = math.Random(_stableSeed(city.id));
    final stops = <StreetStop>[];
    var previous = StreetSide.right;
    for (var i = 0; i < city.stations.length; i++) {
      final station = city.stations[i];
      final side = station.side ??
          (previous == StreetSide.left ? StreetSide.right : StreetSide.left);
      previous = side;
      stops.add(StreetStop(
        station: station,
        z: firstStop + i * stopSpacing,
        side: side,
      ));
    }
    final length = (stops.isEmpty ? firstStop : stops.last.z) + endRun;

    return StreetLayout._(
      city: city,
      stops: stops,
      buildings: _buildings(stops, length, random),
      furniture: _furniture(stops, length),
      length: length,
    );
  }

  final CityDef city;

  /// In walking order.
  final List<StreetStop> stops;

  /// The ordinary buildings lining both pavements, broken where a landmark
  /// stands.
  final List<StreetBuilding> buildings;

  /// Lamps and trees along the kerbs.
  final List<StreetFurniture> furniture;

  /// Where the walk ends.
  final double length;

  // --- Dimensions -----------------------------------------------------------

  /// Half the width of the walkway down the middle.
  static const double walkwayHalf = 3.4;

  /// Distance from the centre line to the building fronts.
  static const double frontage = 7.5;

  /// Where the people at each stop stand: on the pavement, nearer the
  /// walkway than the buildings so they're never lost against a wall.
  static const double personX = 4.3;

  /// Lamps and trees, along the building line where they frame the street
  /// without standing in the way of it.
  static const double furnitureX = 6.7;

  /// How far a landmark stands back from the building line.
  static const double landmarkSetback = 2.0;

  static const double personHeight = 1.75;
  static const double landmarkHeight = 15.0;
  static const double propHeight = 2.4;

  static const double firstStop = 22.0;
  static const double stopSpacing = 30.0;
  static const double endRun = 26.0;

  /// How close a stop has to be, ahead or just behind, for its person to
  /// notice you.
  static const double reachAhead = 7.0;
  static const double reachBehind = 2.5;

  /// Where to drop the learner on arrival: a little before the person they
  /// should talk to next, so coming back to a half-finished city doesn't
  /// mean walking past everyone already met.
  double arrivalZ(StationDef? next) {
    if (next == null) return 0;
    for (final stop in stops) {
      if (stop.station.id == next.id) {
        return math.max(0, stop.z - 14);
      }
    }
    return 0;
  }

  /// Where to stand to talk to [stop]: just short of them, so they're in
  /// view beside you rather than behind your back.
  static double standZ(StreetStop stop) => stop.z - 5.0;

  /// The person you're level with, if any. Nearest wins when two overlap.
  StreetStop? stopInReach(double z) {
    StreetStop? best;
    var bestDistance = double.infinity;
    for (final stop in stops) {
      final ahead = stop.z - z;
      if (ahead > reachAhead || ahead < -reachBehind) continue;
      if (ahead.abs() < bestDistance) {
        best = stop;
        bestDistance = ahead.abs();
      }
    }
    return best;
  }

  static List<StreetBuilding> _buildings(
    List<StreetStop> stops,
    double length,
    math.Random random,
  ) {
    final buildings = <StreetBuilding>[];
    for (final side in StreetSide.values) {
      // Gaps where a landmark stands, so the landmark sits in its own open
      // square instead of behind a wall.
      final gaps = [
        for (final stop in stops)
          if (stop.side == side && stop.landmarkArt != null) stop.plazaSpan,
      ];
      // Starts behind the camera so the first frame isn't an empty field.
      var z = -12.0;
      // Runs past the end so the far end of the street isn't open country.
      while (z < length + 60) {
        final width = 7.0 + random.nextDouble() * 7;
        var end = z + width;
        final gap = gaps.where((g) => g.$2 > z && g.$1 < end).firstOrNull;
        if (gap != null) {
          if (gap.$1 - z > 4) {
            end = gap.$1;
          } else {
            z = gap.$2;
            continue;
          }
        }
        buildings.add(StreetBuilding(
          side: side,
          near: z,
          far: end,
          height: 9 + random.nextDouble() * 11,
          // A small, random step back from the building line, so each
          // building shows its own corner and the row reads as separate
          // blocks.
          setback: random.nextBool() ? 0 : 0.7,
          tone: random.nextInt(4),
        ));
        z = end;
      }
    }
    return buildings;
  }

  static List<StreetFurniture> _furniture(List<StreetStop> stops, double length) {
    final furniture = <StreetFurniture>[];
    var lamp = true;
    for (var z = 6.0; z < length + 40; z += 11) {
      for (final side in StreetSide.values) {
        // Keep the kerb clear right where someone stands.
        final crowded = stops.any((s) => s.side == side && (s.z - z).abs() < 4);
        if (crowded) continue;
        furniture.add(StreetFurniture(
          sprite: lamp ? 'lamp' : 'tree',
          side: side,
          z: z,
          height: lamp ? 3.4 : 3.8,
        ));
      }
      lamp = !lamp;
    }
    return furniture;
  }

  /// String.hashCode isn't promised to be stable between runs, and the
  /// street should look the same every visit.
  static int _stableSeed(String id) {
    var seed = 17;
    for (final unit in id.codeUnits) {
      seed = (seed * 31 + unit) & 0x7fffffff;
    }
    return seed;
  }
}

/// One person at one point on the street.
class StreetStop {
  StreetStop({required this.station, required this.z, required this.side});

  final StationDef station;
  final double z;
  final StreetSide side;

  LandmarkDef? get landmark => station.landmark;

  /// Sign of x for this stop's side of the street.
  double get sign => side == StreetSide.left ? -1 : 1;

  /// The landmark's art, or null when it has none (or an unknown sprite).
  VoxelProp? get landmarkArt =>
      landmark == null ? null : voxelProp(landmark!.sprite);

  /// The small prop beside the person, when there's no landmark.
  VoxelProp? get propArt =>
      station.prop == null ? null : voxelProp(station.prop!);

  /// Landmark size in metres.
  Size get landmarkSize {
    final art = landmarkArt;
    if (art == null) return Size.zero;
    final height = StreetLayout.landmarkHeight * landmark!.scale;
    return Size(height * art.width / art.height, height);
  }

  /// Depth of the landmark: at the back of its square, beyond the person,
  /// so you see who's there before you reach the building behind them.
  double get landmarkZ => z + 4 + landmarkSize.width * 0.25;

  /// Centre of the landmark across the street. Mostly beyond the building
  /// line, but pulled in towards the walkway: centred wholly outside it, a
  /// wide landmark sat so far to the side that it slid off screen long
  /// before you reached it.
  double get landmarkX =>
      sign *
      (StreetLayout.frontage +
          StreetLayout.landmarkSetback +
          landmarkSize.width * 0.3);

  /// The open square in front of a landmark, near to far, where no ordinary
  /// building stands. It reaches further towards the camera the wider the
  /// landmark is: from down the street you look across the square at it,
  /// and a short square would leave a wide landmark hidden behind the
  /// buildings in front until you were right beside it.
  (double, double) get plazaSpan {
    final width = landmarkSize.width;
    return (landmarkZ - width * 0.9 - 4, landmarkZ + 4);
  }
}

/// An ordinary building: a wall facing the street from [near] to [far].
class StreetBuilding {
  const StreetBuilding({
    required this.side,
    required this.near,
    required this.far,
    required this.height,
    required this.setback,
    required this.tone,
  });

  final StreetSide side;
  final double near;
  final double far;
  final double height;
  final double setback;

  /// Which of the theme's facade colours to use.
  final int tone;

  double get x =>
      (side == StreetSide.left ? -1 : 1) * (StreetLayout.frontage + setback);
}

class StreetFurniture {
  const StreetFurniture({
    required this.sprite,
    required this.side,
    required this.z,
    required this.height,
  });

  final String sprite;
  final StreetSide side;
  final double z;
  final double height;

  double get x => (side == StreetSide.left ? -1 : 1) * StreetLayout.furnitureX;
}

/// Turns street metres into screen pixels for a camera at [cameraZ].
///
/// A plain pinhole camera at eye height, looking straight down the street:
/// the horizon is a fixed line, and anything twice as far away is drawn half
/// the size. That alone is what makes the flat voxel sprites read as
/// standing in a 3D street.
class StreetCamera {
  StreetCamera({
    required this.viewport,
    required this.cameraZ,
    this.ahead = playerAhead,
    this.eye = eyeHeight,
  });

  /// A camera looking through the player's own eyes rather than over their
  /// shoulder.
  factory StreetCamera.firstPerson({required Size viewport, required double playerZ}) =>
      StreetCamera(viewport: viewport, cameraZ: playerZ, ahead: 0, eye: 1.62);

  final Size viewport;
  final double cameraZ;

  /// How far in front of the camera the player stands.
  final double ahead;

  /// Camera height in metres.
  final double eye;

  bool get isFirstPerson => ahead == 0;

  static const double eyeHeight = 2.1;

  /// The player stands this far in front of the camera, so they're seen
  /// from just behind, like a third-person game.
  static const double playerAhead = 4.2;

  /// Anything nearer than this is behind or inside the camera and skipped.
  static const double nearClip = 0.8;

  double get playerZ => cameraZ + ahead;

  double get horizon => viewport.height * 0.36;

  double get focal => math.min(viewport.width * 0.78, viewport.height * 0.55);

  double get centreX => viewport.width / 2;

  bool visible(double z) => z - cameraZ > nearClip;

  /// Pixels per metre at depth [z].
  double scaleAt(double z) => focal / math.max(z - cameraZ, nearClip);

  Offset project(double x, double y, double z) {
    final depth = math.max(z - cameraZ, nearClip);
    final s = focal / depth;
    return Offset(centreX + x * s, horizon + (eye - y) * s);
  }
}
