"""Generate the Rustbound app icon (512x512) - an inked vault-door eye.

Run: python3 tools/gen_icon.py
"""
from __future__ import annotations

import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import artlib as A
from artlib import PALETTE as P

S = 512
OUT = "ui/icon.png"


def main() -> None:
    rng = random.Random(9)
    img = Image.new("RGBA", (S, S), A.hex_rgba(P["ink"]))

    # Background: faint rust halftone growing toward the corners.
    dots = A.halftone_mask((S, S), spacing=14, angle=32.0, radius=0.30)
    field = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(field)
    for i in range(S):
        d.line((0, i, S, i), fill=int(110 * (abs(i - S / 2) / (S / 2)) ** 1.5))
    bg_dots = Image.new("RGBA", (S, S), A.hex_rgba(P["rust_dark"]))
    bg_dots.putalpha(dots.point(lambda v: v * 70 // 255))
    img.alpha_composite(bg_dots)

    cx = cy = S // 2

    # Vault door: gear outer rim, rust.
    layer = A.new_layer((S, S))
    d = ImageDraw.Draw(layer)
    rim = A.gear_points(cx, cy, 212, 182, 12, tooth_frac=0.55)
    d.polygon(A.wobble_points(rim, 1.5, rng), fill=A.hex_rgba(P["rust"]))
    img.alpha_composite(A.ink_outline(layer, 9))

    # Door body: steel ring + dark inner disc, with hard two-tone shading.
    layer = A.new_layer((S, S))
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - 168, cy - 168, cx + 168, cy + 168), fill=A.hex_rgba(P["steel"]))
    d.pieslice((cx - 168, cy - 168, cx + 168, cy + 168), 20, 130, fill=A.hex_rgba(P["steel_dark"]))
    d.ellipse((cx - 112, cy - 112, cx + 112, cy + 112), fill=A.hex_rgba(P["ink"]))

    # Rivets around the steel ring.
    for i in range(8):
        a = i * 3.14159 / 4 + 0.39
        rx, ry = cx + 140 * math.cos(a), cy + 140 * math.sin(a)
        d.ellipse((rx - 7, ry - 7, rx + 7, ry + 7), fill=A.hex_rgba(P["ink"]))
    body = A.ink_outline(layer, 6)
    img.alpha_composite(body)

    # The eye: cyan almond (lens of two circles) with a bone slit pupil.
    # Glow first, clipped to the door's inner disc so the steel ring stays clean.
    glow = A.new_layer((S, S))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((cx - 128, cy - 70, cx + 128, cy + 70), fill=A.hex_rgba(P["heliocyan"], 170))
    glow = glow.filter(ImageFilter.GaussianBlur(22))
    disc = Image.new("L", (S, S), 0)
    ImageDraw.Draw(disc).ellipse((cx - 112, cy - 112, cx + 112, cy + 112), fill=255)
    glow.putalpha(ImageChops.multiply(glow.getchannel("A"), disc))
    img.alpha_composite(glow)

    layer = A.new_layer((S, S))
    d = ImageDraw.Draw(layer)
    lid_a = Image.new("L", (S, S), 0)
    lid_b = Image.new("L", (S, S), 0)
    ImageDraw.Draw(lid_a).ellipse((cx - 190, cy - 236, cx + 190, cy - 44), fill=255)
    ImageDraw.Draw(lid_b).ellipse((cx - 190, cy + 44, cx + 190, cy + 236), fill=255)
    lid = ImageChops.multiply(lid_a, lid_b)
    d.bitmap((0, 0), lid, fill=A.hex_rgba(P["heliocyan"]))
    # iris + slit
    d.ellipse((cx - 32, cy - 32, cx + 32, cy + 32), fill=A.hex_rgba(P["ink"]))
    d.rounded_rectangle((cx - 10, cy - 24, cx + 10, cy + 24), radius=10, fill=A.hex_rgba(P["bone"]))
    d.ellipse((cx - 6, cy - 20, cx + 1, cy - 8), fill=A.hex_rgba(P["white"]))
    img.alpha_composite(A.ink_outline(layer, 7))

    A.save(img.convert("RGBA"), OUT)
    # Android launcher icon must be exactly 192x192.
    A.save(img.resize((192, 192), Image.LANCZOS).convert("RGBA"), "ui/icon_192.png")


if __name__ == "__main__":
    main()
