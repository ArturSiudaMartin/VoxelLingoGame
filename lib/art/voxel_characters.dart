/// Hand-drawn voxel characters as 12x14 text grids.
///
/// These are the shipped art. They're generated code-side rather than as image
/// files on purpose: they cost nothing to store, scale to any screen without
/// blurring, and stay perfectly on-palette. If you later generate nicer art
/// (see `assets/art/README.md`), drop a PNG in with the matching key and
/// `VoxelSprite` will prefer it automatically — no code change needed.
///
/// Legend is in `voxel_palette.dart`.
library;

/// Every character shares this body so the cast reads as one world; they
/// differ in headwear, body colour and one accessory.
List<String> _buildCharacter({
  required List<String> head,
  required String body,
  required String legs,
  List<String>? torsoOverride,
}) {
  final b = body;
  final l = legs;
  return [
    ...head, // 3 rows
    '..KWWWWWWK..',
    '..KWKWWKWK..', // eyes
    '..KWWWWWWK..',
    '..KWWKKWWK..', // mouth
    '..KKWWWWKK..', // chin
    ...(torsoOverride ??
        [
          '...K$b$b$b${b}K...',
          '..K$b$b$b$b$b${b}K..',
          '..K$b$b$b$b$b${b}K..',
          '..K$b$b$b$b$b${b}K..',
        ]),
    '..KK$l$l$l${l}KK..',
    '..KK....KK..',
  ];
}

// --- Headwear ----------------------------------------------------------------

const _capBlack = ['....KKKK....', '...KKKKKK...', '..KKKKKKKK..'];
const _capLemon = ['....YYYY....', '...YYYYYY...', '..KYYYYYYK..'];
const _chefHat = ['..WWWWWWWW..', '..WWWWWWWW..', '..KKWWWWKK..'];
const _bunHair = ['.....KK.....', '...KKKKKK...', '..KKKKKKKK..'];
const _shortHair = ['............', '...KKKKKK...', '..KKKKKKKK..'];
const _beret = ['...GGGGGG...', '..GGGGGGGG..', '..KGGGGGGK..'];
const _sunHat = ['..YYYYYYYY..', '.YYYYYYYYYY.', '..KYYYYYYK..'];
const _flatCap = ['...GGGGGGG..', '..GGGGGGGG..', '..KKGGGGKK..'];

/// A learner-facing character definition.
class VoxelCharacter {
  const VoxelCharacter({required this.key, required this.rows});

  final String key;
  final List<String> rows;

  int get width => rows.first.length;

  int get height => rows.length;
}

