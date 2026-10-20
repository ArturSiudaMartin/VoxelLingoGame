/// Real-world coordinates for everything drawn on a map.
///
/// Positions used to be hand-tuned 0..1 fractions, which drifted out of step
/// with the country outline the moment either changed. Everything here is
/// stored as actual latitude/longitude and projected at draw time, so a city
/// lands where it really is and stays there.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

/// A point on the globe. Longitude east-positive, latitude north-positive.
typedef LatLng = ({double lat, double lon});

/// Equirectangular projection into 0..1 within a bounding box.
///
/// Good enough at country scale and trivially invertible — a conic projection
/// would be more correct for Spain but would buy nothing at this size.
class MapProjection {
  const MapProjection({
    required this.west,
    required this.east,
    required this.north,
    required this.south,
  });

  final double west;
  final double east;
  final double north;
  final double south;

  /// Mainland Spain. Bounds sit just outside the real extremes: Cabo Touriñán
  /// (-9.30), Cap de Creus (3.32), Estaca de Bares (43.79) and Tarifa (36.00).
  static const spain = MapProjection(
    west: -9.65,
    east: 3.65,
    north: 44.05,
    south: 35.75,
  );

  (double, double) project(LatLng point) {
    final x = (point.lon - west) / (east - west);
    final y = (north - point.lat) / (north - south);
    return (x, y);
  }

  /// Width-to-height ratio of the real ground this box covers.
  ///
  /// A degree of longitude is shorter than a degree of latitude everywhere but
  /// the equator, so without this correction Spain renders as a tall smear
  /// rather than the wide country it is.
  double get aspect {
    final meanLat = (north + south) / 2 * math.pi / 180.0;
    return ((east - west) * math.cos(meanLat)) / (north - south);
  }

  /// The largest correctly-proportioned rectangle that fits in [canvas],
  /// centred, leaving [margin] of the shorter side as breathing room.
  Rect fitInto(Size canvas, {double margin = 0.06}) {
    final availableWidth = canvas.width * (1 - margin * 2);
    final availableHeight = canvas.height * (1 - margin * 2);

    var width = availableWidth;
    var height = width / aspect;
    if (height > availableHeight) {
      height = availableHeight;
      width = height * aspect;
    }

    return Rect.fromLTWH(
      (canvas.width - width) / 2,
      (canvas.height - height) / 2,
      width,
      height,
    );
  }

  /// Projects straight into a fitted rectangle.
  Offset placeIn(Rect box, LatLng point) {
    final (fx, fy) = project(point);
    return Offset(box.left + box.width * fx, box.top + box.height * fy);
  }
}

