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
  for (final g in CountryGeography.all)
    g.id: _projected(g.outline, g.projection),
};

List<(double, double)>? countryShape(String countryId) =>
    countryShapes[countryId.toLowerCase()];

/// Where a city sits on its country's map, as a 0..1 fraction.
///
/// Null if we have no real coordinates for that id; callers fall back to the
/// content file's own fraction, so adding a city to JSON never breaks the map.
(double, double)? projectedCity(String cityId, {String countryId = 'spain'}) {
  final geography = CountryGeography.of(countryId);
  final position = geography.cities[cityId];
  if (position == null) return null;
  return geography.projection.project(position);
}
