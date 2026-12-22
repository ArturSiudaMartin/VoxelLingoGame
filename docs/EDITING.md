# Changing the app

- [Conversations and words](#conversations-and-words)
- [Characters and art](#characters-and-art)
- [Screens and design](#screens-and-design)

`es` is Spanish and `sv` is Swedish in every path below.

## Conversations and words

Everything people say is in `assets/content/`. After any edit, run:

```powershell
flutter test test/content_test.dart
```

It lists every problem with the file to open: a missing comma, a link to
nowhere, a word with no translation.

| To change | Edit |
|---|---|
| What someone says, or which answers count | `<es or sv>/conversations/<name>.json` |
| Cities, stops, who stands where | `<es or sv>/world.json` |
| The English shown when you tap a word | `<es or sv>/glossary.json` |
| The beginner check | `<es or sv>/exam.json` |
| Badges and what they unlock | `common/badges.json` |

### How a conversation file works

A conversation is a list of nodes. Each node is one thing the person says,
followed by the answers that move it on:

```json
{
  "id": "ask_drink",
  "line": {
    "speaker": "maja",
    "simple": "Vill du ha kaffe?",
    "standard": "Hej! Vill du ha en kopp kaffe?",
    "english": "Hi! Would you like a cup of coffee?",
    "cues": [{ "type": "icon", "icon": "coffee" }]
  },
  "expected": [
    {
      "id": "r_yes",
      "accept": ["ja tack", "ja gärna"],
      "requireAny": [["ja", "gärna"]],
      "next": "thanks"
    }
  ]
}
```

- `simple` is for beginners and `standard` for everyone else.
- `accept` lists full example answers. Close matches count too.
- `requireAny` lists groups of words. The answer needs at least one word from
  every group.
- `next` is the `id` of the node to go to.
- A node with no question uses `"autoAdvanceTo": "<id>"` instead of
  `expected`. The last node has `"end": true`.
- `slips` inside an answer catch a common mistake and go to a node that
  repeats the sentence correctly.
- `icon` names are in `lib/art/voxel_icons.dart`.

### Adding a stop

1. Copy an existing conversation file, then change its name, its `id` and its
   lines.
2. Add the file name to `manifest.json` in the same language folder.
3. In `world.json`, add the stop to its city's `stations`:

   ```json
   { "id": "sto_cafe", "name": "The corner café", "npc": "maja", "conversation": "sto_cafe" }
   ```

   `npc` is the `id` of someone in the `npcs` list, and `conversation` is the
   `id` inside your new file. An optional `landmark` draws a building behind
   them; the names are in `lib/art/voxel_props.dart`.
4. Run the content check and add any words it says are missing from
   `glossary.json`.

## Characters and art

A person in `world.json` has a `sprite` name, and the app shows
`assets/art/<sprite>.png`. If there's no such picture, it uses the simple
version drawn in `lib/art/voxel_characters.dart`.

**Use your own picture:** save a 512×512 PNG over the old one, with a
transparent background and the whole figure facing forward. The app adds the
shadow.

**Change one the script draws:** the Swedish cast and all the street locals are
drawn by `tool/draw_characters.py`. Edit the person's entry in `CAST` (skin,
hair, hat, clothes, what they hold), then:

```powershell
python tool/draw_characters.py assets/art guide_erik
```

With no name at the end it redraws everyone in `CAST`, replacing any of those
pictures you made yourself. It needs Pillow: `python -m pip install pillow`.

**Add someone new:** add a `CAST` entry or a PNG, then add them to `npcs` in
`world.json` with the same `sprite` name.

The Spanish main cast and the player are AI-generated pictures, so the script
can't redraw them. Each player picture has a matching `_mask.png` that marks
hair, skin, shirt, trousers and shoes so the app can recolour them. A new
player picture needs a new mask that lines up with it.

Keep only pictures in `assets/art/`: everything in that folder ships inside
the app.

## Screens and design

| To change | Edit |
|---|---|
| Colours | `lib/theme/palette.dart` |
| Fonts, corners, button and card style | `lib/theme/app_theme.dart` |
| Shared buttons and cards | `lib/widgets/voxel_ui.dart` |
| Sign-in | `lib/features/auth/auth_screen.dart` |
| First-time setup and the beginner check | `lib/features/onboarding/` |
| Settings, profile | `lib/features/settings/`, `lib/features/profile/` |

The three biggest screens are split into pieces:

| Map: `lib/features/map/` | |
|---|---|
| `country_map_screen.dart` | The screen itself |
| `city_pin.dart`, `city_card.dart` | A city on the map, and the card about it |
| `route_painter.dart` | The dashed road between cities |
| `geography.dart` | Country outlines and city positions |

| Street: `lib/features/street/` | |
|---|---|
| `street_screen.dart` | The screen, walking and tapping |
| `street_painter.dart` | Draws the street |
| `street_look.dart` | Building and pavement colours for each city style |
| `quest_tracker.dart` | Who's next, and the row of dots at the top |
| `talk_bubble.dart`, `walk_pad.dart` | The speech bubble; the walking buttons |

| Conversation: `lib/features/conversation/` | |
|---|---|
| `conversation_screen.dart` | The screen and its flow |
| `mission_card.dart` | The goal and progress at the top |
| `conversation_stage.dart` | The person you're talking to |
| `dialogue_box.dart` | What they say, and the voice wave |
| `learner_controls.dart` | Your answer, hints and the microphone |
| `conversation_result_sheet.dart` | The stars and rewards at the end |

To see a change, run `flutter run -d chrome` and press `r` after saving.
Before you commit, run `flutter analyze` and `flutter test`. The tests open
every screen at five sizes and fail if anything doesn't fit.
