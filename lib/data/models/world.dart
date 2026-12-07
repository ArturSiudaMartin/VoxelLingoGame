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

/// Which pavement of the street a stop stands on.
enum StreetSide {
  left,
  right;

  static StreetSide? fromId(String? id) {
    for (final side in values) {
      if (side.name == id) return side;
    }
    return null;
  }
}

/// A famous building a stop stands in front of, drawn set back from the
/// pavement with its name on a sign.
class LandmarkDef {
  const LandmarkDef({
    required this.sprite,
    required this.label,
    this.scale = 1.0,
  });

  /// Key into `voxelProps`.
  final String sprite;

  /// Name on the sign, e.g. "Museo del Prado".
  final String label;

  /// Multiplier on the landmark's natural size, so a stadium can tower over
  /// a fountain.
  final double scale;

  factory LandmarkDef.fromJson(Map<String, dynamic> j) => LandmarkDef(
    sprite: j['sprite'] as String,
    label: j['label'] as String,
    scale: (j['scale'] as num?)?.toDouble() ?? 1.0,
  );
}

/// One NPC + one conversation: a stop along the city's street.
///
/// Stops are met in the order they're authored — the street runs straight
/// and the learner only walks forward — so the order in the JSON is the
/// route.
class StationDef {
  const StationDef({
    required this.id,
    required this.name,
    required this.npcId,
    required this.conversationId,
    this.side,
    this.landmark,
    this.prop,
    this.requiresBadgeId,
    this.requiresStationId,
  });

  final String id;
  final String name;
  final String npcId;
  final String conversationId;

  /// Null = alternate with the stop before, so the street doesn't lean.
  final StreetSide? side;

  /// The famous building this person stands in front of, if any.
  final LandmarkDef? landmark;

  /// Smaller scenery beside the NPC when there's no landmark (a taxi, a
  /// café table). Key into `voxelProps`.
  final String? prop;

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
    side: StreetSide.fromId(j['side'] as String?),
    landmark: j['landmark'] == null
        ? null
        : LandmarkDef.fromJson((j['landmark'] as Map).cast<String, dynamic>()),
    prop: j['prop'] as String?,
    requiresBadgeId: j['requiresBadge'] as String?,
    requiresStationId: j['requiresStation'] as String?,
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
    this.streetName,
    this.theme = 'plaza',
    this.requiresBadgeId,
    this.isHub = false,
  });

  final String id;
  final String name;

  /// 'travel' | 'food' for the MVP. Free-form so new paths need no code edit.
  final String pathId;

  /// Position on the country map, 0..1.
  final double mapX;
  final double mapY;

  /// In street order.
  final List<StationDef> stations;

  /// Shown on the street sign at the start of the walk.
  final String? streetName;

  /// Picks the facade colours for the street view.
  final String theme;

  /// Null = unlocked from the start (Madrid, the hub).
  final String? requiresBadgeId;
  final bool isHub;

  factory CityDef.fromJson(Map<String, dynamic> j) => CityDef(
    id: j['id'] as String,
    name: j['name'] as String,
    pathId: j['path'] as String? ?? 'travel',
    mapX: (j['mapX'] as num?)?.toDouble() ?? 0.5,
    mapY: (j['mapY'] as num?)?.toDouble() ?? 0.5,
    stations: ((j['stations'] as List?) ?? [])
        .map((e) => StationDef.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    streetName: j['street'] as String?,
    theme: j['theme'] as String? ?? 'plaza',
    requiresBadgeId: j['requiresBadge'] as String?,
    isHub: j['hub'] as bool? ?? false,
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
    this.greeterId = 'sol',
    this.sampleLine =
        '¡Hola! Así es como hablo. ¿Te parece bien esta velocidad?',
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

  /// The friendly face of this country's onboarding: the person who offers
  /// the placement check and leads the first conversation.
  final String greeterId;

  /// What the greeter says when the learner tries a speaking speed in
  /// Settings.
  final String sampleLine;

  /// The greeter's sprite key, for screens that show them before any
  /// conversation is open.
  String get greeterSprite => npcs[greeterId]?.sprite ?? 'greeter_sol';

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
    final npcList = ((j['npcs'] as List?) ?? []).map(
      (e) => NpcDef.fromJson((e as Map).cast<String, dynamic>()),
    );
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
      greeterId: j['greeter'] as String? ?? 'sol',
      sampleLine:
          j['sampleLine'] as String? ??
          '¡Hola! Así es como hablo. ¿Te parece bien esta velocidad?',
    );
  }
}
