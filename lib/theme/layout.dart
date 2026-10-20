import 'package:flutter/material.dart';

/// Screen-relative sizing.
///
/// The first cut of the UI used fixed pixel sizes tuned on one phone, which
/// overflowed on short screens and looked lost on tall ones. Everything that
/// needs to scale now asks this instead.
///
/// Sizes derive from the *height available to the app* rather than the raw
/// screen, so a device with a tall notch or a visible keyboard shrinks the
/// artwork instead of pushing controls off the bottom.
class Layout {
  Layout._(this.size, this.textScale);

  factory Layout.of(BuildContext context) {
    final media = MediaQuery.of(context);
    return Layout._(
      // Padding is what the system bars and notch take away.
      Size(
        media.size.width - media.padding.horizontal,
        media.size.height - media.padding.vertical,
      ),
      media.textScaler.scale(1),
    );
  }

  /// Builds one directly, for tests of the sizing rules themselves.
  factory Layout.forTest({required Size size, double textScale = 1.0}) =>
      Layout._(size, textScale);

  final Size size;

  /// The user's font-size preference, as a multiplier. Layouts shrink their
  /// artwork when it's raised so that larger text has somewhere to go —
  /// scaling the picture is far better than clipping the words.
  final double textScale;

  /// Reference phone: a 6.1" device in portrait, which is what the screens
  /// were designed against.
  static const Size _reference = Size(390, 844);

  bool get isShort => size.height < 700;

  bool get isNarrow => size.width < 360;

  /// How much bigger or smaller this screen is than the reference, driven by
  /// the tighter of the two axes so nothing ever grows out of view.
  double get scale {
    final byWidth = size.width / _reference.width;
    final byHeight = size.height / _reference.height;
    final raw = byWidth < byHeight ? byWidth : byHeight;
    // Clamped: below 0.75 controls stop being tappable, above 1.25 the art
    // starts to look like a tablet mock-up.
    return raw.clamp(0.75, 1.25);
  }

  /// Scales a design-time size to this screen, then gives back some room when
  /// the user has asked for larger text.
  double s(double designValue) {
    final textPressure = (textScale - 1).clamp(0.0, 1.0);
    return designValue * scale * (1 - 0.25 * textPressure);
  }

  /// A fraction of the available height, for things that should always take
  /// the same share of the screen (the avatar stage, mainly).
  double heightFraction(double fraction, {double min = 0, double? max}) {
    final value = size.height * fraction;
    if (max != null && value > max) return max;
    return value < min ? min : value;
  }

  /// Standard page padding.
  EdgeInsets get pagePadding => EdgeInsets.symmetric(
        horizontal: s(20),
        vertical: s(16),
      );
}
