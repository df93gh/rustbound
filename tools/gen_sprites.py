"""Generate Rustbound's gameplay sprites (top-down, inked cel style).

Everything faces +X (right) so actors can simply rotate to their aim direction.
Run: python3 tools/gen_sprites.py   (preview: build/art_preview.png)
"""
from __future__ import annotations

import math
import random

from math import cos, pi, sin

from PIL import Image, ImageDraw, ImageFilter

import artlib as A
from artlib import PALETTE as P

INK = A.hex_rgba(P["ink"])
BONE = A.hex_rgba(P["bone"])
SAND = A.hex_rgba(P["sand"])
STEEL = A.hex_rgba(P["steel"])
STEEL_D = A.hex_rgba(P["steel_dark"])
RUST = A.hex_rgba(P["rust"])
RUST_D = A.hex_rgba(P["rust_dark"])
BLOOD = A.hex_rgba(P["blood"])
CYAN = A.hex_rgba(P["heliocyan"])


def _outline(layer: Image.Image, width: int = 3) -> Image.Image:
    return A.ink_outline(layer, width)


def _shade(d: ImageDraw.ImageDraw, box: tuple[int, int, int, int], col: tuple) -> None:
    """Hard bottom-half shadow inside an ellipse bbox."""
    d.chord(box, 8, 172, fill=col)


# --- actors ---------------------------------------------------------------

SKIN = A.hex_rgba("#e8bd93")
SKIN_D = A.hex_rgba("#c08f63")
HAT = A.hex_rgba("#7b5636")
HAT_D = A.hex_rgba("#553a22")
HAIR = A.hex_rgba("#3a2a1c")


def make_player() -> Image.Image:
    """Ruster seen from above, facing +X: face with eyes under a hat pushed
    back, two sleeved arms with hands on the gun, shoulders, backpack. 48x48."""
    S = 48
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)

    # --- backpack with a sand bedroll strapped on the back
    d.rounded_rectangle((2, 15, 14, 33), radius=4, fill=STEEL_D)
    d.rectangle((4, 17, 7, 31), fill=STEEL)
    d.rounded_rectangle((3, 20, 12, 28), radius=3, fill=SAND)
    d.line((7, 20, 7, 28), fill=RUST_D, width=2)
    d.line((3, 24, 12, 24), fill=A.hex_rgba(P["sand_dark"]), width=1)

    # --- torso: jacket, shoulders wider than the head
    d.ellipse((8, 10, 31, 38), fill=RUST)
    _shade(d, (8, 10, 31, 38), RUST_D)
    d.arc((9, 11, 30, 37), 195, 250, fill=A.hex_rgba("#d25a38"), width=3)   # shoulder light
    d.arc((14, 17, 26, 31), 200, 340, fill=RUST_D, width=2)
    d.arc((12, 13, 29, 35), 110, 165, fill=RUST_D, width=2)

    # --- gun (arms + hands go on top of the grip)
    d.rectangle((33, 21, 46, 26), fill=STEEL)
    d.rectangle((44, 22, 48, 25), fill=INK)              # muzzle
    d.rectangle((35, 26, 39, 31), fill=INK)              # grip
    d.line((34, 22, 43, 22), fill=INK, width=1)          # slide line
    d.line((37, 24, 41, 24), fill=STEEL_D, width=1)      # ejection port
    d.line((44, 21, 44, 26), fill=STEEL_D, width=1)      # barrel ring

    # --- arms: ink under-line + sleeve + skin hand (ink keeps them separate
    # from the torso, which the final outline pass cannot do)
    for shoulder, hand in (((21, 13), (35.5, 18.5)), ((21, 35), (35.5, 29.5))):
        d.line((shoulder, hand), fill=INK, width=11)
        d.line((shoulder, hand), fill=RUST, width=6)
        d.ellipse((hand[0] - 4.0, hand[1] - 4.0, hand[0] + 4.0, hand[1] + 4.0), fill=INK)
        d.ellipse((hand[0] - 2.6, hand[1] - 2.6, hand[0] + 2.6, hand[1] + 2.6), fill=SKIN)

    # --- hat pushed back: bone brim + leather crown behind the face
    d.ellipse((10, 13, 29, 35), fill=BONE)
    d.chord((10, 13, 29, 35), 25, 155, fill=SAND)
    d.ellipse((12, 19, 22, 29), fill=HAT)
    d.ellipse((14, 21, 19, 27), fill=HAT_D)

    # --- face (skin) in front of the hat, with nose bump, brow, eyes and mouth
    d.ellipse((19, 18, 32, 31), fill=SKIN)
    d.chord((19, 18, 32, 31), 45, 135, fill=SKIN_D)      # jaw shadow only
    d.ellipse((30, 22, 35, 27), fill=SKIN)               # nose profile (outlined)
    d.line((26, 19, 30, 19), fill=HAIR, width=2)         # brow / fringe
    d.ellipse((26, 21, 28, 23), fill=INK)
    d.ellipse((26, 26, 28, 28), fill=INK)
    d.line((27, 29, 30, 29), fill=SKIN_D, width=2)       # mouth

    return _outline(img, 3)


