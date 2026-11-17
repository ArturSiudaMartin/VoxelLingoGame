# Fable redesign (`fable-to-do` branch)

A ground-up redesign with full creative freedom, plus fixes for robotic
speech, layouts that fit every screen, security hardening and a much larger
test suite. Everything lives on `fable-to-do`; `main` is untouched, so any
part can be kept, changed or thrown away.

Inspiration: language apps (Duolingo's lipped buttons and streaks, Speak and
Praktika's character-led conversations and hint chips, Babbel's calm
cards), third-person adventure games (over-the-shoulder camera, quest
tracker, overworld map with a travel route, talk prompts over NPCs, RPG
dialogue boxes) and first-person games (eye-level camera toggle).

---

## 1. What the review found

Every file in `lib/` was read. Highlights:

### Look and feel
* 3 px pure-black outlines and hard black block shadows on every surface.
* `#FFE44D` lemon against `#15161A` near-black: the harshest pairing there is.
* Almost all text at weight 900, so nothing stands out from anything else.
* Labels in the character creator sat directly on the green map.
* Big empty areas: under the sign-in form, and around the speaker in a
  conversation.

### Speech (why it sounded robotic)
* Characters were told apart by **pitch-shifting one voice** (women at
  1.2–1.25×), which gives the chipmunk/robot sound.
* Beginners heard speech at **about 60% of natural speed** (0.30 on a scale
  where 0.5 is natural), which stretches vowels and flattens intonation.
* Corrections were **chopped into three separate utterances**, with a pitch
  jump on the middle one.
* The phone's better voices were never chosen.

### Movement
Walking was forward only, started and stopped instantly, had sliding feet
(stride driven by time, not distance), and was fiddly to stop in front of
someone. The "Talk to…" prompt sat far from the person, and the route bar
couldn't be tapped.

### Efficiency
* The street rebuilt the whole screen 60 times a second.
* Landmarks were drawn block by block every frame (thousands of `drawRect`
  calls).
* The globe ran a point-in-polygon test on every tile, every frame.
* The text normaliser built a new `RegExp` for every character.
* Password hashing ran on the UI thread, freezing the sign-in button.
* The settings slider wrote to the database on every drag tick.
* There were duplicate painters and a dead Hero hook-up.

### Gaps
* **iOS would crash on first mic use:** there was no
  `NSMicrophoneUsageDescription` or `NSSpeechRecognitionUsageDescription`.
* Android allowed backups of the account database.
* There was no web target.

---

## 2. What changed

### Design system: "soft voxel"
* **Nunito**, bundled (SIL OFL, see `assets/fonts/OFL.txt`): rounded letters to match the soft UI, the same on every platform.
Characters and places stay blocky; the UI around them is soft.
* **Palette:** butter `#FFD65C`, cream `#FFF8EC`, warm charcoal `#2F2B3A`
  (12.9:1 on cream), soft ink `#6A6475` (5.3:1), sage land, powder sea,
  peach for "next / your turn", and lilac for "locked". There's still no
  red/green right/wrong.
* **Depth from soft, warm shadows**, not outlines. Buttons sit on a lip of
  their own darker colour that squashes when pressed. Corners are 16–28 px.
* **Scenery uses a soft palette** (warm greys instead of black blocks);
  people keep their own colours, so they stand out.

### Speech
* `VoiceCaster` gives each character a **real installed voice**, matched
  to the gender the content implies, spread across the available voices,
  stable per character, and preferring offline voices. Pitch stays within
  0.9–1.1.
* Pace is a **multiple of natural speed** (0.75–1.15). Old settings are
  migrated, and beginners now start at 0.84×, not about 0.6×.
* Each line is said in **one breath**. A corrected word gets a comma beat,
  not a separate utterance. A 260 ms "breath" sits between consecutive
  lines.
* Settings has a **Hear a sample** button.

### Conversation screen (no more empty space)
* The speaker stands **in their place**: sky, skyline, the landmark behind
  them and paving underfoot.
* A **mission tracker** shows the conversation's goal and progress dots.
* An **RPG dialogue box** has a name tab. With text off it shows a voice
  wave and a "Show text" peek for one line.
* A **hint card** shows a full example answer, with a button to hear it.
* Mic states: breathing, listening rings, a "they're talking" wave and
  "thinking" dots. No more hourglass.
* There's a light haptic when it's your turn, the log sits in a pull-up
  sheet, and the result card shows stars, a hints count and rewards.

### Street (third-person adventure)
* **Momentum.** Walking goes both ways (hold buttons or drag), and
  **tap-to-travel** works from the route dots or the scene.
* **Go to *next person*** button.
* **Magnet stop** in front of people.
* **First/third-person camera** toggle.
* A **quest tracker** with a distance to the next person.
* **Speech bubble** over whoever's in reach, and they **hop** when they
  notice you.
