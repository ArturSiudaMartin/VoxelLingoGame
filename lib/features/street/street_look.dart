import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../art/voxel_characters.dart';
import '../../theme/palette.dart';
import 'street_layout.dart';

/// How a stop's person should be drawn.
class StopLook {
  const StopLook({
    required this.spriteKey,
    required this.name,
    this.image,
    this.done = false,
    this.locked = false,
    this.next = false,
  });

  final String spriteKey;
  final String name;

  /// Generated art, once loaded. Null = draw the painted voxel character.
  final ui.Image? image;

  final bool done;
  final bool locked;

  /// The person to talk to next. Gets a warm glow on the ground.
  final bool next;

  double get aspect {
    final image = this.image;
    if (image != null) return image.width / image.height;
    final character = voxelCharacter(spriteKey);
    return character.width / character.height;
  }
}

/// Pastel facades and sky per city theme.
class StreetTheme {
  const StreetTheme({
    required this.facades,
    required this.awnings,
    required this.walkway,
    required this.pavement,
    required this.skyTop,
  });

  final List<Color> facades;
  final List<Color> awnings;
  final Color walkway;
  final Color pavement;
  final Color skyTop;

  static StreetTheme of(String theme) => switch (theme) {
    'seafront' => const StreetTheme(
      facades: [
        Color(0xFFFFFBF2),
        Color(0xFFE9F3F8),
        Color(0xFFFFF0D9),
        Color(0xFFF4ECE0),
      ],
      awnings: [Color(0xFF9FD0EC), Color(0xFFFFD65C), Color(0xFFFFB59E)],
      walkway: Color(0xFFF3E5C9),
      pavement: Color(0xFFF7EEDD),
      skyTop: Color(0xFF94CDEE),
    ),
    'market' => const StreetTheme(
      facades: [
        Color(0xFFFFE9C7),
        Color(0xFFFDE0D4),
        Color(0xFFF2EBD9),
        Color(0xFFE4EED9),
      ],
      awnings: [Color(0xFFFFB59E), Color(0xFF9CCB8F), Color(0xFFFFD65C)],
      walkway: Color(0xFFEADBC4),
      pavement: Color(0xFFF1E6D3),
      skyTop: Color(0xFFA9D7F1),
    ),
    // Gamla stan and Haga: soft ochre, falu-red, butter and sage plaster
    // under a cooler northern sky.
    'nordic' => const StreetTheme(
      facades: [
        Color(0xFFF8D9A8),
        Color(0xFFF2C1B2),
        Color(0xFFFFEFC4),
        Color(0xFFDCE8D2),
      ],
      awnings: [Color(0xFF8DB8DA), Color(0xFFFFD65C), Color(0xFFE59A8A)],
      walkway: Color(0xFFE6DDD0),
      pavement: Color(0xFFEFE9DF),
      skyTop: Color(0xFF8FC3E8),
    ),
    _ => const StreetTheme(
      facades: [
        Color(0xFFFFF3DD),
        Color(0xFFF6E3D4),
        Color(0xFFEDE8F4),
        Color(0xFFFFEBC2),
      ],
      awnings: [Color(0xFFFFD65C), Color(0xFFFFB59E), Color(0xFF9CCB8F)],
      walkway: Color(0xFFEFE2CC),
      pavement: Color(0xFFF6EEDF),
      skyTop: Palette.sky,
    ),
  };

  /// Haze at the horizon, which far buildings fade into.
  Color get haze => const Color(0xFFF4F1EC);
}

/// Where a stop's person is on screen, for tapping and for placing UI over
/// them. Null when they're behind the camera.
Rect? personRect(
  StreetStop stop,
  StopLook look,
  StreetCamera camera, {
  double hop = 0,
}) {
  if (!camera.visible(stop.z)) return null;
  final feet = camera.project(stop.sign * StreetLayout.personX, 0, stop.z);
  final height = StreetLayout.personHeight * camera.scaleAt(stop.z);
  final width = height * look.aspect;
  return Rect.fromLTWH(
    feet.dx - width / 2,
    feet.dy - height - hop * height,
    width,
    height,
  );
}