def make_raider() -> Image.Image:
    """Scrapjack Raider: dark jacket, steel plate, blood bandana, rifle. 48x48."""
    S = 48
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)

    # spiked pauldrons top and bottom
    for cy, s in ((8, 1), (40, -1)):
        d.polygon([(13, cy - 6 * s), (25, cy), (13, cy + 6 * s), (8, cy)], fill=STEEL_D)
        d.polygon([(15, cy), (23, cy), (15, cy + 3 * s)], fill=STEEL)

    # jacket
    d.ellipse((9, 9, 36, 39), fill=STEEL_D)
    _shade(d, (9, 9, 36, 39), A.hex_rgba("#262e34"))
    # chest plate with rivets
    d.rounded_rectangle((17, 18, 28, 30), radius=3, fill=STEEL)
    d.ellipse((19, 20, 22, 23), fill=INK)
    d.ellipse((19, 25, 22, 28), fill=INK)

    # hands on the rifle
    d.ellipse((26, 14, 34, 21), fill=BONE)
    d.ellipse((27, 29, 35, 36), fill=BONE)

    # long rifle: stock, body, barrel, magazine
    d.rectangle((33, 22, 47, 26), fill=STEEL)
    d.rectangle((29, 21, 34, 27), fill=RUST_D)
    d.rectangle((44, 23, 48, 25), fill=INK)
    d.polygon([(36, 26), (40, 26), (38, 31)], fill=INK)

    # bandana head: wrap, tail, goggles
    d.ellipse((16, 16, 33, 32), fill=BLOOD)
    d.chord((16, 16, 33, 32), 20, 160, fill=A.hex_rgba("#7e1c24"))
    d.polygon([(17, 20), (11, 16), (16, 24)], fill=BLOOD)
    d.rounded_rectangle((25, 20, 32, 29), radius=2, fill=BONE)
    d.rectangle((28, 22, 30, 27), fill=INK)

    img = _outline(img, 3)
    ImageDraw.Draw(img).arc((18, 18, 27, 27), 200, 250, fill=A.hex_rgba(P["white"], 180), width=2)
    return img


def make_skitter() -> Image.Image:
    """Skitter: low four-legged scavenger, 44x32, faces +X."""
    W, H = 44, 32
    img = A.new_layer((W, H))
    d = ImageDraw.Draw(img)

    # legs splayed (drawn first so the body overlaps their roots)
    for ly in (8, 24):
        for lx in (13, 28):
            ty = ly - 4 if ly < 16 else ly + 4
            d.line((lx, ly, lx - 5, ty), fill=INK, width=5)
            d.line((lx, ly, lx - 5, ty), fill=STEEL_D, width=2)

    # segmented chitin body
    d.ellipse((8, 8, 34, 24), fill=A.hex_rgba(P["sand_dark"]))
    _shade(d, (8, 8, 34, 24), RUST_D)
    d.arc((13, 11, 25, 21), 200, 340, fill=RUST, width=3)
    d.arc((20, 11, 30, 21), 200, 340, fill=RUST, width=3)

    # head with mandibles + eyes
    d.ellipse((28, 10, 40, 22), fill=BONE)
    d.polygon([(38, 12), (44, 9), (40, 15)], fill=STEEL)
    d.polygon([(38, 20), (44, 23), (40, 17)], fill=STEEL)
    d.ellipse((33, 12, 37, 16), fill=BLOOD)
    d.ellipse((33, 17, 37, 21), fill=BLOOD)

    return _outline(img, 3)


