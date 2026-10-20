/// Voice knobs handed to the TTS provider. Each path's main avatar gets a
/// distinct pitch/rate (and voice name where the device offers one) so the
/// learner can tell characters apart by ear, per the brief.
class VoiceProfile {
  const VoiceProfile({
    this.pitch = 1.0,
    this.rate = 0.45,
    this.voiceName,
    this.stylised = false,
  });

  final double pitch;
  final double rate;

  /// Platform voice name, e.g. "es-es-x-eef-local". Optional: if the device
  /// doesn't have it we fall back to pitch/rate only.
  final String? voiceName;

  /// Non-human characters (a bull, a mascot) get extra pitch shifting.
  final bool stylised;

  factory VoiceProfile.fromJson(Map<String, dynamic> j) => VoiceProfile(
        pitch: (j['pitch'] as num?)?.toDouble() ?? 1.0,
        rate: (j['rate'] as num?)?.toDouble() ?? 0.45,
        voiceName: j['voiceName'] as String?,
        stylised: j['stylised'] as bool? ?? false,
      );

  static const player = VoiceProfile();
}

class NpcDef {
  const NpcDef({
    required this.id,
    required this.name,
    required this.sprite,
    required this.voice,
    this.assetKey,
    this.accentHint,
  });

  final String id;
  final String name;

  /// Key for the built-in voxel character painter.
  final String sprite;

  final VoiceProfile voice;

  /// Path under assets/art/ for generated art. Used when the file exists,
  /// otherwise the painter draws the character.
  final String? assetKey;

  /// Free text like "Madrid" / "Valencia" — currently informational.
  final String? accentHint;

