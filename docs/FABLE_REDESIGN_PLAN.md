# Fable redesign plan (`fable-to-do` branch)

Goal: keep the voxel identity of the characters and places, but make the
app feel softer, warmer and easier to move around in. The street and the map
get the most attention, because that's where the learner spends their time
between conversations.

Everything here lives on the `fable-to-do` branch. `main` is untouched, so
any part can be kept, changed or thrown away.

---

## 1. What the review found

### Look and feel

| Where | Problem |
| --- | --- |
| Everywhere | Every card, button and chip has a 3 px pure-black outline and a hard black block shadow. Repeated on every surface, it reads as heavy and loud rather than friendly. |
| Palette | `#FFE44D` lemon next to `#15161A` near-black is the harshest pairing available. Lemon on the light grey surfaces (`#E9EAEC`) almost disappears, so yellow only works because of the black outlines around it. |
| Type | Almost all text is weight 900 (black). With nothing lighter to contrast with, there's no hierarchy: headings, labels and buttons all shout at the same volume. |
| Character creator | The BODY/HAIR/T-SHIRT labels sit straight on the green map backdrop and get lost in it. The whole screen is busy. |
| Onboarding | Headings rely on an 8-shadow white halo to stay readable over the globe and map. That's a fix for a background that's too busy behind text, not a design. |
| Country map | Spain is a flat green blob with a grid on a dotted page, no sea and no route between cities. Cities are white boxes with captions, and a locked city only explains itself in a snackbar. |
| Street | Sky, road and buildings use the same grey/cream/lemon family, so the scene is flat. The route bar and the "Talk to…" chip are hard-outlined boxes laid over the scene. |
| Conversation | The avatar floats on a dotted page. The caption is a box rather than speech, and the hourglass mic state reads as "broken" rather than "listen". |

### Player movement and interaction (street)

1. **Forward only.** You can't step back to someone you just passed. The only way back is "Back to the start", which jumps you to metre 0.
2. **Instant start and stop.** Holding the button snaps you straight to 7.5 m/s and releasing stops dead, so it feels mechanical.
3. **Feet slide.** The stride frame is driven by time, not distance, so steps don't match how far you've moved.
4. **Stopping is fiddly.** Talking needs you to land within a 9.5 m window. Overshoot and you can't come back.
5. **The prompt is far from the person.** "Talk to Marta" appears bottom-left, far from Marta. Your eye has to jump.
6. **The route bar is display-only.** It shows every stop, but you can't tap one to go there.
7. **No feedback on arrival.** Nothing happens (no haptic, no reaction from the NPC) when someone notices you.

### Efficiency

| Where | Cost |
| --- | --- |
| `StreetScreen` | Calls `setState` on the **whole screen** every frame while walking, so the route bar, prompt and player widgets are all rebuilt 60× a second. |
| `StreetScreen._looks` | A new map of every stop is built every frame, with progression checks for each. That also defeats `shouldRepaint` in two painters, which compare the map by identity. |
| `StreetPainter` | Landmarks, lamps, trees and props are drawn block by block (`drawRect` per voxel cell) every frame: thousands of calls per frame. Name tags re-lay out their text every frame too. |
| `GlobeBackground` | Runs a point-in-polygon test against every coastline for every tile on **every frame**: about 1,500 tiles × all landmass points, 60 times a second, behind the sign-in form. The land mask never changes, so it can be computed once. |
| `HighlightedCaption` | Runs a repeating animation for every caption, even when there's no word to highlight. |
| Settings slider | Writes the profile to the database on every drag tick (`onChanged`) rather than once on release. |
| Map painters | `_CountryPainter` and `_LandmassPainter` are near-identical copies. |
| `Session.equippedSprites` | Looks up each cosmetic twice per call, and is called in build. |

### Gaps

* The `Hero` animation into a conversation no longer has a partner: the street paints people on a canvas, so the "person glides onto the stage" effect is dead code.
* `reduce motion` is respected by the globe and arrow, but not by the street's walk bob.
* German is selectable but has no content (it falls back with a snackbar).
* Google/Apple sign-in buttons are visible but only show "not connected".
* `tool/process_sprites.py` and the old tests were lost in the recovery and are still missing (see `RECOVERY.md`).

---

## 2. Design direction: "soft voxel"

The characters, landmarks and icons stay blocky; that's the identity. The
UI *around* them gets softer: rounder, warmer and lighter, with depth from
shadows instead of outlines.

### Palette (yellow stays the brand colour)

| Token | Old | New | Use |
| --- | --- | --- | --- |
| `lemon` → butter | `#FFE44D` | `#FFD65C` | Primary buttons, highlights, your own speech |
| `lemonLit` | `#FFF08A` | `#FFEDB0` | Soft fills, selected chips |
| `lemonShade` | `#E0B81E` | `#EDB03E` | Button "lip", pressed state |
| `ink` | `#15161A` | `#2F2B3A` | Text (warm charcoal, 12.9:1 on cream) |
| `inkSoft` | `#3A3D45` | `#6A6475` | Secondary text (5.3:1 on cream, passes AA) |
| `cream` | `#FDF6DC` | `#FFF8EC` | Page background |
| `gray` | `#E9EAEC` | `#F2EFE8` | Quiet surfaces |
| `grayShade` | `#C2C5CB` | `#DCD6CA` | Dividers, locked things |
| `green` | `#6FAE4A` | `#9CCB8F` | Land (sage) |
| `ocean` | `#3D8FC6` | `#9FD0EC` | Sea and sky (powder blue) |
| new `peach` | | `#FFB59E` | Warm accent: "your turn", the next person |
| new `line` | | `#E8E1D3` | Hairline borders on cards |

