# Voxel Lingo

## **In Early Stage Development**

Learn to speak a language by walking real streets and talking to the people
you meet. Audio-first: they speak, you answer out loud, and text appears only
when you ask for it. One Flutter codebase for Android, iOS and the web.

| Course | Cities | Paths |
|---|---|---|
| Spanish | Madrid, Barcelona, Valencia | Travel, Food |
| Swedish | Stockholm, Göteborg, Malmö | Travel, Fika & Food |
| German | Coming soon | |

## Everyday commands

Run these from the project folder.

| To | Run |
|---|---|
| Fetch packages (first time) | `flutter pub get` |
| Try the app in a browser | `flutter run -d chrome` |
| Try it on a connected phone | `flutter run` |
| Check your content edits | `flutter test test/content_test.dart` |
| Check everything | `flutter analyze` then `flutter test` |
| Publish an update | `dart run tool/release.dart "What changed"` |

While `flutter run` is going, press `r` to see a code change and `R` after
changing content or art. In a browser, accounts last only as long as the tab.

## Changing things

[docs/EDITING.md](docs/EDITING.md) has step-by-step instructions for
conversations and words, characters, and screens and colours.

| Folder | What's in it |
|---|---|
| `assets/content/` | Every word in the app: dialogue, cities, exams, glossaries, badges |
| `assets/art/` | Character pictures |
| `lib/features/` | Screens, one folder each |
| `lib/widgets/`, `lib/theme/` | Shared buttons and cards; colours and fonts |
| `lib/engine/`, `lib/services/` | How a conversation runs; speech, answer checking, accounts, updates |
| `lib/data/` | Loading content, saving progress |
| `lib/art/` | Character, icon and scenery drawings made in code |
| `test/`, `tool/` | Checks; the release and character-drawing scripts |

## Publishing an update

Commit your work on `main`, then:

```powershell
dart run tool/release.dart "What changed"
```

It raises the version, runs every check, builds the app, pushes, and publishes
to the [releases repository](https://github.com/ArturSiudaMartin/voxel_lingo-releases).
Phones then offer it in Settings → App updates. Add `--dry-run` to do
everything except push and publish, or a version such as `1.2.0` at the end to
choose the number.

**Back up `C:\Users\<you>\.android\debug.keystore`** somewhere private. Every
release is signed with it. Without it, phones refuse the update, and people
have to uninstall and lose their progress.

## Google sign-in

[docs/GOOGLE_SIGN_IN.md](docs/GOOGLE_SIGN_IN.md) covers setting up Firebase, what
is stored online, and what to check if it stops working.

## Web and iOS builds

`flutter build web --release` and `flutter build ipa --release` (the second
needs a Mac). When hosting the web build, send the Content-Security-Policy in
`web/index.html` as a real header, plus `X-Content-Type-Options: nosniff` and
`frame-ancestors 'none'`.