/// Mainland Spain: coastline and the Portuguese/French land borders, traced
/// clockwise from Estaca de Bares (the northernmost point).
///
/// ~85 points at roughly quarter-degree resolution. Detailed enough that the
/// real landmarks are recognisable — the Galician rías, the Cantabrian coast,
/// the Pyrenees, Cap de Creus, the Ebro delta, Cabo de la Nao, Cabo de Gata,
/// the Strait of Gibraltar, and the Guadiana and Minho river borders — while
/// staying light enough to redraw every frame.
///
/// Islands (Balearics, Canaries) and the North African cities are omitted:
/// nothing in the MVP is set there.
const List<LatLng> spainOutline = [
  // --- North (Cantabrian) coast, west to east -------------------------------
  (lat: 43.79, lon: -7.69), // Estaca de Bares
  (lat: 43.71, lon: -7.45),
  (lat: 43.60, lon: -7.10), // Ribadeo
  (lat: 43.55, lon: -6.70),
  (lat: 43.58, lon: -6.20), // Cabo Busto
  (lat: 43.55, lon: -5.85), // Avilés
  (lat: 43.54, lon: -5.66), // Cabo de Peñas
  (lat: 43.49, lon: -5.40), // Gijón
  (lat: 43.42, lon: -4.90),
  (lat: 43.40, lon: -4.50), // San Vicente de la Barquera
  (lat: 43.44, lon: -4.05),
  (lat: 43.46, lon: -3.79), // Santander
  (lat: 43.44, lon: -3.45),
  (lat: 43.38, lon: -3.15), // Castro Urdiales
  (lat: 43.35, lon: -2.95), // Bilbao
  (lat: 43.44, lon: -2.75), // Cabo Machichaco
  (lat: 43.38, lon: -2.35),
  (lat: 43.32, lon: -2.00), // San Sebastián
  (lat: 43.37, lon: -1.79), // Hondarribia, French border

  // --- Pyrenees, running south-east -----------------------------------------
  (lat: 43.10, lon: -1.60),
  (lat: 43.03, lon: -1.30),
  (lat: 42.95, lon: -0.75),
  (lat: 42.80, lon: -0.55),
  (lat: 42.85, lon: -0.15),
  (lat: 42.70, lon: 0.30),
  (lat: 42.72, lon: 0.70),
  (lat: 42.60, lon: 1.10),
  (lat: 42.50, lon: 1.45), // Andorra, west side
  (lat: 42.45, lon: 1.75), // Andorra, east side
  (lat: 42.50, lon: 2.05),
  (lat: 42.42, lon: 2.55),
  (lat: 42.47, lon: 2.90),
  (lat: 42.32, lon: 3.32), // Cap de Creus

  // --- Mediterranean coast, north to south ----------------------------------
  (lat: 41.95, lon: 3.21), // Costa Brava
  (lat: 41.68, lon: 2.80), // Blanes
  (lat: 41.38, lon: 2.19), // Barcelona
  (lat: 41.20, lon: 1.72), // Vilanova
  (lat: 41.10, lon: 1.25), // Tarragona
  (lat: 40.72, lon: 0.87), // Ebro delta
  (lat: 40.50, lon: 0.52),
  (lat: 40.10, lon: 0.17), // Castellón
  (lat: 39.72, lon: -0.20),
  (lat: 39.46, lon: -0.33), // Valencia
  (lat: 39.05, lon: -0.20),
  (lat: 38.85, lon: 0.10),
  (lat: 38.73, lon: 0.23), // Cabo de la Nao
  (lat: 38.55, lon: -0.10),
  (lat: 38.35, lon: -0.48), // Alicante
  (lat: 37.98, lon: -0.68), // Torrevieja
  (lat: 37.65, lon: -0.70), // Cartagena
  (lat: 37.55, lon: -1.10),
  (lat: 37.35, lon: -1.60),
  (lat: 36.94, lon: -1.90), // Mojácar
  (lat: 36.72, lon: -2.19), // Cabo de Gata
  (lat: 36.83, lon: -2.46), // Almería
  (lat: 36.72, lon: -3.20), // Motril
  (lat: 36.68, lon: -3.80),
  (lat: 36.72, lon: -4.42), // Málaga
  (lat: 36.50, lon: -4.90), // Marbella
  (lat: 36.30, lon: -5.25), // Algeciras
  (lat: 36.00, lon: -5.61), // Tarifa, southernmost point

  // --- Atlantic (Gulf of Cádiz) coast, running north-west -------------------
  (lat: 36.18, lon: -5.95), // Barbate
  (lat: 36.53, lon: -6.29), // Cádiz
  (lat: 36.80, lon: -6.35), // Sanlúcar
  (lat: 37.10, lon: -6.80), // Huelva
  (lat: 37.18, lon: -7.40), // Guadiana mouth, Portuguese border

  // --- Portuguese border, running north -------------------------------------
  (lat: 37.55, lon: -7.45),
  (lat: 38.00, lon: -7.30),
  (lat: 38.20, lon: -7.05),
  (lat: 38.60, lon: -7.10),
  (lat: 39.10, lon: -7.25),
  (lat: 39.45, lon: -7.45),
  (lat: 39.68, lon: -7.35),
  (lat: 40.00, lon: -6.90),
  (lat: 40.25, lon: -6.85),
  (lat: 40.90, lon: -6.80),
  (lat: 41.05, lon: -6.55),
  (lat: 41.40, lon: -6.40),
  (lat: 41.70, lon: -6.55),
  (lat: 41.90, lon: -6.75),
  (lat: 41.85, lon: -7.20),
  (lat: 41.95, lon: -7.90),
  (lat: 41.87, lon: -8.20),
  (lat: 41.87, lon: -8.87), // Minho mouth

  // --- Galician (Atlantic) coast, running north -----------------------------
  (lat: 42.15, lon: -8.85), // Rías Baixas
  (lat: 42.30, lon: -8.85),
  (lat: 42.45, lon: -8.90),
  (lat: 42.60, lon: -8.95),
  (lat: 42.75, lon: -9.05),
  (lat: 42.91, lon: -9.29), // Cabo Fisterra
  (lat: 43.05, lon: -9.28), // Cabo Touriñán
  (lat: 43.20, lon: -8.95),
  (lat: 43.37, lon: -8.40), // A Coruña
  (lat: 43.55, lon: -8.30),
  (lat: 43.70, lon: -8.05),
  (lat: 43.77, lon: -7.87), // Cabo Ortegal
];