def make_warden() -> Image.Image:
    """WARDEN boss: hulking armored raider with a minigun. 96x96."""
    S = 96
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)

    # huge blood pauldrons with spikes
    for cy, s in ((20, 1), (76, -1)):
        d.ellipse((14, cy - 16, 50, cy + 16), fill=BLOOD)
        d.chord((14, cy - 16, 50, cy + 16), 30, 210, fill=A.hex_rgba("#7e1c24"))
        for k in range(3):
            bx = 18 + k * 10
            d.polygon([(bx, cy - 4 * s), (bx + 7, cy), (bx, cy + 4 * s), (bx - 4, cy)], fill=INK)

    # armored torso
    d.ellipse((22, 14, 70, 82), fill=STEEL_D)
    _shade(d, (22, 14, 70, 82), A.hex_rgba("#222a30"))
    # chest plate + vault mark
    d.rounded_rectangle((36, 32, 60, 64), radius=6, fill=STEEL)
    d.ellipse((42, 38, 54, 50), fill=RUST_D)
    d.ellipse((45, 41, 51, 47), fill=BLOOD)
    for (rx, ry) in ((38, 35), (57, 35), (38, 60), (57, 60)):
        d.ellipse((rx, ry, rx + 3, ry + 3), fill=INK)

    # hands + minigun (three barrels + housing)
    d.ellipse((62, 22, 80, 38), fill=BONE)
    d.ellipse((62, 58, 80, 74), fill=BONE)
    d.rounded_rectangle((68, 32, 88, 64), radius=4, fill=STEEL)
    d.rectangle((70, 36, 86, 40), fill=INK)
    d.rectangle((70, 46, 86, 50), fill=INK)
    d.rectangle((70, 56, 86, 60), fill=INK)
    d.rectangle((86, 34, 95, 62), fill=INK)

    # skull-ish helmet with visor slit + cyan optic
    d.ellipse((32, 32, 62, 64), fill=BONE)
    d.chord((32, 32, 62, 64), 20, 160, fill=SAND)
    d.rounded_rectangle((50, 42, 62, 54), radius=3, fill=INK)
    d.rectangle((53, 45, 60, 48), fill=BLOOD)
    d.rectangle((38, 38, 46, 42), fill=CYAN)
    d.rectangle((38, 54, 46, 58), fill=CYAN)

    return _outline(img, 4)


def make_sentry() -> Image.Image:
    """Sentry turret: bolted steel base, red sensor eye, heavy barrel. 52x52."""
    S = 52
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)
    # tripod feet
    for (fx, fy) in ((6, 8), (6, 44), (22, 48)):
        d.ellipse((fx - 4, fy - 4, fx + 4, fy + 4), fill=STEEL_D)
    # base plate + hazard band
    d.ellipse((6, 6, 46, 46), fill=STEEL_D)
    _shade(d, (6, 6, 46, 46), A.hex_rgba("#222a30"))
    d.arc((10, 10, 42, 42), 0, 360, fill=SAND, width=3)
    for k in range(4):
        a = 0.4 + k * 0.62
        d.arc((10, 10, 42, 42), a, a + 0.2, fill=INK, width=3)
    # housing
    d.rounded_rectangle((12, 15, 40, 37), radius=5, fill=STEEL)
    d.line((14, 19, 38, 19), fill=BONE, width=1)
    # sensor eye
    d.ellipse((20, 19, 36, 35), fill=INK)
    d.ellipse((23, 22, 33, 32), fill=BLOOD)
    d.ellipse((27, 25, 31, 29), fill=INK)
    d.ellipse((30, 23, 32, 25), fill=BONE)
    # barrel
    d.rectangle((36, 22, 50, 30), fill=STEEL_D)
    d.rectangle((42, 20, 46, 32), fill=STEEL)
    d.rectangle((48, 23, 52, 29), fill=INK)
    # antenna
    d.line((16, 16, 8, 6), fill=INK, width=3)
    d.ellipse((5, 3, 10, 8), fill=SAND)
    return _outline(img, 3)


