/// Where a cosmetic sits on the player voxel character.
enum CosmeticSlot {
  head('head'),
  face('face'),
  chest('chest'),
  hand('hand');

  const CosmeticSlot(this.id);

  final String id;

  static CosmeticSlot fromId(String? id) =>
      values.firstWhere((s) => s.id == id, orElse: () => CosmeticSlot.head);
}

/// A wearable earned from a path. `sprite` names a shape the voxel painter
/// knows how to draw; `assetKey` optionally points at generated art that
/// overrides the painted version when the file exists.
class CosmeticItem {
  const CosmeticItem({
    required this.id,
    required this.name,
    required this.slot,
    required this.sprite,
    required this.colorHex,
    this.assetKey,
  });

  final String id;
  final String name;
  final CosmeticSlot slot;
  final String sprite;
  final int colorHex;
  final String? assetKey;

  factory CosmeticItem.fromJson(Map<String, dynamic> j) => CosmeticItem(
    id: j['id'] as String,
    name: j['name'] as String,
    slot: CosmeticSlot.fromId(j['slot'] as String?),
    sprite: j['sprite'] as String? ?? 'badge',
    colorHex: int.parse(
      (j['color'] as String? ?? '0xFFFFE44D').replaceFirst('#', '0xFF'),
    ),
    assetKey: j['assetKey'] as String?,
  );
}

/// Badges are the unlock currency: completing stations grants badges, and
/// badges open cities and advanced stations. Keeping the unlock rules in the
/// badge data (rather than in code) is what makes new paths cheap to add.
class BadgeDef {
  const BadgeDef({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    this.grantsCosmeticId,
    this.awardedFor = const [],
    this.unlocksCities = const [],
    this.unlocksStations = const [],
    this.languageCode,
  });

  final String id;
  final String name;
  final String description;

  /// The course this badge belongs to (`es`, `sv`). Null = any language.
  /// Each language has its own Travel and Food badges, so earning one in
  /// Spain never opens a city in Sweden.
  final String? languageCode;

  /// Icon id understood by the voxel icon painter (e.g. 'suitcase', 'paella').
  final String icon;

  /// Cosmetic handed over with the badge, if any.
  final String? grantsCosmeticId;

  /// Badge is granted once *all* of these station ids are complete.
  final List<String> awardedFor;

  final List<String> unlocksCities;
  final List<String> unlocksStations;

  factory BadgeDef.fromJson(Map<String, dynamic> j) => BadgeDef(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String? ?? '',
    icon: j['icon'] as String? ?? 'badge',
    grantsCosmeticId: j['grantsCosmeticId'] as String?,
    awardedFor: ((j['awardedFor'] as List?) ?? []).cast<String>(),
    unlocksCities: ((j['unlocksCities'] as List?) ?? []).cast<String>(),
    unlocksStations: ((j['unlocksStations'] as List?) ?? []).cast<String>(),
    languageCode: j['language'] as String?,
  );

  bool belongsTo(String code) => languageCode == null || languageCode == code;
}
