/// Scenery for the walkable city: buildings, vehicles and street furniture.
///
/// Same text-grid format as the characters, just bigger. Props are what turn a
/// flat plaza into somewhere recognisable — the hotel stands behind the hotel
/// conversation, the taxi beside the driver — so a learner can tell what a
/// station is about before anyone speaks.
///
/// Legend is in `voxel_palette.dart`.
library;

/// A prop's art plus how solid it is.
class VoxelProp {
  const VoxelProp({
    required this.rows,
    this.solid = true,
    this.solidTop = 0.55,
  });

  final List<String> rows;

  /// Whether the player is blocked by it.
  final bool solid;

  /// Fraction of the sprite's height, from the top, that the player can walk
  /// *behind*. Only the base of a building blocks — otherwise you can't stand
  /// in front of a tall wall, which looks wrong.
  final double solidTop;

  int get width => rows.first.length;

  int get height => rows.length;
}

const Map<String, VoxelProp> voxelProps = {
  // --- Buildings ------------------------------------------------------------
  'hotel': VoxelProp(
    rows: [
      '..KKKKKKKKKKKK..',
      '.KYYYYYYYYYYYYK.',
      '.KYKWKWKWKWKYYK.',
      '.KYYYYYYYYYYYYK.',
      '.KYKWKWKWKWKYYK.',
      '.KYYYYYYYYYYYYK.',
      '.KYKWKWKWKWKYYK.',
      '.KYYYYYYYYYYYYK.',
      '.KGGGGGGGGGGGGK.',
      '.KGKKKKWWKKKKGK.',
      '.KGKgggWWgggKGK.',
      '.KGKgggWWgggKGK.',
      'KKKKKKKWWKKKKKKK',
    ],
    solidTop: 0.62,
  ),
  'train_station': VoxelProp(
    rows: [
      '....KKKKKKKK....',
      '...KWWWWWWWWK...',
      '...KWKKWWKKWK...',
      '...KWWWWWWWWK...',
      '..KKKKKKKKKKKK..',
      '.KGGGGGGGGGGGGK.',
      '.KGKWKGGGGKWKGK.',
      '.KGGGGGGGGGGGGK.',
      '.KGKWKGGGGKWKGK.',
      '.KGGGGGGGGGGGGK.',
      '.KGGKKKWWKKKGGK.',
      '.KGGKgggggKKGGK.',
      'KKKKKKKWWKKKKKKK',
    ],
    solidTop: 0.60,
  ),
  'stadium': VoxelProp(
    rows: [
      '..KKKKKKKKKKKK..',
      '.KGGGGGGGGGGGGK.',
      'KGGKKKKKKKKKKGGK',
      'KGKNNNNNNNNNNKGK',
      'KGKNWWNNNNWWNKGK',
      'KGKNNNNNNNNNNKGK',
      'KGKNNNNNNNNNNKGK',
      'KGKKKKKKKKKKKKGK',
      'KGGGGGGGGGGGGGGK',
      'KKKKKKKWWKKKKKKK',
    ],
    solidTop: 0.70,
  ),
  // Same shell as 'stadium', re-tiered in red and white for the Wanda
  // Metropolitano — the two grounds should read as different clubs, not just
  // two copies of the same building.
  'stadium_atletico': VoxelProp(
    rows: [
      '..KKKKKKKKKKKK..',
      '.KRWRWRWRWRWRWK.',
      'KRWKKKKKKKKKKRWK',
      'KRKNNNNNNNNNNKWK',
      'KRKNWWNNNNWWNKWK',
      'KWKNNNNNNNNNNKRK',
      'KRKNNNNNNNNNNKWK',
      'KWKKKKKKKKKKKKRK',
      'KRWRWRWRWRWRWRWK',
      'KKKKKKKWWKKKKKKK',
    ],
    solidTop: 0.70,
  ),
  // An ornate Gran Vía-style tower: gold cupola over a striped facade, the
  // silhouette that makes that street recognisable over a plain block of
  // flats.
  'landmark_tower': VoxelProp(
    rows: [
      '....KK....',
      '...KYYK...',
      '..KYYYYK..',
      '.KYYYYYYK.',
      'KWWWWWWWWK',
      'KWKWKWKWKK',
      'KKKKKKKKKK',
      'KGKGKGKGKK',
      'KGKGKGKGKK',
      'KWKWKWKWKK',
      'KKKKKKKKKK',
      'KYKKKKKKYK',
      'KKKKWWKKKK',
    ],
    solidTop: 0.85,
  ),
  // --- Landmarks from the reference city maps -------------------------------
  // Same grid discipline as everything above: a silhouette you can name at a
  // glance, drawn from the palette letters, so a museum or a cathedral sits
  // in the same world as the hotel rather than looking imported.

  // Classical museum: pediment over a row of columns (the Prado, the Picasso,
  // Valencia's Bellas Artes).
  'museum': VoxelProp(
    rows: [
      '.......KK.......',
      '.....KKGGKK.....',
      '...KKGGGGGGKK...',
      '.KKGGGGGGGGGGKK.',
      'KKKKKKKKKKKKKKKK',
      'KWKgKWKgKWKgKWKK',
      'KWKgKWKgKWKgKWKK',
      'KWKgKWKgKWKgKWKK',
      'KWKgKWKgKWKgKWKK',
      'KKKKKKKKKKKKKKKK',
      'KGGGGGGKWWKGGGGK',
    ],
    solidTop: 0.60,
  ),
  // Twin-towered cathedral with a rose window (the Almudena, Barcelona's
  // cathedral, Valencia's).
  'cathedral': VoxelProp(
    rows: [
      '.KK........KK.',
      'KGGK......KGGK',
      'KGGK..KK..KGGK',
      'KGGK.KGGK.KGGK',
      'KGGKKGGGGKKGGK',
      'KGGGGGWWGGGGGK',
      'KGKGGGWWGGGKGK',
      'KGGGGGGGGGGGGK',
      'KGKGGKKKKGGKGK',
      'KGGGGKWWKGGGGK',
      'KGKGGKWWKGGKGK',
      'KGGGGKWWKGGGGK',
      'KKKKKKWWKKKKKK',
    ],
    solidTop: 0.65,
  ),
  // Long palace facade with a central pediment (Palacio Real).
  'palace': VoxelProp(
    rows: [
      '.......KKKK.......',
      '......KYYYYK......',
      'KKKKKKKYYYYKKKKKKK',
      'KWWWWWWWWWWWWWWWWK',
      'KWKWKWKWKWKWKWKWWK',
      'KWWWWWWWWWWWWWWWWK',
      'KWKWKWKWKWKWKWKWWK',
      'KWWWWWWWWWWWWWWWWK',
      'KWKWKWKWKKKWKWKWWK',
      'KKKKKKKKKWWKKKKKKK',
    ],
    solidTop: 0.55,
  ),
  // Covered market hall: iron arch over a striped awning (Mercado Central,
  // the Boqueria, Mercado de Colón).
  'market': VoxelProp(
    rows: [
      '......KKKK......',
      '....KKGGGGKK....',
      '..KKGGGGGGGGKK..',
      '.KGGGGGWWGGGGGK.',
      'KKKKKKKKKKKKKKKK',
      'KRWRWRWRWRWRWRWK',
      'KKKKKKKKKKKKKKKK',
      'KWKgKWKggKWKgKWK',
      'KWKgKWKggKWKgKWK',
      'KWKgKWKggKWKgKWK',
      'KKKKKKKKKKKKKKKK',
    ],
    solidTop: 0.62,
  ),
  // Statue on a column (Cibeles, Colón, the Columbus monument).
  'monument': VoxelProp(
    rows: [
      '...KK...',
      '..KYYK..',
      '..KYYK..',
      '...KK...',
      '..KGGK..',
      '..KGGK..',
      '..KGGK..',
      '..KGGK..',
      '.KGGGGK.',
      '.KggggK.',
      'KKKKKKKK',
    ],
    solidTop: 0.75,
  ),
  // Triumphal arch (Puerta de Alcalá, Arc de Triomf). The opening is drawn in
  // shadow so it reads as something you could walk through.
  'arch': VoxelProp(
    rows: [
      '.KKKKKKKKKKKK.',
      'KYYYYYYYYYYYYK',
      'KYKKKKKKKKKKYK',
      'KYKGGGGGGGGKYK',
      'KGGGGKKKKGGGGK',
      'KGGGKggggKGGGK',
      'KGGGKggggKGGGK',
      'KGKGKggggKGKGK',
      'KGGGKggggKGGGK',
      'KGGGKggggKGGGK',
      'KKKKKggggKKKKK',
    ],
    solidTop: 0.55,
  ),
  // Bullring: a round arcaded arena (Valencia's Plaza de Toros).
  'bullring': VoxelProp(
    rows: [
      '....KKKKKKKK....',
      '..KKRRRRRRRRKK..',
      '.KRRRRRRRRRRRRK.',
      'KRRKGGGGGGGGKRRK',
      'KRRKGGGGGGGGKRRK',
      'KRKRKKKKKKKKRKRK',
      'KRWRWRWRWRWRWRWK',
      'KRKRKRKRKRKRKRKK',
      '.KRRRRRRRRRRRRK.',
      '..KKKKKKKKKKKK..',
    ],
    solidTop: 0.55,
  ),
  // A boat, for harbours. Sits on the water, so it blocks nothing.
  'boat': VoxelProp(
    rows: [
      '.....K........',
      '.....KW.......',
      '.....KWW......',
      '.....KWWW.....',
      '.....K........',
      'KKKKKKKKKKKKK.',
      '.KRRRRRRRRRRK.',
      '..KRRRRRRRRK..',
      '...KKKKKKKK...',
    ],
    solid: false,
  ),

  // Tourist information kiosk.
  'kiosk': VoxelProp(
    rows: [
      '..KKKKKKKK..',
      '.KYYYYYYYYK.',
      'KYYYYYYYYYYK',
      'KKKKKKKKKKKK',
      '.KWWWWWWWWK.',
      '.KWKKKKKKWK.',
      '.KWKggggKWK.',
      '.KWKggggKWK.',
      '.KKKKKKKKKK.',
      '..KK....KK..',
    ],
    solidTop: 0.65,
  ),
  // Market stall, for the food path.
  'stall': VoxelProp(
    rows: [
      'KKKKKKKKKKKK',
      'KRRWWRRWWRRK',
      'KKKKKKKKKKKK',
      '.K........K.',
      '.KYYYYYYYYK.',
      '.KYyYyYyYyK.',
      '.KKKKKKKKKK.',
      '.K........K.',
      '.K........K.',
      '.KKK....KKK.',
    ],
    solidTop: 0.70,
  ),
  // Cafe table with two chairs.
  'table': VoxelProp(
    rows: [
      '..KKKKKKKK..',
      '.KWWWWWWWWK.',
      '.KKKKKKKKKK.',
      '....KKKK....',
      '....KggK....',
      '....KggK....',
      '...KKKKKK...',
    ],
    solid: true,
    solidTop: 0.55,
  ),

  // --- Vehicles -------------------------------------------------------------
  'taxi': VoxelProp(
    rows: [
      '.....KKKK.....',
      '....KKYYKK....',
      '...KKKKKKKK...',
      '..KKWWKKWWKK..',
      '.KYYYYYYYYYYK.',
      'KYYKKYYYYKKYYK',
      'KYYYYYYYYYYYYK',
      'KKKKKKKKKKKKKK',
      '.KKK.....KKK..',
      '.KgK.....KgK..',
    ],
    solidTop: 0.60,
  ),
  'train': VoxelProp(
    rows: [
      '..KKKKKKKKKKKKKK',
      '.KGGGGGGGGGGGGGK',
      'KGGKWWKGGKWWKGGK',
      'KGGKWWKGGKWWKGGK',
      'KGGGGGGGGGGGGGGK',
      'KYYYYYYYYYYYYYYK',
      'KKKKKKKKKKKKKKKK',
      '.KKK..KKK..KKK..',
      '.KgK..KgK..KgK..',
    ],
    solidTop: 0.70,
  ),

  // --- Street furniture -----------------------------------------------------
  'tree': VoxelProp(
    rows: [
      '..KKKK..',
      '.KNNNNK.',
      'KNNNNNNK',
      'KNNnNNNK',
      'KNNNNNNK',
      '.KNNNNK.',
      '..KKKK..',
      '...Kg...',
      '...Kg...',
      '..KKKK..',
    ],
    solidTop: 0.80,
  ),
  'bench': VoxelProp(
    rows: [
      'KKKKKKKK',
      'KggggggK',
      'KKKKKKKK',
      'K.K..K.K',
      'K.K..K.K',
    ],
    solidTop: 0.60,
  ),
  'fountain': VoxelProp(
    rows: [
      '...KK...',
      '..KBBK..',
      '.KBBBBK.',
      'KBBBBBBK',
      'KBbbbbBK',
      'KBBBBBBK',
      'KKKKKKKK',
      '.KggggK.',
      '.KKKKKK.',
    ],
    solidTop: 0.65,
  ),
  'lamp': VoxelProp(
    rows: [
      '.KKK.',
      'KYYYK',
      'KYLYK',
      '.KKK.',
      '..K..',
      '..K..',
      '..K..',
      '..K..',
      '.KKK.',
    ],
    solid: false,
  ),
  // Football goal, for the sports station.
  'goal': VoxelProp(
    rows: [
      'KKKKKKKKKK',
      'KWKWKWKWKK',
      'KKWKWKWKWK',
      'KWKWKWKWKK',
      'KKWKWKWKWK',
      'KKKKKKKKKK',
    ],
    solid: false,
  ),
};

VoxelProp? voxelProp(String key) => voxelProps[key];
