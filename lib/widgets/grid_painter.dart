import 'package:flutter/material.dart';

import '../art/voxel_palette.dart';

/// Draws a text-grid sprite as chunky blocks.
///
/// Each cell gets a lighter top edge and a darker bottom edge, which is what
/// sells the "2D drawn to look like voxels" effect without any real 3D.
///
/// The [legend] is injectable so the same painter can render world sprites
/// (fixed palette) and player avatars (colours chosen at runtime).
class VoxelGridPainter extends CustomPainter {
  const VoxelGridPainter(
    this.rows, {
    this.bevel = true,
    this.legend,
    this.silhouette = false,
  });

  final List<String> rows;
  final bool bevel;
  final Map<String, Color>? legend;

  /// Stroke a single outline around the whole shape instead of expecting the
  /// grid to spell one out in cells.
  ///
  /// Drawing the outline as cells costs a full cell of width per side, which
  /// on a 12-wide character is a twelfth of the body — enough to swamp the
  /// colours. Stroking the silhouette gives a crisp edge at any thickness.
  final bool silhouette;

  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;
    final palette = legend ?? voxelLegend;
    final cols = rows.first.length;
    final cell = size.width / cols;
    final paint = Paint()..isAntiAlias = false;

    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length && x < cols; x++) {
        final ch = row[x];
        if (ch == voxelEmpty) continue;
        final color = palette[ch];
        if (color == null) continue;

        final rect = Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5);
        paint.color = color;
        canvas.drawRect(rect, paint);

        if (!bevel || cell < 3) continue;
        // Subtle: at large cell sizes a strong bevel turns a flat shirt into
        // venetian blinds.
        final edge = cell * 0.16;
        paint.color = Colors.white.withValues(alpha: 0.10);
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, edge), paint);
        paint.color = Colors.black.withValues(alpha: 0.09);
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.bottom - edge, rect.width, edge),
          paint,
        );
      }
    }

    if (silhouette) _strokeSilhouette(canvas, cell, palette);
  }

  bool _filled(int x, int y, Map<String, Color> palette) {
    if (y < 0 || y >= rows.length) return false;
    final row = rows[y];
    if (x < 0 || x >= row.length) return false;
    final ch = row[x];
    return ch != voxelEmpty && palette.containsKey(ch);
  }

  /// Draws ink along every edge where a filled cell meets empty space.
  void _strokeSilhouette(Canvas canvas, double cell, Map<String, Color> palette) {
    final stroke = Paint()
      ..color = const Color(0xFF15161A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (cell * 0.22).clamp(1.0, 4.0)
      ..strokeCap = StrokeCap.square
      ..isAntiAlias = false;

    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        if (!_filled(x, y, palette)) continue;
        final left = x * cell;
        final top = y * cell;
        final right = left + cell;
        final bottom = top + cell;

        if (!_filled(x, y - 1, palette)) {
          canvas.drawLine(Offset(left, top), Offset(right, top), stroke);
        }
        if (!_filled(x, y + 1, palette)) {
          canvas.drawLine(Offset(left, bottom), Offset(right, bottom), stroke);
        }
        if (!_filled(x - 1, y, palette)) {
          canvas.drawLine(Offset(left, top), Offset(left, bottom), stroke);
        }
        if (!_filled(x + 1, y, palette)) {
          canvas.drawLine(Offset(right, top), Offset(right, bottom), stroke);
        }
      }
    }
  }

  /// Fills [rows] into [target] as flat blocks, no bevel: for icons drawn
  /// straight onto another painter's canvas, e.g. landmarks on the map.
  static void paintRows(
    Canvas canvas,
    List<String> rows,
    Rect target, {
    Map<String, Color>? legend,
  }) {
    if (rows.isEmpty) return;
    final palette = legend ?? voxelLegend;
    final cols = rows.first.length;
    final cell = target.width / cols;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length && x < cols; x++) {
        final color = palette[row[x]];
        if (row[x] == voxelEmpty || color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(target.left + x * cell, target.top + y * cell, cell + 0.3, cell + 0.3),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(VoxelGridPainter old) =>
      old.rows != rows || old.bevel != bevel || old.legend != legend;
}