  factory NpcDef.fromJson(Map<String, dynamic> j) => NpcDef(
        id: j['id'] as String,
        name: j['name'] as String,
        sprite: j['sprite'] as String? ?? 'civilian',
        voice: VoiceProfile.fromJson(
          (j['voice'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        assetKey: j['assetKey'] as String?,
        accentHint: j['accentHint'] as String?,
      );
}

/// One NPC + one conversation, placed somewhere in the walkable city view.
class StationDef {
  const StationDef({
    required this.id,
    required this.name,
    required this.npcId,
    required this.conversationId,
    required this.x,
    required this.y,
    this.prop = 'stand',
    this.requiresBadgeId,
    this.requiresStationId,
  });

  final String id;
  final String name;
  final String npcId;
  final String conversationId;

  /// Position inside the city view, 0..1 of the walkable area.
  final double x;
  final double y;

  /// Scenery drawn behind the NPC (kiosk, table, counter...).
  final String prop;

  /// Badge-gated advanced content, e.g. the paella station behind the Food
  /// badge. Null = always available.
  final String? requiresBadgeId;

  /// Simple sequencing within a city.
  final String? requiresStationId;

  factory StationDef.fromJson(Map<String, dynamic> j) => StationDef(
        id: j['id'] as String,
        name: j['name'] as String,
        npcId: j['npc'] as String,
        conversationId: j['conversation'] as String,
        x: (j['x'] as num?)?.toDouble() ?? 0.5,
        y: (j['y'] as num?)?.toDouble() ?? 0.5,
        prop: j['prop'] as String? ?? 'stand',
        requiresBadgeId: j['requiresBadge'] as String?,
        requiresStationId: j['requiresStation'] as String?,
      );
}

/// A piece of scenery placed in a city's walkable world.
///
/// Positions are 0..1 of the world, same as stations, so a city's layout can
/// be authored without knowing the pixel size it renders at.
class PropDef {
  const PropDef({
    required this.sprite,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.label,
  });

  /// Key into `voxelProps`.
  final String sprite;
  final double x;
  final double y;

  /// Multiplier on the prop's natural size, for variety.
  final double scale;

  /// Name tag drawn above the prop, for landmarks worth recognising from a
  /// distance (a stadium, a fountain) without needing a station of their own.
  final String? label;

  factory PropDef.fromJson(Map<String, dynamic> j) => PropDef(
        sprite: j['sprite'] as String,
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        scale: (j['scale'] as num?)?.toDouble() ?? 1.0,
        label: j['label'] as String?,
      );
}

/// A walkable route drawn on the ground, as a run of 0..1 points.
///
/// Purely visual: the player isn't confined to them. They exist so the city
/// reads as a place with routes through it rather than figures scattered on
/// grass, and so there's an obvious line to follow to the next person.
class PathDefLine {
  const PathDefLine({required this.points, this.name});

  final List<(double, double)> points;

  /// Street name shown as a sign along the route, e.g. "Gran Vía". Null for
  /// the short unnamed spurs that just link a station to the main route.
  final String? name;

  /// Authored either as a bare `[[x, y], [x, y], ...]` run, or as
  /// `{"name": "...", "points": [...]}` when the street is named.
  factory PathDefLine.fromJson(dynamic json) {
    if (json is Map) {
      final map = json.cast<String, dynamic>();
      return PathDefLine(
        name: map['name'] as String?,
        points: _points(map['points'] as List),
      );
    }
    return PathDefLine(points: _points(json as List));
  }

  static List<(double, double)> _points(List<dynamic> json) => [
        for (final point in json)
          (
            ((point as List)[0] as num).toDouble(),
            (point[1] as num).toDouble(),
          ),
      ];
}

/// What a ground polygon is, which decides how it's painted.
enum AreaKind {
  /// Grass, trees: the Retiro, Park Güell, the Turia gardens.
  park,

  /// Sea and rivers.
  water,

  /// Beach.
  sand,

  /// Paved open square, lighter than the surrounding blocks.
  plaza;

  static AreaKind fromId(String? id) =>
      values.firstWhere((k) => k.name == id, orElse: () => AreaKind.plaza);
}

/// A painted region of the ground, authored as a 0..1 polygon.
///
/// Purely visual, like paths: the player walks over parks and plazas
/// freely, and water is kept away from anywhere a station stands.
class AreaDef {
  const AreaDef({required this.kind, required this.points, this.label});

  final AreaKind kind;
  final List<(double, double)> points;

  /// Name drawn inside the area on the full map, e.g. "Parque del Retiro".
  final String? label;

  factory AreaDef.fromJson(Map<String, dynamic> j) => AreaDef(
        kind: AreaKind.fromId(j['kind'] as String?),
        label: j['label'] as String?,
        points: PathDefLine._points(j['points'] as List),
      );
}

/// A neighbourhood name stamped on the ground, the way the reference maps
/// letter MALASAÑA or BARRI GÒTIC across a few blocks.
class DistrictDef {
  const DistrictDef({required this.name, required this.x, required this.y});

  final String name;
  final double x;
  final double y;

  factory DistrictDef.fromJson(Map<String, dynamic> j) => DistrictDef(
        name: j['name'] as String,
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
      );
}

class CityDef {
  const CityDef({
    required this.id,
    required this.name,
    required this.pathId,
    required this.mapX,
    required this.mapY,
    required this.stations,
    this.theme = 'plaza',
    this.requiresBadgeId,
    this.isHub = false,
    this.props = const [],
    this.paths = const [],
    this.areas = const [],
    this.districts = const [],
    this.worldAspect = 1.6,
    this.blockAngle = 0,
    this.blockJitter = 0.5,
  });

  final String id;
  final String name;

  /// 'travel' | 'food' for the MVP. Free-form so new paths need no code edit.
  final String pathId;

  /// Position on the country map, 0..1.
  final double mapX;
  final double mapY;

  final List<StationDef> stations;

  /// Backdrop style for the city view.
  final String theme;

  /// Null = unlocked from the start (Madrid, the hub).
  final String? requiresBadgeId;
  final bool isHub;

  /// Scenery placed around the city.
  final List<PropDef> props;

  /// Walkable routes drawn on the ground.
  final List<PathDefLine> paths;

  /// Parks, water, beaches and squares painted under everything else.
  final List<AreaDef> areas;

  /// Neighbourhood names lettered across the ground.
  final List<DistrictDef> districts;

  /// World width divided by height. Above 1 the city is wider than a phone
  /// screen, which is what makes it scroll.
  final double worldAspect;

  /// Rotation, in degrees, of the city-block pattern painted on the ground.
  /// Barcelona's Eixample grid runs at 45° to north; Madrid's doesn't run at
  /// any angle in particular.
  final double blockAngle;

  /// 0 = a ruler-straight grid, 1 = every block corner nudged so the pattern
  /// reads as an old town of crooked streets.
  final double blockJitter;

  factory CityDef.fromJson(Map<String, dynamic> j) => CityDef(
        id: j['id'] as String,
        name: j['name'] as String,
        pathId: j['path'] as String? ?? 'travel',
        mapX: (j['mapX'] as num?)?.toDouble() ?? 0.5,
        mapY: (j['mapY'] as num?)?.toDouble() ?? 0.5,
        stations: ((j['stations'] as List?) ?? [])
            .map((e) => StationDef.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        theme: j['theme'] as String? ?? 'plaza',
        requiresBadgeId: j['requiresBadge'] as String?,
        isHub: j['hub'] as bool? ?? false,
        props: ((j['props'] as List?) ?? [])
            .map((e) => PropDef.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        paths: ((j['paths'] as List?) ?? [])
            .map((e) => PathDefLine.fromJson(e))
            .toList(),
        areas: ((j['areas'] as List?) ?? [])
            .map((e) => AreaDef.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        districts: ((j['districts'] as List?) ?? [])
            .map((e) => DistrictDef.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        worldAspect: (j['worldAspect'] as num?)?.toDouble() ?? 1.6,
        blockAngle: (j['blockAngle'] as num?)?.toDouble() ?? 0,
        blockJitter: (j['blockJitter'] as num?)?.toDouble() ?? 0.5,
      );
}

class PathDef {
  const PathDef({
    required this.id,
    required this.name,
    required this.icon,
    required this.badgeId,
  });

  final String id;
  final String name;
  final String icon;
  final String badgeId;

  factory PathDef.fromJson(Map<String, dynamic> j) => PathDef(
        id: j['id'] as String,
        name: j['name'] as String,
        icon: j['icon'] as String? ?? 'badge',
        badgeId: j['badge'] as String? ?? '',
      );
}

/// The full world for one language.
class WorldDef {
  const WorldDef({
    required this.countryId,
    required this.countryName,
    required this.languageCode,
    required this.cities,
    required this.npcs,
    required this.paths,
    required this.introConversationId,
  });

  final String countryId;
  final String countryName;
  final String languageCode;
  final List<CityDef> cities;
  final Map<String, NpcDef> npcs;
  final List<PathDef> paths;

  /// The "hello / goodbye / name / age" opening conversation, run through the
  /// same engine as everything else.
  final String introConversationId;

  CityDef? city(String id) {
    for (final c in cities) {
      if (c.id == id) return c;
    }
    return null;
  }

  NpcDef? npc(String id) => npcs[id];

  StationDef? station(String id) {
    for (final c in cities) {
      for (final s in c.stations) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  factory WorldDef.fromJson(Map<String, dynamic> j) {
    final npcList = ((j['npcs'] as List?) ?? [])
        .map((e) => NpcDef.fromJson((e as Map).cast<String, dynamic>()));
    return WorldDef(
      countryId: j['countryId'] as String,
      countryName: j['countryName'] as String,
      languageCode: j['language'] as String,
      cities: ((j['cities'] as List?) ?? [])
          .map((e) => CityDef.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      npcs: {for (final n in npcList) n.id: n},
      paths: ((j['paths'] as List?) ?? [])
          .map((e) => PathDef.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      introConversationId: j['introConversation'] as String? ?? 'intro_basics',
    );
  }
}