/// The MVP cast: one player + one main and two side characters per path,
/// plus the opening-conversation greeter.
final Map<String, VoxelCharacter> voxelCharacters = {
  // --- Player ---------------------------------------------------------------
  'player': VoxelCharacter(
    key: 'player',
    rows: _buildCharacter(head: _shortHair, body: 'G', legs: 'K'),
  ),

  // --- Opening conversation -------------------------------------------------
  // Sol: the greeter who teaches hello / name / age.
  'greeter_sol': VoxelCharacter(
    key: 'greeter_sol',
    rows: _buildCharacter(head: _sunHat, body: 'W', legs: 'G'),
  ),

  // --- Travel path ----------------------------------------------------------
  // Andrés: the main travel guide (Madrid).
  'guide_andres': VoxelCharacter(
    key: 'guide_andres',
    rows: _buildCharacter(
      head: _capLemon,
      body: 'K',
      legs: 'G',
      // Lanyard: a lemon stripe down a black jacket, so he reads as staff.
      torsoOverride: const [
        '...KKYKKK...',
        '..KKKYKKKK..',
        '..KKYYYKKK..',
        '..KKKKKKKK..',
      ],
    ),
  ),
  // Marta: hotel receptionist.
  'hotel_marta': VoxelCharacter(
    key: 'hotel_marta',
    rows: _buildCharacter(
      head: _bunHair,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KWWWWK...',
        '..KWWKKWWK..',
        '..KWWKKWWK..',
        '..KWWWWWWK..',
      ],
    ),
  ),
  // Tomás: taxi driver.
  'taxi_tomas': VoxelCharacter(
    key: 'taxi_tomas',
    rows: _buildCharacter(head: _flatCap, body: 'Y', legs: 'K'),
  ),

  // --- Food path ------------------------------------------------------------
  // Lucía: the main food avatar (waiter, Valencia).
  'waiter_lucia': VoxelCharacter(
    key: 'waiter_lucia',
    rows: _buildCharacter(
      head: _bunHair,
      body: 'K',
      legs: 'K',
      // White apron over black.
      torsoOverride: const [
        '...KKKKKK...',
        '..KKWWWWKK..',
        '..KKWWWWKK..',
        '..KKWWWWKK..',
      ],
    ),
  ),
  // Paco: market vendor.
  'market_paco': VoxelCharacter(
    key: 'market_paco',
    rows: _buildCharacter(head: _capBlack, body: 'Y', legs: 'G'),
  ),
  // Rosa: paella chef.
  'chef_rosa': VoxelCharacter(
    key: 'chef_rosa',
    rows: _buildCharacter(
      head: _chefHat,
      body: 'W',
      legs: 'G',
      torsoOverride: const [
        '...KWWWWK...',
        '..KWWWWWWK..',
        '..KWWYYWWK..',
        '..KWWWWWWK..',
      ],
    ),
  ),

  // --- Generic extra --------------------------------------------------------
  'civilian': VoxelCharacter(
    key: 'civilian',
    rows: _buildCharacter(head: _beret, body: 'G', legs: 'K'),
  ),

  // --- Street locals --------------------------------------------------------
  // The people standing at each landmark. Several share a look, so each is
  // a type (guard, vendor, fan) rather than one specific person.
  // Museum attendants, station staff, palace guards: black uniform with a
  // row of lemon buttons.
  'local_guard': VoxelCharacter(
    key: 'local_guard',
    rows: _buildCharacter(
      head: _capBlack,
      body: 'K',
      legs: 'K',
      torsoOverride: const [
        '...KKYKKK...',
        '..KKKKKKKK..',
        '..KKKYKKKK..',
        '..KKKKKKKK..',
      ],
    ),
  ),
  'local_flatcap': VoxelCharacter(
    key: 'local_flatcap',
    rows: _buildCharacter(head: _flatCap, body: 'W', legs: 'G'),
  ),
  'local_sunhat': VoxelCharacter(
    key: 'local_sunhat',
    rows: _buildCharacter(head: _sunHat, body: 'G', legs: 'K'),
  ),
  'local_short': VoxelCharacter(
    key: 'local_short',
    rows: _buildCharacter(head: _shortHair, body: 'Y', legs: 'G'),
  ),
  // Café and stall staff: gray apron over white.
  'local_apron': VoxelCharacter(
    key: 'local_apron',
    rows: _buildCharacter(
      head: _shortHair,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KWWWWK...',
        '..KWGGGGWK..',
        '..KWGGGGWK..',
        '..KWGGGGWK..',
      ],
    ),
  ),
  'local_vendor': VoxelCharacter(
    key: 'local_vendor',
    rows: _buildCharacter(head: _capBlack, body: 'G', legs: 'K'),
  ),
  'local_bun': VoxelCharacter(
    key: 'local_bun',
    rows: _buildCharacter(head: _bunHair, body: 'Y', legs: 'K'),
  ),
  'local_cap': VoxelCharacter(
    key: 'local_cap',
    rows: _buildCharacter(head: _capLemon, body: 'W', legs: 'K'),
  ),
  // Football fans: striped shirt.
  'local_fan': VoxelCharacter(
    key: 'local_fan',
    rows: _buildCharacter(
      head: _shortHair,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KWKWKK...',
        '..KWKWKWKK..',
        '..KWKWKWKK..',
        '..KWKWKWKK..',
      ],
    ),
  ),
  'local_beret': VoxelCharacter(
    key: 'local_beret',
    rows: _buildCharacter(head: _beret, body: 'Y', legs: 'K'),
  ),
};

