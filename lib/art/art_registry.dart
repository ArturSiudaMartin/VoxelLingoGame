import 'package:flutter/services.dart';

/// Knows which generated art files are actually bundled.
///
/// The app ships with code-drawn voxel sprites so it looks right out of the
/// box. If you later generate proper art, save it as
/// `assets/art/<key>.png` (key = the character/prop key used in content JSON),
/// list the folder in pubspec.yaml, and every sprite with that key switches to
/// the image automatically. Mixing is fine — unmatched keys stay painted.
class ArtRegistry {
  ArtRegistry._(this._available);

  final Set<String> _available;

  static ArtRegistry? _instance;

  static ArtRegistry get instance => _instance ?? ArtRegistry._(const {});

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest
          .listAssets()
          .where((path) => path.startsWith('assets/art/') && path.endsWith('.png'))
          .toSet();
      _instance = ArtRegistry._(assets);
    } catch (_) {
      // No manifest (unit tests) — fall back to painted sprites only.
      _instance = ArtRegistry._(const {});
    }
  }

  /// Pretend these `assets/art/...png` paths are bundled. For tests and the
  /// preview renderer, which read the art straight off disk rather than
  /// from an asset manifest.
  static void install(Set<String> paths) => _instance = ArtRegistry._(paths);

  /// Returns the asset path for [key], or null if nothing was generated.
  String? pathFor(String key) {
    final path = 'assets/art/$key.png';
    return _available.contains(path) ? path : null;
  }
}
