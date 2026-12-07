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

  /// Southern Sweden, where all three cities are: Strömstad and the west
  /// coast to Stockholm's archipelago, down to Falsterbo. The country carries
  /// on north past the top edge, the way Spain's neighbours carry on past
  /// its borders.
  static const sweden = MapProjection(
    west: 10.2,
    east: 20.0,
    north: 61.0,
    south: 54.6,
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

/// Sweden: coastline and the Norwegian and Finnish land borders, traced
/// clockwise from Treriksröset (where Sweden, Norway and Finland meet).
///
/// The whole country is here so the globe and the edges of the map read
/// right, but the game map only frames the south, where the cities are —
/// see [MapProjection.sweden]. Gotland and Öland are left out, the way the
/// Balearics are for Spain: nothing in the course is set there.
const List<LatLng> swedenOutline = [
  (lat: 69.06, lon: 20.55), // Treriksröset
  (lat: 68.45, lon: 22.40), // Finnish border: Könkämä and Muonio rivers
  (lat: 68.00, lon: 23.20),
  (lat: 67.40, lon: 23.75),
  (lat: 66.80, lon: 23.90), // Torne river
  (lat: 66.20, lon: 23.70),
  (lat: 65.83, lon: 24.15), // Haparanda
  (lat: 65.58, lon: 22.15), // Luleå
  (lat: 65.32, lon: 21.50), // Piteå
  (lat: 64.75, lon: 21.25), // Skellefteå
  (lat: 63.80, lon: 20.30), // Umeå
  (lat: 63.27, lon: 18.75), // Örnsköldsvik
  (lat: 62.63, lon: 17.95), // Härnösand
  (lat: 62.39, lon: 17.35), // Sundsvall
  (lat: 61.73, lon: 17.15), // Hudiksvall
  (lat: 61.30, lon: 17.10), // Söderhamn
  (lat: 60.67, lon: 17.20), // Gävle
  (lat: 60.34, lon: 18.45), // Öregrund
  (lat: 59.72, lon: 19.07), // Kapellskär
  (lat: 59.30, lon: 18.90), // Stockholm archipelago
  (lat: 58.90, lon: 17.95), // Nynäshamn
  (lat: 58.67, lon: 17.10), // Oxelösund
  (lat: 58.20, lon: 16.75),
  (lat: 57.75, lon: 16.65), // Västervik
  (lat: 57.27, lon: 16.45), // Oskarshamn
  (lat: 56.66, lon: 16.36), // Kalmar
  (lat: 56.20, lon: 15.85),
  (lat: 56.16, lon: 15.59), // Karlskrona
  (lat: 56.05, lon: 14.70),
  (lat: 55.92, lon: 14.30), // Åhus
  (lat: 55.56, lon: 14.35), // Simrishamn
  (lat: 55.43, lon: 13.82), // Ystad
  (lat: 55.37, lon: 13.15), // Trelleborg
  (lat: 55.40, lon: 12.82), // Falsterbo
  (lat: 55.60, lon: 12.98), // Malmö
  (lat: 55.87, lon: 12.83), // Landskrona
  (lat: 56.05, lon: 12.69), // Helsingborg
  (lat: 56.30, lon: 12.45), // Kullen
  (lat: 56.25, lon: 12.85), // Ängelholm
  (lat: 56.43, lon: 12.85), // Båstad
  (lat: 56.67, lon: 12.85), // Halmstad
  (lat: 56.90, lon: 12.48), // Falkenberg
  (lat: 57.10, lon: 12.24), // Varberg
  (lat: 57.45, lon: 11.95), // Kungsbacka
  (lat: 57.70, lon: 11.80), // Gothenburg
  (lat: 57.88, lon: 11.58), // Marstrand
  (lat: 58.27, lon: 11.43), // Lysekil
  (lat: 58.36, lon: 11.22), // Smögen
  (lat: 58.94, lon: 11.17), // Strömstad
  (lat: 59.10, lon: 11.45), // Norwegian border
  (lat: 59.90, lon: 11.85),
  (lat: 60.60, lon: 12.60),
  (lat: 61.05, lon: 12.70),
  (lat: 61.70, lon: 12.30),
  (lat: 62.30, lon: 12.10),
  (lat: 63.00, lon: 12.10),
  (lat: 63.60, lon: 12.60),
  (lat: 64.10, lon: 13.90),
  (lat: 64.60, lon: 14.10),
  (lat: 65.10, lon: 14.35),
  (lat: 65.80, lon: 14.60),
  (lat: 66.15, lon: 15.40),
  (lat: 66.60, lon: 15.80),
  (lat: 67.05, lon: 16.40),
  (lat: 67.50, lon: 16.40),
  (lat: 68.00, lon: 17.90),
  (lat: 68.40, lon: 18.30),
  (lat: 68.55, lon: 19.95),
];

/// The landmarks drawn on the Sweden backdrop: the three cities the game
/// has, each with what it's known for.
const List<PlaceMark> swedenLandmarks = [
  PlaceMark(
    id: 'stockholm',
    name: 'Stockholm',
    position: (lat: 59.33, lon: 18.07),
    icon: 'crown', // the royal palace
  ),
  PlaceMark(
    id: 'goteborg',
    name: 'Göteborg',
    position: (lat: 57.71, lon: 11.97),
    icon: 'bun', // fika and cinnamon buns
  ),
  PlaceMark(
    id: 'goteborg_harbour',
    name: 'Göteborg',
    // Up the coast towards Marstrand, so the city's two themes don't sit on
    // top of each other.
    position: (lat: 58.25, lon: 12.20),
    icon: 'fish', // the fish market
  ),
  PlaceMark(
    id: 'malmo',
    name: 'Malmö',
    position: (lat: 55.60, lon: 13.00),
    icon: 'parasol', // Ribersborg beach
  ),
];

/// Playable Swedish cities, keyed by the ids in `content/sv/world.json`.
const Map<String, LatLng> swedenCityPositions = {
  'stockholm': (lat: 59.33, lon: 18.07),
  'goteborg': (lat: 57.71, lon: 11.97),
  'malmo': (lat: 55.60, lon: 13.00),
};

/// Everything needed to draw one country: how to frame it, its shape, its
/// backdrop landmarks and where its playable cities are.
///
/// Keyed by the `countryId` in each language's world.json, so a screen asks
/// for `CountryGeography.of(world.countryId)` and never names a country.
class CountryGeography {
  const CountryGeography({
    required this.id,
    required this.projection,
    required this.outline,
    required this.landmarks,
    required this.cities,
  });

  final String id;
  final MapProjection projection;
  final List<LatLng> outline;
  final List<PlaceMark> landmarks;
  final Map<String, LatLng> cities;

  static const spain = CountryGeography(
    id: 'spain',
    projection: MapProjection.spain,
    outline: spainOutline,
    landmarks: spainLandmarks,
    cities: playableCityPositions,
  );

  static const sweden = CountryGeography(
    id: 'sweden',
    projection: MapProjection.sweden,
    outline: swedenOutline,
    landmarks: swedenLandmarks,
    cities: swedenCityPositions,
  );

  static const all = [spain, sweden];

  /// The country's geography, or Spain's for a country not drawn yet.
  static CountryGeography of(String countryId) {
    final id = countryId.toLowerCase();
    for (final g in all) {
      if (g.id == id) return g;
    }
    return spain;
  }
}