VoxelCharacter voxelCharacter(String key) =>
    voxelCharacters[key] ?? voxelCharacters['civilian']!;

// --- Cosmetics ---------------------------------------------------------------

/// Builds a 14x12 transparent overlay with only the given rows filled in.
List<String> _overlay(Map<int, String> filled) {
  return List<String>.generate(14, (y) => filled[y] ?? '............');
}

/// Wearables drawn on top of the player character in the open world.
///
/// Keys here must match the `sprite` field in `assets/content/common/
/// cosmetics.json`.
final Map<String, List<String>> voxelCosmetics = {
  // Earned in the very first conversation — the name badge from the brief.
  'name_badge': _overlay({
    10: '...KYYK.....',
    11: '...KKKK.....',
  }),
  'sun_hat': _overlay({
    0: '..YYYYYYYY..',
    1: '.YYYYYYYYYY.',
    2: '..KYYYYYYK..',
  }),
  'chef_hat': _overlay({
    0: '..WWWWWWWW..',
    1: '..WWWWWWWW..',
    2: '..KKWWWWKK..',
  }),
  'travel_cap': _overlay({
    0: '....YYYY....',
    1: '...YYYYYY...',
    2: '..KYYYYYYK..',
  }),
  // Held items sit beside the body.
  'suitcase': _overlay({
    9: '.........KK.',
    10: '........KYYK',
    11: '........KYYK',
    12: '........KKKK',
  }),
  'paella_pan': _overlay({
    10: 'KKKK........',
    11: 'KYyYK.......',
    12: '.KKK........',
  }),
  'scarf': _overlay({
    7: '..GGGGGGGG..',
    8: '...G....G...',
  }),
};

/// Crops an overlay grid down to the cells that actually contain something.
///
/// Overlays are authored on the full 12x14 character grid so they line up with
/// the painted player. To place one on generated art instead we need just the
/// item itself, which is what this returns.
List<String> trimOverlay(List<String> overlay) {
  var top = overlay.length, bottom = -1, left = overlay.first.length, right = -1;
  for (var y = 0; y < overlay.length; y++) {
    for (var x = 0; x < overlay[y].length; x++) {
      if (overlay[y][x] == '.') continue;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
      if (x < left) left = x;
      if (x > right) right = x;
    }
  }
  if (bottom < 0) return const [];
  return [
    for (var y = top; y <= bottom; y++) overlay[y].substring(left, right + 1),
  ];
}

/// Where each cosmetic slot sits on a character sprite, as fractions of the
/// sprite box. Used to place items on generated art, which has no grid of its
/// own to align to.
const Map<String, (double, double, double, double)> cosmeticAnchors = {
  // slot: (left, top, width, height)
  'head': (0.26, 0.005, 0.48, 0.20),
  'face': (0.32, 0.14, 0.36, 0.10),
  'chest': (0.34, 0.40, 0.32, 0.14),
  'hand': (0.60, 0.48, 0.30, 0.22),
};

/// Layers cosmetic overlays onto a base character grid.
List<String> composeCharacter(List<String> base, Iterable<String> cosmeticSprites) {
  final rows = List<String>.from(base);
  for (final sprite in cosmeticSprites) {
    final overlay = voxelCosmetics[sprite];
    if (overlay == null) continue;
    for (var y = 0; y < rows.length && y < overlay.length; y++) {
      final baseRow = rows[y];
      final overlayRow = overlay[y];
      final buffer = StringBuffer();
      for (var x = 0; x < baseRow.length; x++) {
        final over = x < overlayRow.length ? overlayRow[x] : '.';
        buffer.write(over == '.' ? baseRow[x] : over);
      }
      rows[y] = buffer.toString();
    }
  }
  return rows;
}
