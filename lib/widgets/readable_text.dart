import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// Text that stays legible on top of artwork.
///
/// Headings on the sign-in and language screens sit directly on the globe,
/// which is dark blue in places and near-white in others — so any single ink
/// colour was unreadable against half of it. A mid-grey doesn't fix that; it
/// just becomes equally mediocre against both.
///
/// The halo is built from shadows ringing the glyphs rather than a second
/// stacked [Text]. Stacking would duplicate the string in the widget tree,
/// which makes a screen reader announce every heading twice — and it broke
/// every `find.text` in the tests, which was the clue.
class ReadableText extends StatelessWidget {
  const ReadableText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.center,
    this.onDark = false,
    this.haloWidth,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  /// Flips the pairing: white glyphs with an ink halo, for use over
  /// consistently dark artwork.
  final bool onDark;

  /// Defaults to a share of the font size, which keeps the halo in proportion
  /// when the system font scale is raised.
  final double? haloWidth;

  @override
  Widget build(BuildContext context) {
    final base = style ?? const TextStyle(fontSize: 20, fontWeight: FontWeight.w900);
    final fontSize = base.fontSize ?? 20;
    final stroke = haloWidth ?? (fontSize * 0.30);

    final fill = onDark ? Palette.white : Palette.ink;
    final halo = onDark ? Palette.ink : Palette.white;

    return Text(
      text,
      textAlign: textAlign,
      style: base.copyWith(
        color: fill,
        shadows: _ring(halo, stroke),
      ),
    );
  }

  /// Eight shadows around the glyph, which reads as a solid outline at the
  /// heavy weights this app uses. Doubling up the cardinal directions keeps
  /// the ring even where the diagonals thin out.
  static List<Shadow> _ring(Color colour, double radius) {
    const directions = <Offset>[
      Offset(-1, 0), Offset(1, 0), Offset(0, -1), Offset(0, 1),
      Offset(-0.7, -0.7), Offset(0.7, -0.7),
      Offset(-0.7, 0.7), Offset(0.7, 0.7),
    ];
    return [
      for (final direction in directions)
        Shadow(
          color: colour,
          offset: direction * radius,
          blurRadius: radius * 0.6,
        ),
      // A second, tighter pass so thin strokes in the glyphs don't let the
      // background bleed through.
      for (final direction in directions)
        Shadow(
          color: colour,
          offset: direction * (radius * 0.5),
          blurRadius: radius * 0.4,
        ),
    ];
  }
}
