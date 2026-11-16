# Voxel Lingo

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
