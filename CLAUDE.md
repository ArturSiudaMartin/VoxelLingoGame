# Voxel Lingo

Flutter app, published to real phones. The owner also edits it by hand, so
`README.md` and `docs/EDITING.md` need to stay true when a workflow changes.

## Commands

- Analyze: `flutter analyze`
- Test: `flutter test`, or one file: `flutter test test/content_test.dart`
- Before a release or merge, the full suite has to pass 10 times in a row.
- Release: `dart run tool/release.dart "notes"`. It pushes and publishes to
  users, so run it only when asked. `--dry-run` is safe.
- Format only the files you changed. Many files predate the current
  `dart format` style, and reformatting them buries the real diff.

## Not obvious from the code

- Published builds are signed with this PC's debug keystore. Changing the
  signing config or `applicationId` makes phones refuse updates.
- Per-ABI APKs report `abi * 1000 + build` as their version code;
  `InstalledApp.buildFromVersionCode` undoes that.
- `releasesRepository` is public and read without a token. No token goes in
  the app.
- The phone's database is the main copy. `CloudSave.merge` combines it with the
  online one and must never lose progress, on either side.
- `firestore.rules` does nothing until the owner pastes it into the Firebase
  console, so say so when it changes.
- A conversation file loads only if it is listed in its course's
  `manifest.json`.
- `assets/art/` is bundled whole, so keep notes and scratch files out of it.
- Widget tests stub `HttpClient` to return 400. For a real local server, see
  `_RealHttp` in `test/updater_test.dart`.

## Design decisions

- Corrections are shown by example, never by saying "wrong". There is no
  red/green right/wrong anywhere.
- Text stays hidden until the learner asks for it.
- Each character has one installed voice; pitch stays within 0.9–1.1, because
  more sounds robotic.
- Characters and scenery are blocky; the UI around them is soft.
- Every screen fits from 320 px wide to desktop (`test/screens_test.dart`).