Feedback stays non-judgemental: no red or green, just as before.

### Shape and depth

* Corners 10 → **18 px** on cards, **16 px** on buttons; chips become pills.
* Black outlines and hard black shadows go. Cards get a hairline `line` border plus a soft, blurred, warm shadow.
* Buttons get a "lip": a darker band of their own colour underneath, which squashes on press. Pressing still feels physical, but without the black box.
* Weights drop from 900 to 700/800, so headings, labels and body text separate into clear levels.

---

## 3. The changes, screen by screen

### 3.1 Theme (`lib/theme/*`, `lib/widgets/voxel_ui.dart`, `dotted_surface.dart`, `readable_text.dart`)
* Soften the palette in place: same token names, new values, so every screen benefits at once without a rewrite. Add `peach`, `line`, `sky` and `sage` tokens.
* `AppTheme`: new radius, `softShadow()` and `buttonLip()` helpers. Restyle switches, sliders, inputs, snackbars and app bars (transparent app bar on cream, not a solid yellow slab).
* `VoxelButton` gets the soft lip; `VoxelPanel` becomes a soft card.
* The dotted page gets much fainter dots on warm cream.
* `ReadableText` gets a thinner, softer halo.

### 3.2 Country map (`features/map/country_map_screen.dart`)
* Proper scene: powder-blue sea with a faint wave texture, sage land with a soft drop shadow, and a dashed **travel route** connecting the cities in unlock order (Madrid → Barcelona → Valencia), filled in as you progress.
* Cities become round pins with a progress ring (how many people you've met) and the path's icon.
* Tapping a pin opens a **city card** at the bottom with the street name, progress and a big "Walk in" button. A locked city explains how to unlock it right there, with no snackbar.
* Stars and badges move into soft pill chips in the header.
* One shared landmass painter for the map and the onboarding backdrop.

### 3.3 Street: movement (`features/street/street_screen.dart`)
* **Momentum:** walking accelerates up to speed and eases to a stop, instead of switching instantly.
* **Both directions:** hold ▶ to walk on, hold ◀ to step back. Dragging up or down on the street works too.
* **Tap to travel:** tap any stop on the route bar, or a person in the scene, and you walk there smoothly by yourself, stopping right in front of them.
* **"Next person" button:** one tap walks you to whoever you should talk to next.
* **Magnet stop:** let go near someone and you drift the last few metres to stand in front of them, so stopping is never fiddly.
* **Steps match movement:** the stride is driven by distance walked, so feet stop sliding.
* **Arrival feedback:** a light haptic tick and the person gives a little hop when they notice you.
* **Reduce motion:** the bob and the hop are switched off when the phone asks for less motion.

### 3.4 Street: look and interaction
* **Speech-bubble prompt** anchored above the person: "¡Hola! Talk to Marta" points at Marta, instead of a chip in the corner.
* Softer scene: a sky gradient with a warm horizon, sage trees, a warm-stone walkway with soft paving joints, gentler outlines on the buildings, and a peach glow under the next person.
* The **route bar** becomes a soft pill "path": a dot per person (filled when met, peach for the next one) and a "you are here" marker. Every dot is tappable.

### 3.5 Street: efficiency
* The walk loop drives a `ValueNotifier` that only the painter and the player sprite listen to. The rest of the screen rebuilds only when something actually changes (reaching a stop, finishing one).
* The stop looks are built once and rebuilt only when progress or art changes.
* Each voxel sprite (landmark, lamp, tree, prop, painted person) is recorded once into a `ui.Picture` and redrawn with a single scaled `drawPicture`, instead of one rectangle per block per frame.
* Name-tag text layouts are cached.

### 3.6 Conversation (`features/conversation/*`, `widgets/mic_button.dart`, `teaching_cues.dart`)
* The avatar stands on a soft "spotlight" disc on a warm background.
* The caption becomes a **speech bubble** with a tail pointing at the speaker. A correction tints the bubble butter.
* Mic: a soft butter button with gentle breathing rings while listening. While the avatar talks it shows a soft "speaking" wave instead of an hourglass.
* The top bar becomes two soft round buttons (close, replay).
* Softer chat log bubbles: yours in butter on the right, theirs in white on the left, with no black borders.
* `HighlightedCaption` only animates when there's a word to highlight.

### 3.7 Onboarding, auth, profile, settings
* Sign-in: the globe is muted (pastel sea and land, slower) so the form is the focus. The globe's land mask is computed once, not every frame.
* Character creator: all the controls sit on one soft card, so the labels never sit on the map. The swatches become round.
* Exam: soft answer cards and a rounded progress bar.
* Profile and settings: soft cards. The speed slider saves once, when you let go.
* Result dialog: soft card with a gentle star pop-in.

### 3.8 Code tidy-ups
* Remove the dead Hero tag plumbing (or re-point it, see 3.3), and the duplicate painters.
* Cache `equippedSprites`.
* Keep `flutter analyze` clean and all tests green, with new tests for the movement maths (momentum, magnet stop, travel-to-stop).

---

## 4. Order of work

1. Theme tokens and shared widgets (this alone changes every screen).
2. Street movement plus the efficiency rework.
3. Street look and the speech-bubble prompt.
4. Country map redesign.
5. Conversation screen.
6. Onboarding, auth, profile, settings pass.
7. Analyze, test, install on the phone.

Each step is its own commit, so any step can be reverted on its own.

## 5. Not in this pass (needs your decision)

* **A rounded font** (e.g. Nunito, free/OFL). It would do a lot for "soft", but means bundling a ~300 KB font file downloaded from Google Fonts. I haven't added it without asking.
* German content, real Google/Apple sign-in, and restoring the lost sprite tool are out of scope for a UI pass.
