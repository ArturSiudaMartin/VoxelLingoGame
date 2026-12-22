/// The player drawn in the same generated art as the NPCs.
///
/// Every NPC is a generated voxel figure (`assets/art/<key>.png`), so a
/// player drawn from a 12x14 painted grid stood out as the one character
/// from a different game. The fix is to draw the player from the same kind
/// of art, but that art has to take the colours the learner picked.
///
/// So each body shape ships as two PNGs: the figure itself, with the shading
/// baked in, and a mask whose red channel says which part of the body each
/// pixel belongs to (see [AvatarRegion]). At runtime a sprite is
/// produced for a given [AvatarConfig] by keeping the shading of every pixel
/// and swapping its base colour for the chosen one. Skin and the face keep
/// their painted colour.
///
/// If the art isn't bundled the painted grid is used instead, exactly as
/// `VoxelSprite` falls back for an NPC without a PNG.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/models/avatar.dart';
import 'art_registry.dart';

/// Region ids in the red channel of the shipped `_mask.png` files, so
/// renumbering these means redrawing the masks. [fixed] is the face.
abstract final class AvatarRegion {
  static const int none = 0;
  static const int hair = 1;
  static const int skin = 2;
  static const int shirt = 3;
  static const int trousers = 4;
  static const int shoes = 5;
  static const int fixed = 6;
}

/// One body shape's decoded base art, ready to be recoloured.
class AvatarBase {
  AvatarBase._({
    required this.width,
    required this.height,
    required this.pixels,
    required this.regions,
    required this.figure,
    required this.faceTop,
    required this.shirtTop,
    required this.legTop,
    required this.reference,
  });

  final int width;
  final int height;

  /// RGBA, straight alpha.
  final Uint8List pixels;

  /// One region id per pixel.
  final Uint8List regions;

  /// Where the figure sits inside the square canvas, as fractions.
  final ui.Rect figure;

  /// Where the bands of the body start, as fractions of the canvas height.
  /// Cosmetics authored on the painted grid are placed by mapping that
  /// grid's bands onto these, so a hat lands on the hair and a badge on the
  /// shirt whatever the figure's proportions.
  final double faceTop;
  final double shirtTop;

  /// Top of the trousers: everything below it is legs, which is what the
  /// walk cycle moves.
  final double legTop;

  /// Reference luminance per region: the brightness that counts as "the
  /// colour itself", so lit faces take the chosen colour and shadows darken
  /// it.
  final Map<int, double> reference;

