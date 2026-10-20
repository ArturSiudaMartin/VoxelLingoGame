# Recovery notes (2026-10-20)

The original project was lost with the old laptop. This folder was rebuilt
from the **debug build installed on the phone** (`com.voxellingo.voxel_lingo`,
v1.0.0, last installed 2026-09-06).

## Recovered exactly

- **All Dart code** (`lib/`, 76 files): debug builds embed the full source
  text, comments included, in `kernel_blob.bin`.
- **All assets** (`assets/`): Higgsfield character art, player masks,
  conversation JSON, exam, glossary, world map, badges, cosmetics.
- **Launcher icon** (`android/app/src/main/res/mipmap-*`).
- **Android permissions/queries** (`android/app/src/main/AndroidManifest.xml`).

## Reconstructed (close to the original, not byte-identical)

- `pubspec.yaml`: package versions taken from the build.
- `.gitignore`.

## Not recoverable (never shipped in the app)

- `test/` (any unit/widget tests)
- `tool/process_sprites.py` (sprite clean-up script mentioned in `assets/art/README.md`)
- Original `CLAUDE.md`, Gradle files, iOS folder, git history.

## Getting it building again

1. Install Flutter (stable) and point Android Studio at it.
2. In this folder, regenerate the missing platform files. Existing files
   (`lib/`, the manifest, icons) are left alone:

   ```
   flutter create --project-name voxel_lingo --org com.voxellingo --platforms android,ios .
   flutter pub get
   flutter run
   ```

The raw APK and the untouched extraction are kept in
`Documents\VoxelLingo-recovery\`.
