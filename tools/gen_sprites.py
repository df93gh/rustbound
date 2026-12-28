"""Generate Rustbound's core gameplay sprites (top-down, inked cel style).

Everything faces +X (right) so actors can simply rotate to their aim direction.
Run: python3 tools/gen_sprites.py
"""
from __future__ import annotations

import math
import random

from PIL import Image, ImageDraw, ImageFilter

import artlib as A
from artlib import PALETTE as P

INK = A.hex_rgba(P["ink"])


def _outline_shape(layer: Image.Image, width: int = 3) -> Image.Image:
    return A.ink_outline(layer, width)


def _shade_half(d: ImageDraw.ImageDraw, box: tuple[int, int, int, int], dark: str, top_frac: float = 0.55) -> None:
    """Hard two-tone shading: fill the lower part of an ellipse bbox with `dark`."""
    x0, y0, x1, y1 = box
    h = y1 - y0
    d.chord((x0, y0, x1, y1), 0, 180, fill=A.hex_rgba(dark))
    # chord(0..180) covers the bottom half; pull it up a touch for a 55/45 split
    if top_frac > 0.5:
        cut = int(y0 + h * (top_frac - 0.5))
        d.rectangle((x0, cut, x1, y0 + h // 2 + 2), fill=A.hex_rgba(dark))


def make_player() -> Image.Image:
    """Ruster: rust jacket, bone hat, sidearm forward. One layer, one ink pass."""
    S = 48
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)

    # backpack (behind the torso, reads as bulk from above)
    d.rounded_rectangle((7, 15, 20, 33), radius=4, fill=A.hex_rgba(P["steel_dark"]))
    d.rectangle((9, 18, 13, 30), fill=A.hex_rgba(P["steel"]))

    # torso
    d.ellipse((11, 11, 35, 37), fill=A.hex_rgba(P["rust"]))
    d.chord((11, 11, 35, 37), 10, 170, fill=A.hex_rgba(P["rust_dark"]))

    # arms reaching forward to the grip (skin tone)
    for cy in (15, 33):
        d.ellipse((26, cy - 4, 34, cy + 4), fill=A.hex_rgba(P["bone"]))

    # sidearm, pointing +X
    d.rectangle((31, 21, 45, 27), fill=A.hex_rgba(P["steel"]))
    d.rectangle((43, 22, 47, 26), fill=A.hex_rgba(P["ink"]))

    # head last so the hat brim sits clearly on top: wide-brim hat from above
    d.ellipse((17, 16, 33, 32), fill=A.hex_rgba(P["bone"]))
    d.chord((17, 16, 33, 32), 15, 165, fill=A.hex_rgba(P["sand"]))
    d.ellipse((22, 21, 30, 29), fill=A.hex_rgba(P["sand_dark"]))

    img = _outline_shape(img, 3)
    # tiny highlight on the hat brim
    ImageDraw.Draw(img).arc((19, 18, 29, 28), 190, 250, fill=A.hex_rgba(P["white"], 220), width=2)
    return img


def make_raider() -> Image.Image:
    """Raider: dark armor, blood bandana, long rifle, spiked shoulders."""
    S = 48
    img = A.new_layer((S, S))
    d = ImageDraw.Draw(img)

    # spiked shoulder pads
    for cy in (9, 39):
        d.polygon([(12, cy - 6), (23, cy), (12, cy + 6), (8, cy)], fill=A.hex_rgba(P["steel_dark"]))

    # bulkier torso, shaded to a dark steel rather than pure ink
    d.ellipse((9, 9, 35, 39), fill=A.hex_rgba(P["steel_dark"]))
    d.chord((9, 9, 35, 39), 10, 170, fill=A.hex_rgba("#2c343a"))

    # chest rig plate
    d.rectangle((18, 19, 27, 29), fill=A.hex_rgba(P["steel"]))

    # hands on the rifle
    for cy in (17, 31):
        d.ellipse((27, cy - 4, 34, cy + 4), fill=A.hex_rgba(P["bone"]))

    # long rifle
    d.rectangle((28, 22, 46, 26), fill=A.hex_rgba(P["steel"]))
    d.rectangle((30, 26, 35, 31), fill=A.hex_rgba(P["ink"]))
    d.rectangle((44, 23, 47, 25), fill=A.hex_rgba(P["ink"]))

    # bandana-wrapped head with bone goggles
    d.ellipse((17, 16, 32, 32), fill=A.hex_rgba(P["blood"]))
    d.chord((17, 16, 32, 32), 20, 160, fill=A.hex_rgba("#7e1c24"))
    d.rectangle((26, 20, 31, 28), fill=A.hex_rgba(P["bone"]))
    d.rectangle((28, 22, 30, 26), fill=A.hex_rgba(P["ink"]))

    return _outline_shape(img, 3)


def make_bullet() -> Image.Image:
    """Player tracer: bone tip, rust body."""
    w, h = 18, 6
    img = A.new_layer((w, h))
    d = ImageDraw.Draw(img)
    d.rectangle((1, 1, 13, 4), fill=A.hex_rgba(P["rust"]))
    d.polygon([(12, 1), (17, 2), (17, 3), (12, 4)], fill=A.hex_rgba(P["bone"]))
    return _outline_shape(img, 1)


def make_wall_tile() -> Image.Image:
    """64x64 tileable rust-plate tile for arena walls."""
    S = 64
    rng = random.Random(7)
    img = Image.new("RGBA", (S, S), A.hex_rgba(P["rust_dark"]))
    d = ImageDraw.Draw(img)
    # plate seams on a 32px grid, wrapped
    for v in (0, 32):
        d.line((0, v, S, v), fill=A.hex_rgba(P["ink"]), width=3)
        d.line((v, 0, v, S), fill=A.hex_rgba(P["ink"]), width=3)
    # bevel highlight top-left of each plate
    for py in (0, 32):
        for px in (0, 32):
            d.line((px + 4, py + 5, px + 28, py + 5), fill=A.hex_rgba(P["rust"]), width=3)
            d.line((px + 4, py + 5, px + 4, py + 28), fill=A.hex_rgba(P["rust"]), width=3)
    # rivets
    for py in (0, 32):
        for px in (0, 32):
            d.ellipse((px + 24, py + 24, px + 30, py + 30), fill=A.hex_rgba(P["ink"]))
            d.ellipse((px + 25, py + 25, px + 27, py + 26), fill=A.hex_rgba(P["steel"]))
    # scratches (kept inside the tile so it stays seamless)
    for _ in range(3):
        x, y = rng.randint(8, 48), rng.randint(8, 48)
        d.line((x, y, x + rng.randint(4, 9), y + rng.randint(-2, 2)), fill=A.hex_rgba(P["ink"]), width=2)
    return img


def make_floor_tile() -> Image.Image:
    """64x64 tileable desert floor: sand with speckle, pebbles, hairline cracks."""
    S = 64
    rng = random.Random(11)
    img = Image.new("RGBA", (S, S), A.hex_rgba(P["sand"]))
    d = ImageDraw.Draw(img)
    # speckle, wrapped so tiles repeat cleanly
    for _ in range(26):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(0.8, 1.8)
        col = P["sand_dark"] if rng.random() < 0.7 else "#d8bd85"
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse((x + ox - r, y + oy - r, x + ox + r, y + oy + r), fill=A.hex_rgba(col, 110))
    # a couple of pebbles
    for _ in range(2):
        x, y = rng.uniform(10, S - 10), rng.uniform(10, S - 10)
        r = rng.uniform(1.8, 2.8)
        d.ellipse((x - r, y - r, x + r, y + r), fill=A.hex_rgba(P["sand_dark"]))
        d.arc((x - r, y - r, x + r, y + r), 200, 320, fill=A.hex_rgba(P["bone"]), width=1)
    # hairline cracks, kept away from the edges
    for _ in range(1):
        x, y = rng.uniform(12, 44), rng.uniform(12, 44)
        pts = [(x, y)]
        for _ in range(3):
            pts.append((pts[-1][0] + rng.randint(3, 8), pts[-1][1] + rng.randint(-5, 5)))
        d.line(pts, fill=A.hex_rgba(P["sand_dark"]), width=2)
    return img


def make_muzzle() -> Image.Image:
    """Muzzle flash burst, 36x24, points +X."""
    w, h = 36, 24
    img = A.new_layer((w, h))
    d = ImageDraw.Draw(img)
    cx, cy = 6, h // 2
    d.polygon([(cx, cy), (cx + 10, cy - 10), (cx + 8, cy - 3), (w - 1, cy), (cx + 8, cy + 3), (cx + 10, cy + 10)],
              fill=A.hex_rgba("#ffd35a"))
    d.polygon([(cx + 2, cy), (cx + 10, cy - 5), (cx + 10, cy + 5)], fill=A.hex_rgba(P["bone"]))
    return _outline_shape(img, 2)


def make_dust() -> Image.Image:
    img = A.new_layer((10, 10))
    d = ImageDraw.Draw(img)
    d.ellipse((1, 1, 9, 9), fill=A.hex_rgba(P["bone"], 210))
    return img


def make_shadow() -> Image.Image:
    img = A.new_layer((48, 26))
    d = ImageDraw.Draw(img)
    d.ellipse((2, 2, 46, 24), fill=A.hex_rgba(P["ink"], 120))
    return img.filter(ImageFilter.GaussianBlur(2.5))


def make_white(im: Image.Image) -> Image.Image:
    """White silhouette of a sprite (same alpha) for the hit-flash overlay."""
    r, g, b, a = im.split()
    return Image.merge("RGBA", (
        Image.new("L", im.size, 255),
        Image.new("L", im.size, 255),
        Image.new("L", im.size, 255),
        a,
    ))


def make_preview(items: list[tuple[str, Image.Image]]) -> Image.Image:
    """Contact sheet at 4x for quick visual review (not shipped)."""
    scale = 4
    pad = 12
    w = sum(i.width for _, i in items) * scale + pad * (len(items) + 1)
    h = max(i.height for _, i in items) * scale + pad * 2
    sheet = Image.new("RGBA", (w, h), (73, 68, 62, 255))
    x = pad
    for _, im in items:
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        sheet.alpha_composite(big, (x, pad + (h - pad * 2 - big.height) // 2))
        x += big.width + pad
    return sheet


def main() -> None:
    sprites = {
        "sprites/player.png": make_player(),
        "sprites/raider.png": make_raider(),
        "sprites/bullet.png": make_bullet(),
        "sprites/wall_rust.png": make_wall_tile(),
        "sprites/floor_sand.png": make_floor_tile(),
        "fx/muzzle.png": make_muzzle(),
        "fx/dust.png": make_dust(),
        "fx/shadow.png": make_shadow(),
    }
    sprites["sprites/player_white.png"] = make_white(sprites["sprites/player.png"])
    sprites["sprites/raider_white.png"] = make_white(sprites["sprites/raider.png"])
    for rel, im in sprites.items():
        A.save(im, rel)
    sheet = make_preview([
        ("player", sprites["sprites/player.png"]),
        ("raider", sprites["sprites/raider.png"]),
        ("bullet", sprites["sprites/bullet.png"]),
        ("muzzle", sprites["fx/muzzle.png"]),
        ("wall", sprites["sprites/wall_rust.png"]),
        ("floor", sprites["sprites/floor_sand.png"]),
    ])
    prev = A.ROOT / "build" / "art_preview.png"
    prev.parent.mkdir(exist_ok=True)
    sheet.save(prev)
    print("preview:", prev)


if __name__ == "__main__":
    main()