def make_stinger() -> Image.Image:
    """Stinger: fast hovering wasp drone with wings and a stinger. 44x36."""
    W, H = 44, 36
    img = A.new_layer((W, H))
    d = ImageDraw.Draw(img)
    # wings (light sand, ink veins)
    for (wy0, wy1) in ((1, 15), (21, 35)):
        d.ellipse((8, wy0, 26, wy1), fill=A.hex_rgba("#d8c79c"))
        d.line((12, (wy0 + wy1) // 2, 22, (wy0 + wy1) // 2), fill=STEEL_D, width=1)
    # abdomen with stripes
    d.ellipse((2, 12, 22, 24), fill=RUST_D)
    d.arc((6, 13, 14, 23), 90, 270, fill=RUST, width=3)
    d.arc((13, 13, 20, 23), 90, 270, fill=RUST, width=3)
    # thorax
    d.ellipse((18, 13, 32, 24), fill=STEEL_D)
    # head with cyan eyes + stinger
    d.ellipse((28, 13, 40, 24), fill=BLOOD)
    d.ellipse((34, 15, 38, 18), fill=CYAN)
    d.ellipse((34, 19, 38, 22), fill=CYAN)
    d.polygon([(39, 18), (44, 18.5), (39, 20)], fill=INK)
    return _outline(img, 3)


def make_brute() -> Image.Image:
    """Brute: heavy melee slammer, spiked plates, huge bone-knuckle fists. 68x68."""
    S = 68
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)
    # spiked pauldrons
    for cy, sg in ((16, 1), (52, -1)):
        d.ellipse((14, cy - 13, 44, cy + 13), fill=STEEL_D)
        d.chord((14, cy - 13, 44, cy + 13), 30, 210, fill=A.hex_rgba("#222a30"))
        for k in range(3):
            bx = 17 + k * 9
            d.polygon([(bx, cy - 4 * sg), (bx + 6, cy), (bx, cy + 4 * sg), (bx - 4, cy)], fill=BONE)
    # torso
    d.ellipse((14, 12, 48, 56), fill=STEEL_D)
    _shade(d, (14, 12, 48, 56), A.hex_rgba("#222a30"))
    d.rounded_rectangle((22, 24, 40, 44), radius=4, fill=RUST_D)
    d.rounded_rectangle((25, 27, 37, 41), radius=3, fill=RUST)
    for (rx, ry) in ((24, 20), (38, 20), (24, 46), (38, 46)):
        d.ellipse((rx, ry, rx + 3, ry + 3), fill=INK)
    # helmet with visor slit
    d.ellipse((24, 24, 46, 46), fill=STEEL)
    d.chord((24, 24, 46, 46), 20, 160, fill=STEEL_D)
    d.rounded_rectangle((38, 31, 47, 39), radius=2, fill=INK)
    d.rectangle((40, 33, 46, 35), fill=BLOOD)
    # arms + fists
    for ay, hand_y in ((20, 14), (48, 54)):
        d.line((34, ay, 48, hand_y), fill=INK, width=15)
        d.line((34, ay, 48, hand_y), fill=RUST_D, width=10)
        d.ellipse((46, hand_y - 9, 64, hand_y + 9), fill=BONE)
        d.chord((46, hand_y - 9, 64, hand_y + 9), 30, 150, fill=SAND)
        for kx in (51, 56, 61):
            d.ellipse((kx, hand_y - 6, kx + 2, hand_y - 2), fill=INK)
    return _outline(img, 3)


def make_foreman() -> Image.Image:
    """FOREMAN boss: industrial exo-loader mech, hazard stripes, saw + clamp. 128x128."""
    S = 128
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)
    # exhaust stacks at the back
    for sy in (30, 98):
        d.ellipse((8, sy - 8, 26, sy + 8), fill=INK)
        d.ellipse((12, sy - 4, 22, sy + 4), fill=STEEL_D)
    # hydraulic arms (top: saw, bottom: clamp)
    d.line((52, 22, 108, 26), fill=INK, width=20)
    d.line((52, 22, 108, 26), fill=STEEL, width=14)
    d.ellipse((44, 12, 64, 32), fill=RUST_D)          # shoulder joint
    d.line((52, 106, 108, 102), fill=INK, width=20)
    d.line((52, 106, 108, 102), fill=STEEL, width=14)
    d.ellipse((44, 96, 64, 116), fill=RUST_D)
    # saw disc with teeth
    d.ellipse((96, 8, 128, 40), fill=INK)
    for k in range(8):
        ang = k * pi / 4.0
        tx = 112 + cos(ang) * 17.0
        ty = 24 + sin(ang) * 17.0
        d.polygon([(tx - 4, ty + 4), (tx, ty - 5), (tx + 4, ty + 4)], fill=BONE)
    d.ellipse((102, 14, 122, 34), fill=STEEL)
    d.ellipse((108, 20, 116, 28), fill=INK)
    # clamp claw (two pincers)
    d.polygon([(104, 94), (126, 88), (120, 100)], fill=BONE)
    d.polygon([(104, 110), (126, 116), (120, 104)], fill=BONE)
    d.ellipse((108, 102, 118, 112), fill=BONE)
    # chassis
    d.rounded_rectangle((30, 38, 98, 90), radius=10, fill=STEEL_D)
    d.rounded_rectangle((35, 43, 93, 85), radius=7, fill=STEEL)
    # hazard stripe band
    for k in range(5):
        x0 = 42 + k * 10
        d.polygon([(x0, 66), (x0 + 5, 66), (x0 + 1, 82), (x0 - 4, 82)], fill=RUST)
    d.rectangle((38, 64, 90, 66), fill=INK)
    d.rectangle((38, 82, 90, 84), fill=INK)
    # vents
    for k in range(3):
        d.line((42 + k * 8, 46, 42 + k * 8, 60), fill=INK, width=3)
    # cockpit canopy at the front with cyan glass
    d.rounded_rectangle((72, 46, 102, 82), radius=6, fill=INK)
    d.rounded_rectangle((76, 50, 98, 78), radius=4, fill=CYAN)
    d.chord((76, 50, 98, 78), 20, 160, fill=A.hex_rgba("#2d9aa6"))
    _shade(d, (76, 50, 98, 78), A.hex_rgba("#1f7f8b"))
    d.line((80, 54, 92, 54), fill=BONE, width=2)
    return _outline(img, 4)


