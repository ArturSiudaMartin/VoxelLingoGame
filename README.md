# Voxel Lingo

## **In Early Stage Development**

Learn to speak a language by walking real streets and talking to the people
you meet. Audio-first: the people speak, you answer out loud, and text is
there only when you ask for it.

Runs on **Android, iOS and the web** from one Flutter codebase.

## Run it

```
flutter pub get
flutter run                  # a connected phone or emulator
flutter run -d chrome        # the web build
```

On the web, accounts last only for the browser tab (there's no SQLite in
the browser), and microphone support depends on the browser.

## Test it

```
flutter analyze
flutter test
```

`test/screens_test.dart` pumps every screen at five sizes, from a 320 px
phone to a desktop browser, and fails on any layout overflow.

## Release builds

```
flutter build apk --release --obfuscate --split-debug-info=build/symbols
flutter build ipa --release --obfuscate --split-debug-info=build/symbols
flutter build web --release
```

When hosting the web build, send the same Content-Security-Policy as
`web/index.html` as a real header, plus `X-Content-Type-Options: nosniff`
and `frame-ancestors 'none'`.

## Languages

| Language | Starter city | Other cities | Paths |
|---|---|---|---|
| Spanish | Madrid | Barcelona, Valencia | Travel, Food |
| Swedish | Stockholm | Göteborg, Malmö | Travel, Fika & Food |
| German | Coming soon | | |

Each course is a folder under `assets/content/<code>/`: `world.json` (cities,
stations, cast), `exam.json` (the beginner check), `glossary.json`, and one
JSON file per conversation. Badges for every course live in
`assets/content/common/badges.json`, tagged with their `language`. Adding a
course means adding a folder, its badges, a `LearningLanguage` entry and a
`CountryGeography` (map outline, cities, landmarks). `test/content_test.dart`
checks every course the same way.

Progress is one record per learner. Switching language in Settings parks the
current course's level and beginner check and restores (or starts) the
other's.

## In-app updates (Android)

Settings → **App updates** checks the latest release of the public releases
repository named in `lib/services/update/update_config.dart`. An update under
60 MB downloads inside the app, is checked against the sha256 digest GitHub
publishes for it, and is handed to Android's installer, which asks the person
to confirm. A bigger one gets a link to the release page instead.

To publish an update:

1. Bump `version:` in `pubspec.yaml` (the `+build` number must go up).
2. `flutter build apk --release --split-per-abi`
3. Create a release tagged `v<version>+<build>` (e.g. `v1.1.0+2`) in the
   releases repository and attach `app-arm64-v8a-release.apk`.

Android only installs an update signed with the same key as the installed
app, so always build releases on the same machine (or with the same keystore).

## Where things live

| Folder | What's in it |
|---|---|
| `lib/features/` | Screens: auth, onboarding, map, street, conversation, profile, settings |
| `lib/engine/` | The conversation engine (speak → listen → judge → branch) |
| `lib/services/` | Speech (voice casting), judging, auth (hashing, throttling), progression |
| `lib/theme/` | The "soft voxel" palette and theme |
| `lib/widgets/` | Shared UI: buttons, cards, mic, cues, sprites, backgrounds |
| `assets/content/` | All dialogue, the world, badges and the exam, as JSON |
| `docs/FABLE_REDESIGN_PLAN.md` | The redesign: what was found, what changed, security, tests |
