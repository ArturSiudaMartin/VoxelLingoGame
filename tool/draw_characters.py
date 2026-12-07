"""Draws detailed voxel-style character sprites as 512x512 PNGs.

The first cast was generated with an image model (see assets/art/README.md).
This draws the rest in the same look - blocky figures with skin tones, faces,
a little side depth, a pixel texture and a dark outline - so every character
on screen is equally detailed, without spending generation credits.

    python tool/draw_characters.py assets/art            # every character
    python tool/draw_characters.py assets/art guide_erik # just one

Needs Pillow. Output is deterministic: the texture is seeded by the key.
"""

import random
import sys
from pathlib import Path

from PIL import Image, ImageFilter

U = 10  # canvas pixels per voxel
CANVAS = 512
TOP = 2  # voxels above the head left free for hats and buns

# --- palette ---------------------------------------------------------------

INK = (21, 22, 26)
WHITE = (250, 250, 248)
LEMON = (255, 222, 60)
GRAY = (196, 199, 204)
DARKGRAY = (88, 92, 102)
CHARCOAL = (52, 55, 64)
NAVY = (31, 42, 74)
SWEBLUE = (36, 104, 170)
SKY = (140, 190, 230)
RED = (200, 52, 46)
BROWN = (120, 78, 46)
BOOT = (60, 42, 30)

SKIN = {
    'fair': (246, 213, 190),
    'light': (238, 196, 160),
    'tan': (214, 160, 120),
    'medium': (184, 124, 88),
    'deep': (128, 84, 58),
}
HAIR = {
    'blonde': (240, 208, 110),
    'ash': (214, 196, 150),
    'brown': (96, 62, 40),
    'auburn': (150, 72, 40),
    'black': (34, 30, 30),
    'gray': (170, 170, 172),
}


def shade(c, f):
    return tuple(max(0, min(255, round(v * f))) for v in c)


