import 'package:flutter/material.dart';

/// Screen-size helpers shared by every page, so phones, tablets and the web
/// all get a layout made for them rather than a phone layout stretched wide.
class Breakpoints {
  const Breakpoints._();

  /// Above this, content that reads best as a column is capped and centred.
  static const double readable = 520;

  /// Above this, pages may go side by side (map + card, art + form).
  static const double wide = 760;

  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wide;

  /// Above this, a form and an illustration can share the screen without
  /// either being squeezed.
  static const double spacious = 980;

  static bool isSpacious(BuildContext context) => MediaQuery.sizeOf(context).width >= spacious;
}

/// Caps [child] at a readable width and centres it. On a phone it's a no-op;
/// on a tablet or desktop browser it stops forms and lists stretching into
/// long lines with acres of empty space either side.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = Breakpoints.readable});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