* Stride driven by distance, and reduce-motion respected.
* Efficiency: a `ValueNotifier` repaints only the canvas, sprites are
  recorded once as `ui.Picture`s, text layouts are cached, and the
  per-stop looks are built only when something changes.

### Map (overworld)
* Sea, sage land and a dashed **travel route** that fills in as cities
  unlock.
* **Pins with progress rings**, and your character standing by the
  selected city.
* A **city card** that explains locks in place.
* A **daily streak**, stars and badges.
* Wide screens put the card beside the map.

### Every other screen
* **Sign-in:** the globe as a hero illustration, and the form as a sheet
  from the bottom edge (side by side on wide screens). It has a mode
  switch, show/hide password and autofill hints.
* **Onboarding:** readable widths, and no text on busy art.
* **Character creator:** controls on one card, and round swatches that wrap.
* **Exam, profile** (badge grid, wardrobe), **settings**, **station sheet**
  and **splash** are all restyled.
* **Responsive everywhere:** `ReadableWidth` caps column content, and
  `Breakpoints.wide` (760 px) switches to side-by-side layouts.

---

## 3. Security

Measured against the vulnerability classes AI-written code most often gets
wrong (Endor Labs, Cloud Security Alliance, and Veracode/CodeRabbit figures)
and the OWASP Mobile Top 10 (2024):

| # | Gap | Status in this app |
|---|-----|--------------------|
| 1 | Hard-coded secrets / API keys | None in the code. `.gitignore` covers `key.properties`, keystores and `local.properties`. |
| 2 | Weak password hashing | **Fixed:** PBKDF2-SHA256 at 150,000 rounds (was 12,000), versioned so it can be raised again. Old hashes are upgraded on sign-in. |
| 3 | Hashing on the UI thread | **Fixed:** runs in a background isolate. |
| 4 | Timing leaks in comparison | **Fixed:** constant-time compare. |
| 5 | Brute-force guessing | **Added:** escalating lockout after 5 wrong attempts per email. |
| 6 | Account enumeration by timing | **Fixed:** an unknown email costs the same hashing time as a wrong password, with the same message. |
| 7 | Account enumeration by message | Sign-in uses one generic message. Sign-up still says an email is taken (accepted for a device-local app). |
| 8 | Missing input validation | **Added:** email ≤ 254, password 8–128, name ≤ 40 with control and bidi characters stripped. |
| 9 | Unbounded input (DoS) | **Added:** password cap, and long answers are tested to normalise quickly. |
| 10 | SQL injection | Every query is parameterised. The one `rawQuery` uses `?` placeholders. |
| 11 | Raw errors shown to users | **Fixed:** the sign-in screen no longer shows `$e` (paths/SQL). Details go to the debug log only. |
| 12 | Sensitive data in logs | Only content ids and asset errors are logged, and only in debug builds. |
| 13 | Insecure backup of local data | **Fixed:** `allowBackup=false` plus data-extraction rules that exclude the database. |
| 14 | Cleartext traffic | **Fixed:** `usesCleartextTraffic=false`. iOS ATS stays at its secure default. |
| 15 | Missing platform permission strings | **Fixed:** iOS microphone and speech-recognition descriptions (it would have crashed). |
| 16 | Over-broad permissions | Only `INTERNET` and `RECORD_AUDIO`. The microphone is marked optional. |
| 17 | Web XSS / injection | **Added:** a Content-Security-Policy (`object-src 'none'`, `form-action 'none'`, restricted script origins) and `no-referrer`. Flutter renders to canvas, with no HTML injection surface. |
| 18 | Supply chain / hallucinated packages | No new dependencies. The lockfile was restored when `flutter create` tried to bump it. |
| 19 | Hidden Unicode in source | Caught by the analyser twice during this work, and fixed with escapes. |
| 20 | Corrupt stored data locking users out | **Fixed:** bad JSON in a profile column falls back to defaults. A duplicate-email race is caught by the UNIQUE constraint. |

Still open, and deliberately so: real Google/Apple sign-in, encrypting the
SQLite file (needs `sqlcipher`), release-build obfuscation (`flutter build
--obfuscate --split-debug-info=…`) and server-side headers when hosting the
web build.

---

## 4. Testing

The suite grew from 26 to **126 tests**:
* `voice_casting_test`: voice reading, casting, pitch bounds, line
  preparation.
* `street_walker_test`: momentum, both directions, arrival, magnet, bounds,
  dropped frames.
* `security_test`: an RFC 7914 PBKDF2 vector, salts, legacy upgrade,
  constant time, throttle, enumeration, input limits, name cleaning.
* `engine_test`: the full intro conversation through the real engine and
  judge, slips, hints, getting unstuck, absurd input.
* `models_test`: streaks, pace migration, the normaliser.
* `screens_test`: **every screen at 5 sizes** (320×568 phone to 1440×900
  desktop). Any overflow or exception fails. It found two real overflows,
  which are now fixed.
* The existing content, layout, theme and smoke tests.

The whole suite is run 10 times in a row and must pass every time.
