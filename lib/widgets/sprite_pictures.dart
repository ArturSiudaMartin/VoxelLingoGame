import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../art/voxel_palette.dart';

/// Voxel sprites recorded once, then stamped.
///
/// A sprite is a text grid, and drawing one block by block costs a
/// `drawRect` per filled cell — a cathedral is over a thousand. Done every
/// frame for every landmark, lamp and tree on a street, that was most of
/// the walk's cost. Recording each grid once into a [ui.Picture] at one unit
/// per cell turns every later draw into a single scaled `drawPicture`.
///
/// Keyed by the grid's identity: the art is all `const`, so the same list
/// object always means the same sprite.
class SpritePictures {
  SpritePictures._();

  static final Map<List<String>, ui.Picture> _cache = Map.identity();
  static final Map<(List<String>, Map<String, Color>), ui.Picture> _legendCache = {};

  /// Draws [rows] filling [target].
  static void draw(
    Canvas canvas,
    List<String> rows,
    Rect target, {
    Map<String, Color>? legend,
    bool flipX = false,
  }) {
    if (rows.isEmpty || target.isEmpty) return;
    final picture = legend == null
        ? _cache.putIfAbsent(rows, () => _record(rows, voxelLegend))
        : _legendCache.putIfAbsent((rows, legend), () => _record(rows, legend));
    final cols = rows.first.length;
    canvas.save();
    if (flipX) {
      canvas.translate(target.right, target.top);
      canvas.scale(-target.width / cols, target.height / rows.length);
    } else {
      canvas.translate(target.left, target.top);
      canvas.scale(target.width / cols, target.height / rows.length);
    }
    canvas.drawPicture(picture);
    canvas.restore();
  }

  static ui.Picture _record(List<String> rows, Map<String, Color> legend) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final ch = row[x];
        if (ch == voxelEmpty) continue;
        final colour = legend[ch];
        if (colour == null) continue;
        paint.color = colour;
        // A hair of overlap so scaled cells never show seams between them.
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1.04, 1.04), paint);
      }
    }
    return recorder.endRecording();
  }
}
