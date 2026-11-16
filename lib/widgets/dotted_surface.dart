import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// The app's default page surface: soft yellow, dotted with small black dots.
///
/// Replaces the flat near-white backgrounds, which read as blank. The dots are
/// deliberately small and widely spaced — enough to give the page texture,
/// never enough to compete with text sitting on it. Contrast against ink text
/// is barely touched (the dots cover well under a tenth of the area), so this
/// is decoration that costs nothing in readability.
class DottedSurface extends StatelessWidget {
  const DottedSurface({
    super.key,
    this.child,
    this.colour = Palette.cream,
    this.dotColour = Palette.lemonShade,
    this.spacing = 30,
    this.dotRadius = 1.8,
    this.dotOpacity = 0.16,
  });

  final Widget? child;
  final Color colour;
  final Color dotColour;
  final double spacing;
  final double dotRadius;
  final double dotOpacity;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DotPainter(
        colour: colour,
        dotColour: dotColour.withValues(alpha: dotOpacity),
        spacing: spacing,
        dotRadius: dotRadius,
      ),
      child: child == null ? const SizedBox.expand() : SizedBox.expand(child: child),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.colour,
    required this.dotColour,
    required this.spacing,
    required this.dotRadius,
  });

  final Color colour;
  final Color dotColour;
  final double spacing;
  final double dotRadius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colour);

    final dot = Paint()..color = dotColour;
    // Offset every other row by half a step, so the dots read as a scatter
    // rather than a grid of lines.
    var row = 0;
    for (var y = spacing / 2; y < size.height + spacing; y += spacing) {
      final inset = row.isEven ? 0.0 : spacing / 2;
      for (var x = inset + spacing / 2; x < size.width + spacing; x += spacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, dot);
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.colour != colour ||
      old.dotColour != dotColour ||
      old.spacing != spacing ||
      old.dotRadius != dotRadius;
}

/// A [Scaffold] on the dotted surface.
///
/// Use instead of setting `backgroundColor` when a screen would otherwise be
/// a blank page.
class DottedScaffold extends StatelessWidget {
  const DottedScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: DottedSurface()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: body,
          floatingActionButton: floatingActionButton,
          floatingActionButtonLocation: floatingActionButtonLocation,
        ),
      ],
    );
  }
}
