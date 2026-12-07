# Generated art drop-in folder

**Every character now has detailed art.** The first eight came from an image
model (below); the rest - the whole Swedish cast and all the street locals -
are drawn by `tool/draw_characters.py` in the same blocky, shaded, outlined
style, from a short description of each person (skin, hair, hat, clothes,
what they hold). To change one, edit its entry in `CAST` and run

```bash
python tool/draw_characters.py assets/art <key>
```

(needs Pillow). A new character only needs a new `CAST` entry.

Seven of the eight characters here were **generated through the Higgsfield MCP
server** and cleaned up with `tool/process_sprites.py`:

```
player  greeter_sol  guide_andres  taxi_tomas
waiter_lucia  market_paco  chef_rosa
```

**`hotel_marta` is deliberately absent.** Five attempts all put her behind a
reception desk or a counter, which can't be keyed out without cutting her in
half — so she still uses the painted sprite. That mixing is supported by
design: any key without a PNG falls back automatically. Drop in a
`hotel_marta.png` whenever you get a clean one and it will be picked up with no
code change.

The app also ships with **code-drawn voxel sprites**
(`lib/art/voxel_characters.dart`), so it renders correctly even with this
folder empty. Nothing here is required.

## The player

The player is the same generated art as the cast, recoloured at runtime to
the choices made in the avatar creator. Each body shape is a pair of files:

| Body       | Figure                 | Mask                        |
| ---------- | ---------------------- | --------------------------- |
| masculine  | `player.png`           | `player_mask.png`           |
| feminine   | `player_feminine.png`  | `player_feminine_mask.png`  |
| neutral    | `player_neutral.png`   | `player_neutral_mask.png`   |

The figure keeps the shading; the mask's red channel says which part of the
body each pixel is (1 hair, 2 skin, 3 shirt, 4 trousers, 5 shoes, 6 face
features). `lib/art/avatar_art.dart` swaps the base colour of each region for
the chosen one and keeps every pixel's brightness, so the result still looks
generated rather than tinted.

To regenerate a body: prompt for **brown hair, tan skin, a plain white
t-shirt, dark grey trousers and dark grey shoes** (the segmenter tells the
parts apart by those colours), run `process_sprites.py` as above, then

```bash
python tool/segment_avatar.py assets/art/player_neutral.png assets/art/player_neutral_mask.png preview.png
```

and check `preview.png`: each region is tinted a different colour, and eyes,
nose and mouth should be black. A body without its own files borrows the
masculine base, and with no files at all the painted 12x14 grid is used.

## How the override works

`VoxelSprite` / `VoxelIcon` check `ArtRegistry` at build time for a bundled PNG
and use it if present, otherwise they paint the built-in sprite. Mixing is fine —
generate art for two characters and leave the rest painted.

File naming:

| What            | File name                  | Example                    |
| --------------- | -------------------------- | -------------------------- |
| Character       | `<sprite key>.png`         | `guide_andres.png`         |
| Icon            | `icon_<icon key>.png`      | `icon_coffee.png`          |

Sprite keys come from `sprite` in `assets/content/es/world.json`; a per-NPC
`assetKey` field overrides the filename if you want something different.

The current cast (1 player + 1 main and 2 side characters per path + greeter):

```
player          guide_andres    hotel_marta   taxi_tomas
greeter_sol     waiter_lucia    market_paco   chef_rosa
```

## Style brief for generating replacements

- Voxel/blocky 3D-styled characters, rendered flat as 2D sprites.
- Soft, cartoon-like, simple and readable at ~200 px tall.
- **Palette is strictly four colours**: lemon yellow `#FFE44D`, light gray
  `#E9EAEC`, black `#15161A`, white `#FFFFFF`. The painted sprites distinguish
  characters by silhouette (cap, chef's hat, bun, apron) rather than by adding
  hues — keep that discipline or the cast stops matching the UI.
- Transparent background, front-facing, full body, no ground shadow (the app
  adds its own).
- Square-ish canvas, power-of-two size (512×512 works well).

## Regenerating

Generate against the style brief above, save the raw PNGs to a folder, then:

```bash
python tool/process_sprites.py <raw_dir> assets/art
```

That script keys out the backdrop, drops leftover shadows and scenery, and
re-centres each figure on a 512x512 transparent canvas. Re-run the app; no code
changes needed.

Two failure modes to watch for when prompting, both learned the hard way:

- Asking for a "sticker cut-out" makes the model draw a literal white border,
  which walls off the backdrop and defeats the colour keying.
- Naming a role with a strong setting ("receptionist", "market seller") tends
  to summon the furniture with it. Say what they wear, then say the background
  is empty.