def make_matriarch() -> Image.Image:
    """MATRIARCH boss: hive queen - swollen abdomen, bone crown, six legs. 128x128."""
    S = 128
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)
    # legs (three per side, ink + bone)
    for i, (ly, tipx, tipy) in enumerate(((34, 44, 6), (56, 26, 18), (86, 34, 122))):
        d.line((72, ly, tipx, tipy), fill=INK, width=11)
        d.line((72, ly, tipx, tipy), fill=BONE, width=6)
    for ly, tipx, tipy in ((64, 30, 96), (96, 44, 74), (110, 58, 60)):
        d.line((86, ly, tipx, tipy), fill=INK, width=10)
        d.line((86, ly, tipx, tipy), fill=BONE, width=5)
    # abdomen sac with glowing green pustules
    d.ellipse((4, 28, 76, 100), fill=RUST_D)
    d.chord((4, 28, 76, 100), 20, 160, fill=A.hex_rgba("#5a2318"))
    for (px, py, pr) in ((26, 50, 12), (46, 66, 15), (24, 80, 10), (50, 44, 8)):
        d.ellipse((px - pr, py - pr, px + pr, py + pr), fill=A.hex_rgba("#6ea82c"))
        d.ellipse((px - pr + 3, py - pr + 3, px + pr - 3, py + pr - 3), fill=A.hex_rgba("#a8e04a"))
        d.ellipse((px - 3, py - 4, px + 2, py), fill=BONE)
    # thorax plates
    d.ellipse((60, 36, 102, 92), fill=A.hex_rgba(P["sand_dark"]))
    d.chord((60, 36, 102, 92), 20, 160, fill=RUST_D)
    for k in range(3):
        d.arc((64 + k * 2, 40 + k * 6, 100, 88 - k * 6), 250, 290 + 0, fill=BONE, width=3)
    # head with bone crown, four red eyes, mandibles
    d.ellipse((92, 44, 122, 84), fill=BONE)
    d.chord((92, 44, 122, 84), 20, 160, fill=SAND)
    for (ex, ey) in ((104, 54), (112, 56), (104, 72), (112, 70)):
        d.ellipse((ex, ey, ex + 5, ey + 5), fill=BLOOD)
    for k in range(3):
        d.polygon([(96 + k * 7, 46), (100 + k * 7, 34), (104 + k * 7, 46)], fill=BONE)
    d.polygon([(116, 60), (128, 66), (118, 68)], fill=INK)
    d.polygon([(116, 68), (128, 62), (118, 76)], fill=INK)
    return _outline(img, 4)


