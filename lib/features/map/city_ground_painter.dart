import 'package:flutter/material.dart';

import 'city_ground_art.dart';
import 'city_view_model.dart';

/// The ground the walkable city sits on, panned by the camera.
///
/// The drawing itself lives in [CityGroundArt], shared with the openable
/// map; this painter only decides which part of it is on screen. The ground
/// is recorded once and replayed, so panning costs a single picture draw
/// rather than a re-layout of every sign in the city.
class CityGroundPainter extends CustomPainter {
  const CityGroundPainter({required this.geometry, required this.camera});

  final CityGeometry geometry;
  final Offset camera;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(-camera.dx, -camera.dy);
    canvas.drawPicture(CityGroundArt.pictureFor(geometry, detailed: true));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CityGroundPainter old) =>
      old.camera != camera || old.geometry != geometry;
}