class Figure:
    """A grid of voxels, drawn in parts. x runs 0..22, y from -TOP down."""

    def __init__(self):
        self.cells = {}

    def put(self, x, y, c):
        self.cells[(x, y)] = c

    def rect(self, x0, y0, x1, y1, c, depth=True):
        """Inclusive box with a lit top edge and a shaded right side."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                f = 1.0
                if depth:
                    if x == x1:
                        f = 0.8
                    elif y == y0:
                        f = 1.06
                    elif y == y1:
                        f = 0.93
                self.put(x, y, shade(c, f))

    def render(self, seed):
        rnd = random.Random(seed)
        xs = [x for x, _ in self.cells]
        ys = [y for _, y in self.cells]
        w = (max(xs) - min(xs) + 1) * U
        h = (max(ys) - min(ys) + 1) * U
        img = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
        ox = (CANVAS - w) // 2 - min(xs) * U
        oy = (CANVAS - h) // 2 - min(ys) * U
        px = img.load()
        for (x, y), c in self.cells.items():
            # A little texture per voxel, like the generated art.
            n = 1 + rnd.uniform(-0.035, 0.035)
            col = shade(c, n)
            for dy in range(U):
                for dx in range(U):
                    px[ox + x * U + dx, oy + y * U + dy] = (*col, 255)
        # Dark outline around the whole silhouette.
        alpha = img.getchannel('A')
        ring = alpha.filter(ImageFilter.MaxFilter(7))
        out = Image.new('RGBA', img.size, (*INK, 0))
        out.putalpha(ring)
        out.alpha_composite(img)
        return out


# --- body parts --------------------------------------------------------------
# Head: x 5..16, y 0..12. Torso: x 6..15, y 13..27. Arms: x 3..5 / 16..18.
# Legs: x 6..10 / 11..15, y 28..44. Shoes: y 45..46.


def body(f, s):
    skin = SKIN[s['skin']]
    top = s['top']
    sleeves_long = s.get('long_sleeves', True)
    # Legs and shoes.
    legs = s.get('legs', CHARCOAL)
    f.rect(6, 28, 10, 44, legs)
    f.rect(11, 28, 15, 44, shade(legs, 0.95))
    for y in range(28, 45):
        f.put(10, y, shade(legs, 0.72))  # the gap between the legs
    shoes = s.get('shoes', INK)
    f.rect(5, 45, 10, 46, shoes)
    f.rect(11, 45, 16, 46, shoes)
    # Torso (a coat runs longer, over the thighs).
    bottom = 31 if s.get('coat') else 27
    f.rect(6, 13, 15, bottom, top)
    # Arms: sleeve then hand.
    sleeve_end = 23 if sleeves_long else 16
    f.rect(3, 13, 5, sleeve_end, shade(top, 0.97))
    f.rect(16, 13, 18, sleeve_end, shade(top, 0.9))
    f.rect(3, sleeve_end + 1, 5, 26, skin)
    f.rect(16, sleeve_end + 1, 18, 26, shade(skin, 0.94))
    # Neck.
    for x in range(9, 13):
        f.put(x, 13, shade(skin, 0.85))


def head(f, s):
    skin = SKIN[s['skin']]
    f.rect(5, 0, 16, 12, skin)
    hair = HAIR.get(s.get('hair', 'brown'), HAIR['brown'])
    style = s.get('hair_style', 'short')
    if style != 'none':
        # Top of the head and the sideburns.
        f.rect(5, 0, 16, 3, hair)
        for y in range(4, 7):
            f.put(5, y, hair)
            f.put(16, y, shade(hair, 0.85))
        f.put(6, 4, hair)
        f.put(15, 4, hair)
    if style == 'long':
        for y in range(4, 15):
            f.put(5, y, hair)
            f.put(4, y, shade(hair, 0.92))
            f.put(16, y, shade(hair, 0.85))
            f.put(17, y, shade(hair, 0.78))
    if style == 'braids':
        # Two plaits hanging beside the face and over the shoulders.
        for y in range(6, 19):
            for x in (3, 4):
                f.put(x, y, hair if (x + y) % 2 else shade(hair, 0.8))
            for x in (17, 18):
                f.put(x, y, shade(hair, 0.9) if (x + y) % 2 else shade(hair, 0.72))
        for x in (3, 4, 17, 18):
            f.put(x, 19, RED)
    if style == 'bun':
        f.rect(8, -2, 13, -1, hair)
    # Face: brows, eyes (white and pupil), nose, mouth.
    brow = shade(hair, 0.8) if style != 'none' else shade(skin, 0.7)
    for x in (7, 8, 13, 14):
        f.put(x, 5, brow)
    f.put(7, 6, WHITE)
    f.put(8, 6, INK)
    f.put(13, 6, INK)
    f.put(14, 6, WHITE)
    f.put(10, 8, shade(skin, 0.86))
    f.put(11, 8, shade(skin, 0.82))
    for x in range(9, 13):
        f.put(x, 10, (150, 70, 60))
    if s.get('cheeks'):
        f.put(7, 9, shade(skin, 0.9) if False else (236, 150, 140))
        f.put(14, 9, (236, 150, 140))
    if s.get('beard'):
        b = HAIR[s['beard']]
        for x in range(6, 16):
            f.put(x, 11, b)
            f.put(x, 12, shade(b, 0.9))
        for x in (6, 15):
            f.put(x, 10, b)
        for x in range(8, 14):
            f.put(x, 9, b)
        for x in range(9, 13):
            f.put(x, 10, (150, 70, 60))
    elif s.get('moustache'):
        b = HAIR[s['moustache']]
        for x in range(8, 14):
            f.put(x, 9, b)


# --- headwear ----------------------------------------------------------------


def hat(f, s):
    kind = s.get('hat')
    c = s.get('hat_color', INK)
    if kind == 'beanie':
        f.rect(5, -1, 16, 2, c)
        for x in range(5, 17):
            f.put(x, 3, shade(c, 0.82))  # folded band
            if x % 2:
                f.put(x, 1, shade(c, 0.9))  # knit ribs
        f.rect(9, -3, 12, -2, s.get('pompom', WHITE))
    elif kind == 'cap':
        f.rect(5, -1, 16, 2, c)
        f.rect(5, 3, 20, 3, shade(c, 0.85))  # brim, out to the right
        if s.get('band'):
            for x in range(5, 17):
                f.put(x, 2, s['band'])
    elif kind == 'peaked':
        f.rect(4, -2, 17, 1, c)
        for x in range(5, 17):
            f.put(x, 2, s.get('band', LEMON))
        f.rect(5, 3, 16, 3, INK)
        f.put(10, -1, LEMON)
        f.put(11, -1, LEMON)
    elif kind == 'flatcap':
        f.rect(4, 0, 17, 2, c)
        f.rect(5, 3, 18, 3, shade(c, 0.82))
        for x in range(4, 18, 3):
            f.put(x, 1, shade(c, 0.9))
    elif kind == 'sunhat':
        f.rect(6, -2, 15, 2, c)
        f.rect(2, 3, 19, 3, shade(c, 0.9))
        for x in range(6, 16):
            f.put(x, 2, s.get('band', INK))
    elif kind == 'beret':
        f.rect(4, -1, 17, 1, c)
        f.rect(10, -2, 11, -2, c)
    elif kind == 'souwester':
        f.rect(5, -2, 16, 2, c)
        f.rect(3, 3, 19, 3, shade(c, 0.88))
        f.rect(3, 4, 4, 6, shade(c, 0.8))  # long back brim
        f.rect(17, 4, 19, 6, shade(c, 0.75))
    elif kind == 'baker':
        f.rect(5, -3, 16, 2, WHITE)
        for x in range(5, 17):
            f.put(x, 2, shade(WHITE, 0.88))
        for x in range(6, 16, 3):
            f.put(x, -2, shade(WHITE, 0.92))
    elif kind == 'helmet':
        f.rect(4, -1, 17, 3, c)
        for x in range(4, 18):
            f.put(x, 3, LEMON)
        f.rect(10, -4, 11, -2, LEMON)
        f.rect(4, 4, 4, 8, shade(c, 0.85))
        f.rect(17, 4, 17, 8, shade(c, 0.8))
    elif kind == 'hood':
        trim = s.get('trim', WHITE)
        f.rect(3, -2, 18, 13, c)
        # Face opening with a fur trim.
        f.rect(6, 1, 15, 12, SKIN[s['skin']])
        for x in range(5, 17):
            f.put(x, 0, trim)
        for y in range(0, 13):
            f.put(5, y, trim)
            f.put(16, y, shade(trim, 0.85))
        head_face_only(f, s)


def head_face_only(f, s):
    skin = SKIN[s['skin']]
    for x in (7, 8, 13, 14):
        f.put(x, 5, shade(skin, 0.6))
    f.put(7, 6, WHITE)
    f.put(8, 6, INK)
    f.put(13, 6, INK)
    f.put(14, 6, WHITE)
    f.put(10, 8, shade(skin, 0.86))
    f.put(11, 8, shade(skin, 0.82))
    for x in range(9, 13):
        f.put(x, 10, (150, 70, 60))


# --- clothing details ------------------------------------------------------


def details(f, s):
    for d in s.get('details', []):
        kind = d[0]
        if kind == 'lanyard':
            for i, y in enumerate(range(13, 19)):
                f.put(8 + i // 2, y, LEMON)
                f.put(13 - i // 2, y, LEMON)
            f.rect(10, 19, 11, 21, WHITE, depth=False)
        elif kind == 'apron':
            c = d[1]
            f.rect(7, 17, 14, 30, c)
            for y in range(13, 17):
                f.put(7, y, shade(c, 0.9))
                f.put(14, y, shade(c, 0.9))
            if len(d) > 2:  # a pocket
                f.rect(9, 23, 12, 24, shade(c, 0.85), depth=False)
        elif kind == 'vest':
            c = d[1]
            f.rect(6, 13, 8, 27, c)
            f.rect(13, 13, 15, 27, c)
            f.rect(6, 22, 15, 27, c)
            for x in range(6, 16):
                f.put(x, 24, GRAY)
        elif kind == 'stripes':
            a, b = d[1], d[2]
            for y in range(13, 28):
                if y % 2:
                    for x in range(6, 16):
                        f.put(x, y, shade(b, 0.8 if x == 15 else 1.0))
            for x in list(range(3, 6)) + list(range(16, 19)):
                for y in range(13, 17):
                    if y % 2:
                        f.put(x, y, b)
        elif kind == 'vstripes':
            b = d[1]
            for x in range(7, 16, 2):
                for y in range(13, 28):
                    f.put(x, y, shade(b, 0.8 if x == 15 else 1.0))
        elif kind == 'band':
            y0, c = d[1], d[2]
            for y in (y0, y0 + 1):
                for x in range(3, 19):
                    f.put(x, y, shade(c, 0.82 if x in (5, 15, 18) else 1.0))
        elif kind == 'buttons':
            c = d[1]
            for y in range(15, 28, 3):
                f.put(10, y, c)
                if len(d) > 2:
                    f.put(12, y, c)
        elif kind == 'collar':
            c = d[1]
            for x in (8, 9, 12, 13):
                f.put(x, 13, c)
            f.put(9, 14, c)
            f.put(12, 14, c)
        elif kind == 'belt':
            c = d[1]
            for x in range(6, 16):
                f.put(x, 26, c)
            f.put(10, 26, shade(c, 0.7))
        elif kind == 'scarf':
            a, b = d[1], d[2]
            for x in range(6, 16):
                for y in (13, 14):
                    f.put(x, y, a if x % 2 else b)
            for y in range(15, 23):
                for x in (12, 13):
                    f.put(x, y, a if y % 2 else b)
        elif kind == 'badge':
            f.rect(12, 16, 14, 17, d[1], depth=False)
        elif kind == 'zip':
            for y in range(14, 28):
                f.put(10, y, shade(s['top'], 0.75))
        elif kind == 'flour':
            for x, y in ((8, 20), (12, 24), (9, 27), (13, 19)):
                f.put(x, y, WHITE)


def prop(f, s):
    kind = s.get('holds')
    if kind == 'cup':
        f.rect(19, 21, 21, 25, WHITE)
        f.put(22, 22, WHITE)
        f.put(22, 23, WHITE)
        f.rect(19, 21, 21, 21, BROWN, depth=False)
    elif kind == 'fish':
        body_c = (150, 172, 190)
        f.rect(18, 22, 23, 24, body_c)
        f.rect(24, 21, 25, 25, shade(body_c, 0.8))
        f.put(19, 22, INK)
    elif kind == 'bun':
        f.rect(19, 22, 22, 25, (196, 128, 70))
        f.put(20, 23, (120, 70, 36))
        f.put(21, 24, (120, 70, 36))
        f.put(20, 24, WHITE)
    elif kind == 'flag':
        for y in range(14, 27):
            f.put(19, y, BROWN)
        f.rect(20, 14, 24, 17, s.get('flag', LEMON), depth=False)


def draw(s):
    f = Figure()
    body(f, s)
    details(f, s)
    if s.get('hat') == 'hood':
        hat(f, s)
    else:
        head(f, s)
        hat(f, s)
    prop(f, s)
    return f


# --- the cast ----------------------------------------------------------------

CAST = {
    # Sweden: main cast.
    'greeter_linnea': dict(skin='fair', hair='blonde', hair_style='braids',
                           top=SWEBLUE, legs=CHARCOAL, shoes=WHITE, cheeks=True,
                           details=[('band', 20, LEMON), ('collar', WHITE)]),
    'guide_erik': dict(skin='light', hair='ash', hat='beanie', hat_color=DARKGRAY,
                       top=INK, legs=GRAY, shoes=BOOT, beard='ash',
                       details=[('zip',), ('lanyard',)]),
    'hotel_ingrid': dict(skin='fair', hair='blonde', hair_style='bun', top=NAVY,
                         legs=INK, cheeks=True,
                         details=[('collar', WHITE), ('buttons', LEMON), ('badge', LEMON)]),
    'taxi_olle': dict(skin='light', hair='brown', hat='flatcap', hat_color=DARKGRAY,
                      top=GRAY, legs=INK, beard='brown',
                      details=[('vest', LEMON)]),
    'barista_maja': dict(skin='fair', hair='blonde', hair_style='long', top=WHITE,
                         legs=INK, holds='cup', cheeks=True, long_sleeves=False,
                         details=[('apron', INK, 'pocket')]),
    'fish_lasse': dict(skin='tan', hair='gray', hat='souwester', hat_color=LEMON,
                       top=NAVY, legs=LEMON, shoes=INK, beard='gray', holds='fish',
                       details=[('apron', LEMON)]),
    'baker_karin': dict(skin='fair', hair='auburn', hair_style='short', hat='baker',
                        top=WHITE, legs=GRAY, holds='bun', cheeks=True,
                        details=[('buttons', GRAY, 'double'), ('apron', GRAY), ('flour',)]),
    'train_gustav': dict(skin='light', hair='brown', hat='peaked', hat_color=NAVY,
                         band=LEMON, top=NAVY, legs=INK, moustache='brown',
                         details=[('buttons', LEMON), ('badge', LEMON)]),
    # Sweden: street locals.
    'local_royal_guard': dict(skin='light', hair='brown', hat='helmet', hat_color=NAVY,
                              top=NAVY, legs=NAVY, coat=True,
                              details=[('buttons', LEMON, 'double'), ('belt', LEMON)]),
    'local_blonde': dict(skin='fair', hair='blonde', hair_style='long', top=GRAY,
                         legs=INK, coat=True, details=[('buttons', CHARCOAL)]),
    'local_blonde_bun': dict(skin='fair', hair='blonde', hair_style='bun', top=LEMON,
                             legs=GRAY, cheeks=True),
    'local_beanie': dict(skin='medium', hair='black', hat='beanie', hat_color=LEMON,
                         pompom=LEMON, top=INK, legs=GRAY,
                         details=[('zip',), ('band', 19, CHARCOAL)]),
    'local_parka': dict(skin='tan', hat='hood', hat_color=DARKGRAY, trim=GRAY,
                        top=DARKGRAY, legs=INK, coat=True, details=[('zip',)]),
    'local_scarf': dict(skin='light', hair='brown', hat='beanie', hat_color=GRAY,
                        top=WHITE, legs=INK, details=[('scarf', RED, NAVY)]),
    'local_sailor': dict(skin='light', hair='brown', hat='cap', hat_color=INK,
                         top=WHITE, legs=NAVY, long_sleeves=False,
                         details=[('stripes', WHITE, SWEBLUE)]),
    # Spain: street locals.
    'local_guard': dict(skin='tan', hair='black', hat='cap', hat_color=INK, top=INK,
                        legs=INK, details=[('buttons', LEMON), ('badge', LEMON)]),
    'local_flatcap': dict(skin='medium', hair='gray', hat='flatcap', hat_color=GRAY,
                          top=WHITE, legs=GRAY, moustache='gray',
                          details=[('collar', GRAY)]),
    'local_sunhat': dict(skin='tan', hair='black', hair_style='long', hat='sunhat',
                         hat_color=LEMON, top=GRAY, legs=INK, long_sleeves=False),
    'local_short': dict(skin='medium', hair='black', top=LEMON, legs=GRAY,
                        long_sleeves=False),
    'local_apron': dict(skin='light', hair='brown', top=WHITE, legs=INK,
                        long_sleeves=False, details=[('apron', GRAY, 'pocket')]),
    'local_vendor': dict(skin='deep', hair='black', hat='cap', hat_color=INK,
                         top=GRAY, legs=INK, moustache='black', long_sleeves=False),
    'local_bun': dict(skin='tan', hair='black', hair_style='bun', top=LEMON, legs=INK,
                      cheeks=True),
    'local_cap': dict(skin='deep', hair='black', hat='cap', hat_color=LEMON, top=WHITE,
                      legs=INK, long_sleeves=False),
    'local_fan': dict(skin='light', hair='brown', top=WHITE, legs=INK,
                      long_sleeves=False, holds='flag',
                      details=[('vstripes', INK)]),
    'local_beret': dict(skin='light', hair='gray', hat='beret', hat_color=DARKGRAY,
                        top=LEMON, legs=INK, details=[('collar', WHITE)]),
}


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else 'assets/art')
    only = set(sys.argv[2:])
    for key, spec in CAST.items():
        if only and key not in only:
            continue
        draw(spec).render(seed=key).save(out / f'{key}.png', optimize=True)
        print('drew', key)


if __name__ == '__main__':
    main()