def make_white(im: Image.Image) -> Image.Image:
    """White silhouette (same alpha) for the hit-flash overlay."""
    r, g, b, a = im.split()
    w = Image.new("L", im.size, 255)
    return Image.merge("RGBA", (w, w, w, a))


# --- environment ----------------------------------------------------------

def make_wall_tile() -> Image.Image:
    """64x64 tileable rust-plate tile: plate seams, bevels, bolts."""
    S = 64
    rng = random.Random(7)
    img = Image.new("RGBA", (S, S), RUST_D)
    d = ImageDraw.Draw(img)
    for py in (0, 32):
        for px in (0, 32):
            d.line((px + 3, py + 4, px + 29, py + 4), fill=RUST, width=2)
            d.line((px + 3, py + 4, px + 3, py + 29), fill=RUST, width=2)
            d.line((px + 6, py + 28, px + 28, py + 28), fill=A.hex_rgba("#4a1c12"), width=2)
            for (bx, by) in ((px + 24, py + 24), (px + 8, py + 8)):
                d.ellipse((bx, by, bx + 4, by + 4), fill=INK)
    for v in (0, 32):
        d.line((0, v, S, v), fill=INK, width=3)
        d.line((v, 0, v, S), fill=INK, width=3)
    for _ in range(4):
        x, y = rng.randint(8, 46), rng.randint(8, 46)
        d.line((x, y, x + rng.randint(4, 9), y + rng.randint(-2, 2)), fill=INK, width=2)
    return img


def make_floor_tile() -> Image.Image:
    """64x64 tileable desert floor. Drawn on RGB: PIL does not alpha-blend, so
    semi-transparent fills on RGBA would punch holes instead of tinting."""
    S = 64
    rng = random.Random(11)
    base = A.hex_rgba("#c9a66b")[:3]
    img = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(img)
    light = A.hex_rgba("#cfae76")[:3]
    dark = A.hex_rgba("#b3945c")[:3]
    darker = A.hex_rgba("#8f7245")[:3]
    lite_speck = A.hex_rgba("#d8bd85")[:3]
    # subtle large patches (wrapped), solid blended tones
    for _ in range(4):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(7, 12)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse((x + ox - r, y + oy - r, x + ox + r, y + oy + r), fill=light)
    # fine speckle (wrapped)
    for _ in range(34):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(0.6, 1.4)
        col = dark if rng.random() < 0.7 else lite_speck
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse((x + ox - r, y + oy - r, x + ox + r, y + oy + r), fill=col)
    # a pebble with a highlight
    x, y = rng.uniform(12, S - 12), rng.uniform(12, S - 12)
    r = rng.uniform(1.8, 2.4)
    d.ellipse((x - r, y - r, x + r, y + r), fill=darker)
    d.arc((x - r, y - r, x + r, y + r), 200, 320, fill=A.hex_rgba("#dcc38d")[:3], width=1)
    return img.convert("RGBA")


def make_prop_barrel() -> Image.Image:
    img = A.new_layer((36, 36))
    d = ImageDraw.Draw(img)
    d.ellipse((4, 4, 32, 32), fill=RUST)
    d.chord((4, 4, 32, 32), 20, 160, fill=RUST_D)
    d.ellipse((9, 9, 27, 27), outline=INK, width=3)
    d.ellipse((14, 14, 22, 22), fill=A.hex_rgba("#8a3520"))
    d.ellipse((17, 17, 19, 19), fill=CYAN)
    return _outline(img, 3)


