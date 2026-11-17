import 'package:flutter/material.dart';

/// Body shape. Also decides hair length, since hair *style* isn't a separate
/// choice — only its colour is.
enum AvatarGender {
  feminine('feminine', 'Feminine'),
  masculine('masculine', 'Masculine'),
  neutral('neutral', 'Neutral');

  const AvatarGender(this.id, this.label);

  final String id;
  final String label;

  static AvatarGender fromId(String? id) =>
      values.firstWhere((g) => g.id == id, orElse: () => AvatarGender.neutral);
}

/// Four hair colours, exactly as specified.
enum HairColour {
  blonde('blonde', 'Blonde', Color(0xFFF0CE72)),
  brown('brown', 'Brown', Color(0xFF6B4A2F)),
  black('black', 'Black', Color(0xFF1B1B20)),
  ginger('ginger', 'Ginger', Color(0xFFC1571F));

  const HairColour(this.id, this.label, this.colour);

  final String id;
  final String label;
  final Color colour;

  static HairColour fromId(String? id) =>
      values.firstWhere((h) => h.id == id, orElse: () => HairColour.brown);
}

/// Five clothing colours, shared by shirt, trousers and shoes.
///
/// Red and blue sit outside the app's four-colour brief. That's deliberate:
/// letting players tell their avatar apart matters more here than palette
/// purity, and it's confined to the character.
enum ClothColour {
  red('red', 'Red', Color(0xFFE2675B)),
  black('black', 'Black', Color(0xFF34303F)),
  white('white', 'White', Color(0xFFFFFFFF)),
  blue('blue', 'Blue', Color(0xFF5E92DA)),
  yellow('yellow', 'Yellow', Color(0xFFFFD65C));

  const ClothColour(this.id, this.label, this.colour);

  final String id;
  final String label;
  final Color colour;

  static ClothColour fromId(String? id, ClothColour fallback) =>
      values.firstWhere((c) => c.id == id, orElse: () => fallback);
}

/// Everything the player picked in the avatar creator.
///
/// Stored as choices, never as a rendered image: the sprite is assembled from
/// parts at paint time, so changing a colour costs nothing and needs no new
/// art.
class AvatarConfig {
  const AvatarConfig({
    this.gender = AvatarGender.neutral,
    this.hair = HairColour.brown,
    this.shirt = ClothColour.yellow,
    this.trousers = ClothColour.blue,
    this.shoes = ClothColour.black,
  });

  final AvatarGender gender;
  final HairColour hair;
  final ClothColour shirt;
  final ClothColour trousers;
  final ClothColour shoes;

  /// Single skin tone for now — the brief asked for gender, hair and three
  /// clothing colours, and adding an unrequested axis would be scope creep.
  static const Color skin = Color(0xFFE8B48C);

  AvatarConfig copyWith({
    AvatarGender? gender,
    HairColour? hair,
    ClothColour? shirt,
    ClothColour? trousers,
    ClothColour? shoes,
  }) {
    return AvatarConfig(
      gender: gender ?? this.gender,
      hair: hair ?? this.hair,
      shirt: shirt ?? this.shirt,
      trousers: trousers ?? this.trousers,
      shoes: shoes ?? this.shoes,
    );
  }

  Map<String, dynamic> toJson() => {
        'gender': gender.id,
        'hair': hair.id,
        'shirt': shirt.id,
        'trousers': trousers.id,
        'shoes': shoes.id,
      };

  factory AvatarConfig.fromJson(Map<String, dynamic> j) => AvatarConfig(
        gender: AvatarGender.fromId(j['gender'] as String?),
        hair: HairColour.fromId(j['hair'] as String?),
        shirt: ClothColour.fromId(j['shirt'] as String?, ClothColour.yellow),
        trousers: ClothColour.fromId(j['trousers'] as String?, ClothColour.blue),
        shoes: ClothColour.fromId(j['shoes'] as String?, ClothColour.black),
      );
}