/// Very rough Germany outline, for the globe. Less detailed than Spain on
/// purpose — at globe scale it's a few pixels across.
const List<LatLng> germanyOutline = [
  (lat: 54.90, lon: 8.60), // Danish border
  (lat: 54.40, lon: 11.00),
  (lat: 54.10, lon: 13.80),
  (lat: 53.30, lon: 14.40), // Polish border
  (lat: 51.30, lon: 15.00),
  (lat: 50.90, lon: 14.80),
  (lat: 50.20, lon: 12.10),
  (lat: 48.80, lon: 13.80),
  (lat: 47.70, lon: 13.00), // Austrian border
  (lat: 47.50, lon: 10.20),
  (lat: 47.60, lon: 7.60), // Swiss border
  (lat: 49.00, lon: 6.40), // French border
  (lat: 50.00, lon: 6.10),
  (lat: 51.10, lon: 5.90), // Dutch border
  (lat: 52.40, lon: 7.00),
  (lat: 53.70, lon: 7.20), // North Sea
  (lat: 54.00, lon: 8.90),
];

/// Cities, with the theme each one stands for. `theme` drives which voxel icon
/// the country backdrop stamps next to it.
class PlaceMark {
  const PlaceMark({
    required this.id,
    required this.name,
    required this.position,
    required this.icon,
  });

  final String id;
  final String name;
  final LatLng position;

  /// Icon key from `voxel_icons.dart`.
  final String icon;
}

/// The landmarks drawn on the Spain backdrop.
///
/// Deliberately the same three cities the game actually has, so the backdrop
/// never advertises somewhere the learner can't go. Each carries the theme
/// that city is known for.
const List<PlaceMark> spainLandmarks = [
  PlaceMark(
    id: 'madrid',
    name: 'Madrid',
    position: (lat: 40.42, lon: -3.70),
    icon: 'football', // sport
  ),
  PlaceMark(
    id: 'barcelona',
    name: 'Barcelona',
    position: (lat: 41.39, lon: 2.17),
    icon: 'sagrada', // architecture
  ),
  PlaceMark(
    id: 'barcelona_beach',
    name: 'Barcelona',
    // Down the Costa Daurada from Barcelona. Nudged this far along so the
    // city's two themes don't collide as icons; still Barcelona's coast.
    position: (lat: 40.85, lon: 0.95),
    icon: 'parasol', // travel
  ),
  PlaceMark(
    id: 'valencia',
    name: 'Valencia',
    position: (lat: 39.47, lon: -0.38),
    icon: 'paella', // food
  ),
];

/// Coordinates for the playable cities, keyed by the ids used in world.json.
/// Kept here so the game map and the backdrop can't disagree.
const Map<String, LatLng> playableCityPositions = {
  'madrid': (lat: 40.42, lon: -3.70),
  'barcelona': (lat: 41.39, lon: 2.17),
  'valencia': (lat: 39.47, lon: -0.38),
};