def make_prop_crate() -> Image.Image:
    img = A.new_layer((50, 50))
    d = ImageDraw.Draw(img)
    d.rectangle((4, 4, 46, 46), fill=SAND)
    d.chord((4, 4, 46, 46), 20, 160, fill=A.hex_rgba(P["sand_dark"]))
    d.line((8, 8, 42, 42), fill=RUST_D, width=5)
    d.line((42, 8, 8, 42), fill=RUST_D, width=5)
    d.rectangle((8, 8, 42, 42), outline=INK, width=3)
    d.ellipse((10, 10, 15, 15), fill=INK)
    d.ellipse((35, 35, 40, 40), fill=INK)
    return _outline(img, 3)


def make_prop_rock() -> Image.Image:
    img = A.new_layer((46, 38))
    d = ImageDraw.Draw(img)
    d.polygon([(4, 26), (12, 10), (26, 6), (40, 14), (42, 28), (26, 34), (10, 33)], fill=SAND)
    d.polygon([(12, 10), (26, 6), (40, 14), (28, 18), (14, 18)], fill=A.hex_rgba("#d8bd85"))
    d.polygon([(10, 33), (26, 34), (42, 28), (30, 24), (16, 26)], fill=A.hex_rgba(P["sand_dark"]))
    d.line((18, 14, 24, 22), fill=A.hex_rgba(P["sand_dark"]), width=2)
    return _outline(img, 3)


def make_prop_bones() -> Image.Image:
    img = A.new_layer((46, 30))
    d = ImageDraw.Draw(img)
    d.ellipse((4, 8, 20, 24), fill=BONE)
    d.rectangle((9, 18, 15, 24), fill=SAND)
    d.ellipse((8, 12, 11, 15), fill=INK)
    d.ellipse((14, 12, 17, 15), fill=INK)
    for i in range(3):
        x = 24 + i * 6
        d.arc((x, 8 + i, x + 12, 24 - i), 250, 80, fill=BONE, width=3)
    return _outline(img, 2)


def make_prop_sign() -> Image.Image:
    img = A.new_layer((44, 52))
    d = ImageDraw.Draw(img)
    d.rectangle((20, 22, 25, 50), fill=RUST_D)
    d.polygon([(4, 6), (36, 6), (42, 15), (36, 24), (4, 24)], fill=BONE)
    d.chord((4, 6, 36, 24), 20, 160, fill=SAND)
    d.line((10, 12, 28, 12), fill=INK, width=2)
    d.line((10, 18, 22, 18), fill=INK, width=2)
    return _outline(img, 3)


def make_prop_vendor() -> Image.Image:
    """Vending machine (64x84): cyan screen, stocked rows."""
    img = A.new_layer((64, 84))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((4, 4, 60, 80), radius=4, fill=STEEL_D)
    d.rectangle((8, 8, 56, 30), fill=INK)
    d.rectangle((10, 10, 54, 28), fill=CYAN)
    d.rectangle((12, 14, 40, 18), fill=BONE)
    d.rectangle((12, 21, 30, 24), fill=INK)
    for row in range(2):
        for col in range(3):
            x = 10 + col * 16
            y = 38 + row * 16
            d.rectangle((x, y, x + 12, y + 11), fill=RUST if (row + col) % 2 == 0 else SAND)
            d.rectangle((x, y, x + 12, y + 11), outline=INK, width=2)
    d.rectangle((10, 68, 54, 76), fill=INK)
    return _outline(img, 3)


def make_prop_medic() -> Image.Image:
    """Field medic station (64x84): bone canopy, blood-red cross."""
    img = A.new_layer((64, 84))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((4, 12, 60, 80), radius=6, fill=BONE)
    d.chord((4, 12, 60, 80), 20, 160, fill=SAND)
    d.rectangle((26, 26, 38, 56), fill=BLOOD)
    d.rectangle((17, 35, 47, 47), fill=BLOOD)
    d.rectangle((26, 26, 38, 56), outline=INK, width=2)
    d.rectangle((17, 35, 47, 47), outline=INK, width=2)
    d.rectangle((14, 66, 50, 76), fill=STEEL_D)
    return _outline(img, 3)


