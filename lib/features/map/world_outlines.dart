/// Simplified world coastlines for the globe, in real latitude/longitude.
///
/// These replace the handful of rectangles the globe used to draw, which made
/// every continent a slab. Each outline is 20–50 points — enough that the
/// shapes are recognisable as themselves while turning (the Horn of Africa,
/// the Indian subcontinent, the Gulf of Mexico, the tapering Southern Cone),
/// without carrying an atlas around.
///
/// Longitudes are east-positive. Shapes that would cross the antimeridian are
/// split into separate pieces so the point-in-polygon test stays simple.
library;

import 'geography.dart';

/// Africa, including the Horn and the Gulf of Guinea.
const List<LatLng> africa = [
  (lat: 37.3, lon: 9.8), // Tunisia
  (lat: 32.5, lon: 22.0), // Gulf of Sidra
  (lat: 31.5, lon: 25.2),
  (lat: 31.2, lon: 32.3), // Nile delta
  (lat: 27.0, lon: 34.5), // Red Sea, west shore
  (lat: 22.0, lon: 36.8),
  (lat: 15.5, lon: 39.5),
  (lat: 12.0, lon: 43.4), // Bab-el-Mandeb
  (lat: 11.5, lon: 51.4), // Cape Guardafui
  (lat: 2.0, lon: 45.9), // Somali coast
  (lat: -4.7, lon: 39.2), // Mombasa
  (lat: -10.0, lon: 40.6),
  (lat: -18.0, lon: 36.0), // Mozambique
  (lat: -25.5, lon: 33.0),
  (lat: -34.0, lon: 25.5), // Port Elizabeth
  (lat: -34.8, lon: 19.9), // Cape Agulhas
  (lat: -29.0, lon: 16.5), // Namibia
  (lat: -22.0, lon: 14.2),
  (lat: -12.0, lon: 13.4), // Angola
  (lat: -5.9, lon: 12.2), // Congo mouth
  (lat: 0.5, lon: 9.3), // Gabon
  (lat: 4.5, lon: 8.5), // Niger delta
  (lat: 6.4, lon: 3.4), // Lagos
  (lat: 5.0, lon: -1.0), // Gulf of Guinea
  (lat: 4.8, lon: -7.5), // Ivory Coast
  (lat: 9.0, lon: -13.7), // Guinea
  (lat: 14.7, lon: -17.5), // Dakar
  (lat: 20.8, lon: -17.0), // Western Sahara
  (lat: 27.7, lon: -13.2),
  (lat: 33.3, lon: -8.5), // Casablanca
  (lat: 35.8, lon: -5.9), // Tangier
  (lat: 36.9, lon: 0.5), // Algerian coast
];

/// Europe, from Iberia round to the Baltic. Deliberately coarse inland —
/// Spain and Germany carry their own detailed outlines on top.
const List<LatLng> europe = [
  (lat: 36.0, lon: -5.6), // Gibraltar
  (lat: 38.7, lon: -9.5), // Lisbon
  (lat: 43.8, lon: -8.2), // Galicia
  (lat: 48.6, lon: -4.8), // Brittany
  (lat: 51.1, lon: 1.6), // Dover
  (lat: 53.5, lon: 4.9), // Netherlands
  (lat: 55.5, lon: 8.2), // Jutland
  (lat: 57.7, lon: 11.0), // Gothenburg
  (lat: 59.9, lon: 10.7), // Oslo
  (lat: 63.5, lon: 10.4), // Trondheim
  (lat: 66.0, lon: 24.0), // Gulf of Bothnia
  (lat: 60.0, lon: 30.3), // St Petersburg
  (lat: 55.0, lon: 38.0),
  (lat: 47.0, lon: 39.7), // Sea of Azov
  (lat: 44.6, lon: 33.5), // Crimea
  (lat: 41.0, lon: 29.0), // Bosphorus
  (lat: 37.0, lon: 27.0), // Aegean
  (lat: 38.0, lon: 15.6), // Italy, toe
  (lat: 44.4, lon: 12.3), // Adriatic
  (lat: 43.5, lon: 7.2), // Riviera
  (lat: 41.4, lon: 2.2), // Barcelona
  (lat: 37.0, lon: -1.9), // Almeria
];