  static Future<AvatarBase> decode(ByteData base, ByteData mask) async {
    final image = await _decode(base);
    final regionsImage = await _decode(mask);
    if (regionsImage.width != image.width || regionsImage.height != image.height) {
      throw StateError('avatar mask is ${regionsImage.width}x${regionsImage.height}, '
          'figure is ${image.width}x${image.height}');
    }

    // Work at half the shipped 512: still over twice the size the sprite is
    // ever drawn at, and a quarter of the memory per cached colour
    // combination. Subsampled by picking pixels, never by resampling — a
    // blend of two region ids is a third, wrong, region.
    final factor = (image.width / 256).floor().clamp(1, 64);
    final width = image.width ~/ factor;
    final height = image.height ~/ factor;
    final pixels = _subsample(
      (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!,
      image.width,
      factor,
      width,
      height,
    );
    final maskPixels = _subsample(
      (await regionsImage.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!,
      image.width,
      factor,
      width,
      height,
    );
    image.dispose();
    regionsImage.dispose();

    final regions = Uint8List(width * height);
    final sums = <int, List<double>>{};
    int left = width, top = height, right = -1, bottom = -1;
    int faceTop = height, shirtTop = height, legTop = height;

    for (var i = 0; i < width * height; i++) {
      final alpha = pixels[i * 4 + 3];
      if (alpha < 8) continue;
      final region = maskPixels[i * 4 + 3] < 8 ? AvatarRegion.fixed : maskPixels[i * 4];
      regions[i] = region;
      final x = i % width, y = i ~/ width;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
      switch (region) {
        case AvatarRegion.skin || AvatarRegion.fixed when y < faceTop:
          faceTop = y;
        case AvatarRegion.shirt when y < shirtTop:
          shirtTop = y;
        case AvatarRegion.trousers || AvatarRegion.shoes when y < legTop:
          legTop = y;
      }
      sums.putIfAbsent(region, () => []).add(_luminance(pixels, i));
    }

    final reference = <int, double>{};
    for (final entry in sums.entries) {
      final values = entry.value..sort();
      // Upper quartile rather than the maximum: a few stray bright pixels
      // shouldn't make the whole shirt render as shadow.
      reference[entry.key] = values[(values.length * 0.75).floor().clamp(0, values.length - 1)];
    }

    return AvatarBase._(
      width: width,
      height: height,
      pixels: pixels,
      regions: regions,
      figure: ui.Rect.fromLTRB(
        left / width,
        top / height,
        (right + 1) / width,
        (bottom + 1) / height,
      ),
      faceTop: faceTop / height,
      shirtTop: shirtTop / height,
      legTop: legTop / height,
      reference: reference,
    );
  }

  static Future<ui.Image> _decode(ByteData data) async {
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  static Uint8List _subsample(ByteData source, int sourceWidth, int factor, int width, int height) {
    final out = Uint8List(width * height * 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final from = ((y * factor) * sourceWidth + x * factor) * 4;
        final to = (y * width + x) * 4;
        for (var c = 0; c < 4; c++) {
          out[to + c] = source.getUint8(from + c);
        }
      }
    }
    return out;
  }

  static double _luminance(Uint8List rgba, int i) =>
      0.299 * rgba[i * 4] + 0.587 * rgba[i * 4 + 1] + 0.114 * rgba[i * 4 + 2];

  /// The base with the learner's colours applied.
  Future<ui.Image> render(AvatarConfig config) {
    final out = Uint8List(width * height * 4);
    final colours = <int, ui.Color>{
      AvatarRegion.hair: config.hair.colour,
      AvatarRegion.shirt: config.shirt.colour,
      AvatarRegion.trousers: config.trousers.colour,
      AvatarRegion.shoes: config.shoes.colour,
    };

    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      final alpha = pixels[o + 3];
      if (alpha == 0) continue;
      final target = colours[regions[i]];
      if (target == null) {
        out[o] = pixels[o];
        out[o + 1] = pixels[o + 1];
        out[o + 2] = pixels[o + 2];
        out[o + 3] = alpha;
        continue;
      }
      final shade = _luminance(pixels, i) / (reference[regions[i]] ?? 200);
      out[o] = _shade(target.r, shade);
      out[o + 1] = _shade(target.g, shade);
      out[o + 2] = _shade(target.b, shade);
      out[o + 3] = alpha;
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(out, width, height, ui.PixelFormat.rgba8888, completer.complete);
    return completer.future;
  }

  /// Darkens with the shade below 1; above 1 lightens towards white, so a
  /// highlight on a black shirt still reads as a highlight rather than
  /// vanishing into the same black.
  static int _shade(double channel, double shade) {
    final value = shade <= 1
        ? channel * shade
        : channel + (1 - channel) * ((shade - 1) * 0.6).clamp(0.0, 1.0);
    return (value * 255).round().clamp(0, 255);
  }
}

/// Loads the bases and hands out recoloured sprites, cached per config.
class AvatarArt {
  AvatarArt._();

  static final Map<AvatarGender, AvatarBase> _bases = {};
  static final Map<String, ui.Image> _rendered = {};
  static final Map<String, Future<ui.Image>> _inFlight = {};

  /// Fires whenever a newly rendered sprite becomes available, so a widget
  /// showing the fallback can swap it in.
  static final ChangeNotifier changes = _Notifier();

  /// Art key per body shape. The unsuffixed `player` is the original base.
  static String keyFor(AvatarGender gender) => switch (gender) {
        AvatarGender.masculine => 'player',
        AvatarGender.feminine => 'player_feminine',
        AvatarGender.neutral => 'player_neutral',
      };

  /// Called once at startup, after [ArtRegistry.load].
  static Future<void> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    for (final gender in AvatarGender.values) {
      final key = keyFor(gender);
      final basePath = ArtRegistry.instance.pathFor(key);
      final maskPath = ArtRegistry.instance.pathFor('${key}_mask');
      if (basePath == null || maskPath == null) continue;
      try {
        _bases[gender] = await AvatarBase.decode(
          await assets.load(basePath),
          await assets.load(maskPath),
        );
      } catch (error) {
        debugPrint('avatar art for $gender failed to load: $error');
      }
    }
  }

  /// Whether generated art exists for this body. A body without its own
  /// base borrows another, so one shipped PNG is enough to leave the painted
  /// grid behind entirely.
  static bool available(AvatarGender gender) => baseFor(gender) != null;

  static AvatarBase? baseFor(AvatarGender gender) =>
      _bases[gender] ?? _bases[AvatarGender.masculine] ?? _bases.values.firstOrNull;

  /// The sprite for [config] if it's been rendered, otherwise null — and a
  /// render is started, with [changes] firing when it lands.
  static ui.Image? imageFor(AvatarConfig config) {
    final key = _key(config);
    final ready = _rendered[key];
    if (ready != null) return ready;
    final base = baseFor(config.gender);
    if (base == null) return null;
    _inFlight[key] ??= base.render(config).then((image) {
      _rendered[key] = image;
      _inFlight.remove(key);
      (changes as _Notifier).fire();
      return image;
    });
    return null;
  }

  /// Renders now, for callers that can wait (the creator warming the
  /// default look before it's shown).
  static Future<ui.Image?> prepare(AvatarConfig config) async {
    final ready = imageFor(config);
    if (ready != null) return ready;
    return _inFlight[_key(config)];
  }

  static String _key(AvatarConfig config) =>
      '${keyFor(config.gender)}|${config.hair.id}|${config.shirt.id}|'
      '${config.trousers.id}|${config.shoes.id}';

  /// Test hook: install a base directly.
  @visibleForTesting
  static void install(AvatarGender gender, AvatarBase base) => _bases[gender] = base;

  @visibleForTesting
  static void reset() {
    _bases.clear();
    _rendered.clear();
    _inFlight.clear();
  }
}

class _Notifier extends ChangeNotifier {
  void fire() => notifyListeners();
}