def make_muzzle() -> Image.Image:
    w, h = 36, 24
    img = A.new_layer((w, h))
    d = ImageDraw.Draw(img)
    cx, cy = 6, h // 2
    d.polygon([(cx, cy), (cx + 10, cy - 10), (cx + 8, cy - 3), (w - 1, cy), (cx + 8, cy + 3), (cx + 10, cy + 10)],
              fill=A.hex_rgba("#ffd35a"))
    d.polygon([(cx + 2, cy), (cx + 10, cy - 5), (cx + 10, cy + 5)], fill=BONE)
    return _outline(img, 2)


def make_dust() -> Image.Image:
    img = A.new_layer((10, 10))
    ImageDraw.Draw(img).ellipse((1, 1, 9, 9), fill=A.hex_rgba(P["bone"], 210))
    return img


def make_shadow() -> Image.Image:
    img = A.new_layer((48, 26))
    ImageDraw.Draw(img).ellipse((2, 2, 46, 24), fill=A.hex_rgba(P["ink"], 120))
    return img.filter(ImageFilter.GaussianBlur(2.5))


def make_preview(items: list[tuple[str, Image.Image]]) -> Image.Image:
    """Contact sheet at 3x for quick visual review (not shipped)."""
    scale = 3
    pad = 10
    w = sum(i.width for _, i in items) * scale + pad * (len(items) + 1)
    h = max(i.height for _, i in items) * scale + pad * 2
    sheet = Image.new("RGBA", (w, h), (73, 68, 62, 255))
    x = pad
    for _, im in items:
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        sheet.alpha_composite(big, (x, pad + (h - pad * 2 - big.height) // 2))
        x += big.width + pad
    return sheet


def build_all() -> dict[str, Image.Image]:
    sprites = {
        "sprites/player.png": make_player(),
        "sprites/raider.png": make_raider(),
        "sprites/skitter.png": make_skitter(),
        "sprites/warden.png": make_warden(),
        "sprites/sentry.png": make_sentry(),
        "sprites/stinger.png": make_stinger(),
        "sprites/brute.png": make_brute(),
        "sprites/foreman.png": make_foreman(),
        "sprites/matriarch.png": make_matriarch(),
        "sprites/wall_rust.png": make_wall_tile(),
        "sprites/floor_sand.png": make_floor_tile(),
        "sprites/prop_barrel.png": make_prop_barrel(),
        "sprites/prop_crate.png": make_prop_crate(),
        "sprites/prop_rock.png": make_prop_rock(),
        "sprites/prop_bones.png": make_prop_bones(),
        "sprites/prop_sign.png": make_prop_sign(),
        "sprites/prop_vendor.png": make_prop_vendor(),
        "sprites/prop_medic.png": make_prop_medic(),
        "fx/muzzle.png": make_muzzle(),
        "fx/dust.png": make_dust(),
        "fx/shadow.png": make_shadow(),
    }
    for base in ("player", "raider", "skitter", "warden", "sentry", "stinger", "brute", "foreman", "matriarch"):
        sprites[f"sprites/{base}_white.png"] = make_white(sprites[f"sprites/{base}.png"])
    return sprites


def main() -> None:
    sprites = build_all()
    for rel, im in sprites.items():
        A.save(im, rel)
    sheet = make_preview([
        ("player", sprites["sprites/player.png"]),
        ("raider", sprites["sprites/raider.png"]),
        ("skitter", sprites["sprites/skitter.png"]),
        ("warden", sprites["sprites/warden.png"]),
        ("barrel", sprites["sprites/prop_barrel.png"]),
        ("crate", sprites["sprites/prop_crate.png"]),
        ("rock", sprites["sprites/prop_rock.png"]),
        ("bones", sprites["sprites/prop_bones.png"]),
        ("sign", sprites["sprites/prop_sign.png"]),
        ("vendor", sprites["sprites/prop_vendor.png"]),
        ("medic", sprites["sprites/prop_medic.png"]),
        ("wall", sprites["sprites/wall_rust.png"]),
        ("floor", sprites["sprites/floor_sand.png"]),
    ])
    prev = A.ROOT / "build" / "art_preview.png"
    prev.parent.mkdir(exist_ok=True)
    sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(prev)
    print("preview:", prev)


if __name__ == "__main__":
    main()