/// Asia: the bulk of the landmass, Arabia through to the Pacific coast.
const List<LatLng> asia = [
  (lat: 41.0, lon: 29.0), // Bosphorus
  (lat: 36.6, lon: 36.2), // Levant
  (lat: 31.3, lon: 34.4),
  (lat: 29.5, lon: 34.9), // Gulf of Aqaba
  (lat: 21.5, lon: 39.2), // Jeddah
  (lat: 12.8, lon: 43.0), // Aden
  (lat: 17.0, lon: 54.0), // Oman
  (lat: 25.3, lon: 56.4), // Strait of Hormuz
  (lat: 29.5, lon: 48.5), // Kuwait
  (lat: 25.0, lon: 62.3), // Makran
  (lat: 22.5, lon: 70.0), // Gujarat
  (lat: 15.5, lon: 73.8), // Goa
  (lat: 8.1, lon: 77.5), // Kanyakumari
  (lat: 16.0, lon: 81.5), // Andhra coast
  (lat: 21.6, lon: 88.1), // Bengal delta
  (lat: 16.0, lon: 94.5), // Myanmar
  (lat: 8.0, lon: 98.5), // Malay peninsula
  (lat: 1.3, lon: 103.9), // Singapore
  (lat: 10.8, lon: 106.7), // Mekong delta
  (lat: 21.5, lon: 108.0), // Gulf of Tonkin
  (lat: 30.0, lon: 122.0), // Shanghai
  (lat: 39.0, lon: 121.8), // Bohai
  (lat: 39.0, lon: 127.5), // Korea
  (lat: 43.0, lon: 131.9), // Vladivostok
  (lat: 53.0, lon: 141.0), // Sakhalin coast
  (lat: 62.0, lon: 163.0), // Kamchatka
  (lat: 66.0, lon: 179.0), // Chukotka
  (lat: 73.0, lon: 140.0), // Arctic coast
  (lat: 76.0, lon: 100.0),
  (lat: 73.0, lon: 70.0),
  (lat: 68.0, lon: 45.0),
  (lat: 66.0, lon: 33.0), // White Sea
  (lat: 60.0, lon: 30.3),
  (lat: 47.0, lon: 39.7),
  (lat: 41.0, lon: 41.5), // Black Sea, east
];

/// India, drawn on top of Asia so the subcontinent reads as a peninsula
/// rather than being swallowed by the coarse outline.
const List<LatLng> indiaSubcontinent = [
  (lat: 23.7, lon: 68.0),
  (lat: 20.0, lon: 72.8),
  (lat: 15.5, lon: 73.8),
  (lat: 8.1, lon: 77.5),
  (lat: 13.1, lon: 80.3),
  (lat: 19.0, lon: 85.0),
  (lat: 22.5, lon: 88.3),
  (lat: 27.0, lon: 88.0),
  (lat: 30.0, lon: 78.0),
  (lat: 32.0, lon: 75.0),
  (lat: 28.0, lon: 70.0),
];

/// North America, Alaska round to Newfoundland and down the Gulf.
const List<LatLng> northAmerica = [
  (lat: 71.0, lon: -156.5), // Point Barrow
  (lat: 66.0, lon: -164.0),
  (lat: 58.5, lon: -157.0), // Bristol Bay
  (lat: 59.5, lon: -139.0), // Gulf of Alaska
  (lat: 54.0, lon: -130.5),
  (lat: 48.4, lon: -124.7), // Juan de Fuca
  (lat: 40.4, lon: -124.4), // Cape Mendocino
  (lat: 34.0, lon: -120.5),
  (lat: 32.5, lon: -117.1), // San Diego
  (lat: 23.0, lon: -110.0), // Baja tip
  (lat: 27.9, lon: -111.0), // Gulf of California
  (lat: 20.6, lon: -105.3),
  (lat: 16.0, lon: -95.0), // Tehuantepec
  (lat: 15.0, lon: -87.0), // Honduras
  (lat: 21.4, lon: -87.0), // Yucatan
  (lat: 19.0, lon: -96.0), // Veracruz
  (lat: 26.0, lon: -97.2), // Rio Grande
  (lat: 29.7, lon: -93.9),
  (lat: 30.4, lon: -88.0),
  (lat: 25.2, lon: -81.0), // Florida Keys
  (lat: 30.4, lon: -81.4), // Jacksonville
  (lat: 35.2, lon: -75.5), // Cape Hatteras
  (lat: 40.5, lon: -74.0), // New York
  (lat: 44.0, lon: -68.0), // Maine
  (lat: 47.5, lon: -59.0), // Newfoundland
  (lat: 55.0, lon: -60.0), // Labrador
  (lat: 60.0, lon: -64.5),
  (lat: 63.0, lon: -77.0), // Hudson Bay, east
  (lat: 58.0, lon: -94.0), // Hudson Bay, west
  (lat: 68.0, lon: -110.0),
  (lat: 69.5, lon: -141.0), // Beaufort Sea
];

