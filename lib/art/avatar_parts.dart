/// The player avatar, assembled from interchangeable parts.
///
/// The trick here is that part grids store *slots*, not colours: `T` means
/// "t-shirt", not "yellow". A colour table is built from the player's choices
/// and handed to the painter, so switching from a red shirt to a blue one is
/// a map lookup — no sprite is ever regenerated, and adding a colour is one
/// enum entry.
///
/// Slot legend:
///   K outline   S skin    E eye
///   H hair      T t-shirt P trousers   B shoes
///   . transparent
library;

import 'package:flutter/material.dart';

import '../data/models/avatar.dart';
import '../theme/palette.dart';

/// Head and face. Narrower than the shoulders, which is what stops the
/// character reading as a cube with legs.
///
/// No outline cells: the painter strokes the silhouette instead, so every cell
/// here can carry actual colour.
const List<String> _head = [
  '...SSSSSS...',
  '...SESSES...', // eyes
  '...SSSSSS...',
  '...SSEESS...', // mouth
  // Wide enough that long hair falling either side stays connected to it —
  // a narrower neck leaves holes the silhouette stroke then outlines.
  '....SSSS....', // neck
];

/// Bodies differ in shoulder width and waist, which is what reads as build at
/// this size.
const Map<AvatarGender, List<String>> _bodies = {
  AvatarGender.masculine: [
    '..TTTTTTTT..', // broad shoulders
    '..TTTTTTTT..',
    '..TTTTTTTT..',
    '..PPPPPPPP..',
    '..PPP..PPP..', // legs
    '..BBB..BBB..',
  ],
  AvatarGender.feminine: [
    '...TTTTTT...',
    '..TTTTTTTT..',
    '...TTTTTT...', // waist
    '...PPPPPP...',
    '..PPP..PPP..',
    '..BBB..BBB..',
  ],
  AvatarGender.neutral: [
    '...TTTTTT...',
    '..TTTTTTTT..',
    '..TTTTTTTT..',
    '..PPPPPPPP..',
    '..PPP..PPP..',
    '..BBB..BBB..',
  ],
};

/// Hair is a full-height overlay so long styles can fall past the jaw.
/// Style follows the body — only colour is a player choice.
const Map<AvatarGender, List<String>> _hair = {
  // Cropped short, with a hint of sideburn.
  AvatarGender.masculine: [
    '............',
    '...HHHHHH...',
    '...HHHHHH...',
    '...H....H...',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // Long, falling past the jaw on both sides.
  AvatarGender.feminine: [
    '....HHHH....',
    '...HHHHHH...',
    '..HHHHHHHH..',
    '..HH....HH..',
    '..H......H..',
    '..H......H..',
    '..H......H..',
    '..HH....HH..',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
  // Mid length.
  AvatarGender.neutral: [
    '............',
    '...HHHHHH...',
    '..HHHHHHHH..',
    '..HH....HH..',
    '..H......H..',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
  ],
};

const int avatarWidth = 12;
const int avatarHeight = 14;

/// Frames of the player's walk cycle.
///
/// The sprite is front-facing and mirrored to face left, so a stride is
/// drawn as one leg swinging out to the side: A swings the left leg, B the
/// right, and [idle] is the feet-together contact frame between them.
enum AvatarPose { idle, strideA, strideB }

/// The bottom two body rows (legs, shoes) for each stride frame. The idle
/// frame is whatever the body itself authored.
const Map<AvatarPose, (String legs, String shoes)> _strides = {
  AvatarPose.strideA: ('.PPP...PPP..', '.BBB...BBB..'),
  AvatarPose.strideB: ('..PPP...PPP.', '..BBB...BBB.'),
};

/// Stacks head + body + hair into one 12x14 slot grid.
///
/// Order matters: hair goes on last so it sits over the outline of the head.
List<String> buildAvatarGrid(
  AvatarGender gender, {
  AvatarPose pose = AvatarPose.idle,
}) {
  final body = List<String>.from(_bodies[gender]!);
  final stride = _strides[pose];
  if (stride != null) {
    body[body.length - 2] = stride.$1;
    body[body.length - 1] = stride.$2;
  }
  final grid = <String>[
    // Three blank rows where the hair will land.
    '............',
    '............',
    '............',
    ..._head,
    ...body,
  ];

  return _overlay(grid, _hair[gender]!);
}

List<String> _overlay(List<String> base, List<String> over) {
  final rows = <String>[];
  for (var y = 0; y < base.length; y++) {
    final under = base[y];
    final on = y < over.length ? over[y] : '';
    final buffer = StringBuffer();
    for (var x = 0; x < under.length; x++) {
      final top = x < on.length ? on[x] : '.';
      buffer.write(top == '.' ? under[x] : top);
    }
    rows.add(buffer.toString());
  }
  return rows;
}

/// Turns the player's choices into the colour table the painter needs.
Map<String, Color> avatarLegend(AvatarConfig config) => {
      'K': Palette.ink,
      'S': AvatarConfig.skin,
      'E': Palette.ink,
      'H': config.hair.colour,
      'T': config.shirt.colour,
      'P': config.trousers.colour,
      'B': config.shoes.colour,
      // Cosmetic overlays are authored in the world palette, so those letters
      // have to keep working on top of an avatar.
      'W': Palette.white,
      'G': Palette.gray,
      'g': Palette.grayShade,
      'Y': Palette.lemon,
      'y': Palette.lemonShade,
      'L': Palette.lemonLit,
      'k': Palette.inkSoft,
    };
