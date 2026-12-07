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

// Swedish headwear: blonde hair, woolly hats, a sou'wester and the royal
// guard's spiked helmet.
const _blondeHair = ['............', '...YYYYYY...', '..YYYYYYYY..'];
const _blondeBun = ['.....YY.....', '...YYYYYY...', '..YYYYYYYY..'];
const _beanieGray = ['.....WW.....', '...GGGGGG...', '..GGGGGGGG..'];
const _beanieLemon = ['.....WW.....', '...YYYYYY...', '..YYYYYYYY..'];
const _souwester = ['...YYYYYY...', '..YYYYYYYY..', 'YYKYYYYYYKYY'];
const _guardHelmet = ['.....KK.....', '...KKKKKK...', '..KKYYYYKK..'];
const _bakerCap = ['...WWWWWW...', '..WWWWWWWW..', '..KKWWWWKK..'];

/// A learner-facing character definition.
class VoxelCharacter {
  const VoxelCharacter({required this.key, required this.rows});

  final String key;
  final List<String> rows;

  int get width => rows.first.length;

  int get height => rows.length;
}

/// The cast: one player, and per country one main and two side characters
/// per path, the opening-conversation greeter and the street locals.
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

  // --- Sweden ---------------------------------------------------------------
  // Same body as everyone else, so the two countries read as one game; the
  // Swedish cast is told apart by blonde hair, woolly hats and winter layers.

  // Linnea: the greeter who teaches hej / name / age.
  'greeter_linnea': VoxelCharacter(
    key: 'greeter_linnea',
    // Blue and yellow, with her braids falling over her shoulders, so the
    // first face of the course reads as Swedish at a glance.
    rows: _buildCharacter(
      head: const ['...YYYYYY...', '..YYYYYYYY..', '.YYYYYYYYYY.'],
      body: 'B',
      legs: 'K',
      torsoOverride: const [
        '..YKBBBBKY..',
        '.YKBBYYBBKY.',
        '..KBBYYBBK..',
        '..KBBBBBBK..',
      ],
    ),
  ),
  // Erik: the main travel guide (Stockholm). Woolly hat, lanyard.
  'guide_erik': VoxelCharacter(
    key: 'guide_erik',
    rows: _buildCharacter(
      head: _beanieGray,
      body: 'K',
      legs: 'G',
      torsoOverride: const [
        '...KKYKKK...',
        '..KKKYKKKK..',
        '..KKYYYKKK..',
        '..KKKKKKKK..',
      ],
    ),
  ),
  // Ingrid: hotel receptionist. Blonde bun, crisp collar.
  'hotel_ingrid': VoxelCharacter(
    key: 'hotel_ingrid',
    rows: _buildCharacter(
      head: _blondeBun,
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
  // Olle: taxi driver. Gray cap, lemon high-vis vest over gray.
  'taxi_olle': VoxelCharacter(
    key: 'taxi_olle',
    rows: _buildCharacter(
      head: _flatCap,
      body: 'G',
      legs: 'K',
      torsoOverride: const [
        '...KGGGGK...',
        '..KYGGGGYK..',
        '..KYYGGYYK..',
        '..KYGGGGYK..',
      ],
    ),
  ),
  // Maja: the main food avatar (café, Gothenburg). Black apron over white.
  'barista_maja': VoxelCharacter(
    key: 'barista_maja',
    rows: _buildCharacter(
      head: _blondeHair,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KWWWWK...',
        '..KWKKKKWK..',
        '..KWKKKKWK..',
        '..KWKKKKWK..',
      ],
    ),
  ),
  // Lasse: fishmonger at the fish market. Lemon sou'wester.
  'fish_lasse': VoxelCharacter(
    key: 'fish_lasse',
    rows: _buildCharacter(
      head: _souwester,
      body: 'W',
      legs: 'G',
      torsoOverride: const [
        '...KYYYYK...',
        '..KYYWWYYK..',
        '..KYYWWYYK..',
        '..KYYYYYYK..',
      ],
    ),
  ),
  // Karin: the baker behind the cinnamon-bun station.
  'baker_karin': VoxelCharacter(
    key: 'baker_karin',
    rows: _buildCharacter(
      head: _bakerCap,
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
  // Gustav: train guard at Stockholm Central.
  'train_gustav': VoxelCharacter(
    key: 'train_gustav',
    rows: _buildCharacter(
      head: _capBlack,
      body: 'K',
      legs: 'K',
      torsoOverride: const [
        '...KKYKKK...',
        '..KYKKKKYK..',
        '..KKKYKKKK..',
        '..KKKKKKKK..',
      ],
    ),
  ),

  // Swedish locals.
  // The royal guard at the palace: spiked helmet, dark coat, lemon belt.
  'local_royal_guard': VoxelCharacter(
    key: 'local_royal_guard',
    rows: _buildCharacter(
      head: _guardHelmet,
      body: 'K',
      legs: 'K',
      torsoOverride: const [
        '...KKKKKK...',
        '..KKKWWKKK..',
        '..KYYYYYYK..',
        '..KKKKKKKK..',
      ],
    ),
  ),
  'local_blonde': VoxelCharacter(
    key: 'local_blonde',
    rows: _buildCharacter(head: _blondeHair, body: 'G', legs: 'K'),
  ),
  'local_blonde_bun': VoxelCharacter(
    key: 'local_blonde_bun',
    rows: _buildCharacter(head: _blondeBun, body: 'Y', legs: 'G'),
  ),
  'local_beanie': VoxelCharacter(
    key: 'local_beanie',
    rows: _buildCharacter(head: _beanieLemon, body: 'K', legs: 'G'),
  ),
  // Winter parka with a gray hood up.
  'local_parka': VoxelCharacter(
    key: 'local_parka',
    rows: _buildCharacter(
      head: const ['...GGGGGG...', '..GGGGGGGG..', '..GGKKKKGG..'],
      body: 'G',
      legs: 'K',
      torsoOverride: const [
        '...KGGGGK...',
        '..KGGKGGGK..',
        '..KGGKGGGK..',
        '..KGGGGGGK..',
      ],
    ),
  ),
  // A striped scarf over a white jumper.
  'local_scarf': VoxelCharacter(
    key: 'local_scarf',
    rows: _buildCharacter(
      head: _beanieGray,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KYKYKK...',
        '..KWWYWWWK..',
        '..KWWKWWWK..',
        '..KWWWWWWK..',
      ],
    ),
  ),
  // Ferry and harbour crew: sailor stripes.
  'local_sailor': VoxelCharacter(
    key: 'local_sailor',
    rows: _buildCharacter(
      head: _capBlack,
      body: 'W',
      legs: 'K',
      torsoOverride: const [
        '...KWWWWK...',
        '..KKKKKKKK..',
        '..KWWWWWWK..',
        '..KKKKKKKK..',
      ],
    ),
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
  'name_badge': _overlay({10: '...KYYK.....', 11: '...KKKK.....'}),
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
  // Sweden: a bobble hat from the Fika badge, and a tray of cinnamon buns
  // from baking with Karin.
  'wool_hat': _overlay({
    0: '.....WW.....',
    1: '...GGGGGG...',
    2: '..GGGGGGGG..',
  }),
  'bun_tray': _overlay({
    10: 'KKKKK.......',
    11: 'KYyYK.......',
    12: 'KKKKK.......',
  }),
  'scarf': _overlay({7: '..GGGGGGGG..', 8: '...G....G...'}),
};

/// Crops an overlay grid down to the cells that actually contain something.
///
/// Overlays are authored on the full 12x14 character grid so they line up with
/// the painted player. To place one on generated art instead we need just the
/// item itself, which is what this returns.
List<String> trimOverlay(List<String> overlay) {
  var top = overlay.length,
      bottom = -1,
      left = overlay.first.length,
      right = -1;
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
List<String> composeCharacter(
  List<String> base,
  Iterable<String> cosmeticSprites,
) {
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