/// South America, with the Amazon mouth and the tapering Southern Cone.
const List<LatLng> southAmerica = [
  (lat: 12.5, lon: -72.0), // Guajira
  (lat: 10.6, lon: -61.9), // Trinidad coast
  (lat: 5.0, lon: -52.3), // French Guiana
  (lat: 0.0, lon: -50.0), // Amazon mouth
  (lat: -5.0, lon: -35.5), // Natal
  (lat: -13.0, lon: -38.5), // Salvador
  (lat: -23.0, lon: -43.2), // Rio
  (lat: -32.0, lon: -52.1), // Rio Grande do Sul
  (lat: -38.0, lon: -57.5), // Mar del Plata
  (lat: -43.0, lon: -65.0), // Patagonia
  (lat: -50.0, lon: -68.5),
  (lat: -55.0, lon: -66.5), // Cape Horn
  (lat: -53.0, lon: -74.5),
  (lat: -45.0, lon: -75.0),
  (lat: -37.0, lon: -73.5), // Concepcion
  (lat: -23.5, lon: -70.4), // Antofagasta
  (lat: -18.0, lon: -70.3),
  (lat: -12.0, lon: -77.0), // Lima
  (lat: -5.0, lon: -81.2), // Punta Parinas
  (lat: 1.5, lon: -79.0), // Ecuador
  (lat: 8.0, lon: -77.5), // Darien
];

/// Australia.
const List<LatLng> australia = [
  (lat: -11.0, lon: 142.5), // Cape York
  (lat: -19.0, lon: 146.8), // Townsville
  (lat: -27.5, lon: 153.4), // Brisbane
  (lat: -37.8, lon: 150.0), // Sydney to Victoria
  (lat: -38.8, lon: 143.5), // Cape Otway
  (lat: -35.0, lon: 136.8), // Spencer Gulf
  (lat: -32.0, lon: 133.0), // Great Australian Bight
  (lat: -34.4, lon: 115.1), // Cape Leeuwin
  (lat: -28.0, lon: 113.7), // Shark Bay
  (lat: -20.3, lon: 118.6), // Pilbara
  (lat: -14.5, lon: 128.5), // Kimberley
  (lat: -12.4, lon: 130.8), // Darwin
  (lat: -12.0, lon: 136.8), // Arnhem Land
  (lat: -16.0, lon: 139.5), // Gulf of Carpentaria
];

/// Greenland, the ice sheet edge.
const List<LatLng> greenland = [
  (lat: 83.5, lon: -35.0),
  (lat: 81.0, lon: -18.0),
  (lat: 75.0, lon: -18.0),
  (lat: 70.0, lon: -22.0),
  (lat: 65.0, lon: -38.0),
  (lat: 60.0, lon: -44.0),
  (lat: 64.0, lon: -51.0),
  (lat: 70.0, lon: -54.0),
  (lat: 76.0, lon: -60.0),
  (lat: 80.0, lon: -63.0),
  (lat: 82.5, lon: -50.0),
];

/// The British Isles, one blob — at globe scale the Irish Sea is sub-pixel.
const List<LatLng> britishIsles = [
  (lat: 58.6, lon: -3.0),
  (lat: 57.5, lon: -1.8),
  (lat: 54.6, lon: -1.0),
  (lat: 52.8, lon: 1.7),
  (lat: 51.4, lon: 1.4),
  (lat: 50.1, lon: -3.5),
  (lat: 50.1, lon: -5.7),
  (lat: 51.6, lon: -5.3),
  (lat: 52.1, lon: -10.4), // Ireland, west
  (lat: 55.3, lon: -10.0),
  (lat: 56.5, lon: -6.2),
  (lat: 58.5, lon: -5.5),
];

/// Antarctica, as a band along the bottom rather than a real outline.
const List<LatLng> antarctica = [
  (lat: -66.0, lon: -180.0),
  (lat: -66.0, lon: -90.0),
  (lat: -63.0, lon: -60.0),
  (lat: -70.0, lon: -30.0),
  (lat: -69.0, lon: 30.0),
  (lat: -66.0, lon: 90.0),
  (lat: -66.0, lon: 150.0),
  (lat: -70.0, lon: 180.0),
  (lat: -85.0, lon: 180.0),
  (lat: -85.0, lon: -180.0),
];

/// Everything the globe fills in as land.
const List<List<LatLng>> worldLandmasses = [
  africa,
  europe,
  asia,
  indiaSubcontinent,
  northAmerica,
  southAmerica,
  australia,
  greenland,
  britishIsles,
  antarctica,
];
