import 'geography.dart';

/// Country outlines as normalised 0..1 polygons, projected from real
/// latitude/longitude in `geography.dart`.
///
/// These used to be hand-drawn blobs. They're derived now so that a city
/// placed by its true coordinates always lands on the right bit of land.
List<(double, double)> _projected(
  List<LatLng> outline,
  MapProjection projection,
) {
  return [for (final point in outline) projection.project(point)];
}

final Map<String, List<(double, double)>> countryShapes = {
  'spain': _projected(spainOutline, MapProjection.spain),
};

List<(double, double)>? countryShape(String countryId) =>
    countryShapes[countryId.toLowerCase()];

/// Where a city sits on the country map, as a 0..1 fraction.
///
/// Falls back to whatever the content file said if we have no real
/// coordinates for that id, so adding a city to JSON never breaks the map.
(double, double)? projectedCity(String cityId) {
  final position = playableCityPositions[cityId];
  if (position == null) return null;
  return MapProjection.spain.project(position);
}
