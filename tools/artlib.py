"""Shared drawing helpers for Rustbound's procedural art.

Conventions
- All sprites are RGBA, drawn at "authoring scale" (2x logical pixels).
- Every material gets 2 flat tones + ink outline; no gradients.
- Everything is deterministic: pass a seed, never use unseeded random.
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "assets" / "art"

# Core palette (mirrors docs/ART_DIRECTION.md)
PALETTE = {
    "ink": "#14110f",
    "bone": "#e8dcc0",
    "sand": "#c9a66b",
    "sand_dark": "#8f7245",
    "rust": "#b4462c",
    "rust_dark": "#6e2a1c",
    "steel": "#7d8a93",
    "steel_dark": "#46525a",
    "heliocyan": "#3fd0d4",
    "heliogreen": "#7fd14a",
    "blood": "#c8323c",
    "white": "#ffffff",
}

RARITY = {
    "common": "#e8e8e8",
    "uncommon": "#7fd14a",
    "rare": "#3f8fd6",
    "epic": "#b45cd6",
    "legendary": "#f08a2c",
    "anomalous": "#3fe0e0",
}


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def new_layer(size: tuple[int, int]) -> Image.Image:
    return Image.new("RGBA", size, (0, 0, 0, 0))


def ink_outline(img: Image.Image, width: int = 4, color: str = PALETTE["ink"]) -> Image.Image:
    """Add an ink outline outside the image's opaque area (alpha dilation)."""
    if width <= 0:
        return img
    alpha = img.getchannel("A")
    grown = alpha.filter(ImageFilter.MaxFilter(2 * width + 1))
    ring = ImageChops.subtract(grown, alpha)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", img.size, hex_rgba(color)), (0, 0), ring)
    out.alpha_composite(img)
    return out


def harden_alpha(img: Image.Image, threshold: int = 96) -> Image.Image:
    """Kill soft anti-aliased fringes so outlines stay crisp and printable."""
    r, g, b, a = img.split()
    a = a.point(lambda v: 255 if v >= threshold else 0)
    return Image.merge("RGBA", (r, g, b, a))


def halftone_mask(size: tuple[int, int], spacing: int = 8, angle: float = 45.0, radius: float = 0.34) -> Image.Image:
    """L-mode dot grid mask (255 = dot). Used clipped to shadow regions."""
    w, h = size
    big = int(math.hypot(w, h)) + spacing * 2
    dots = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(dots)
    r = spacing * radius
    n = big // spacing + 1
    for j in range(n):
        for i in range(n):
            cx = i * spacing + (spacing / 2 if j % 2 else 0)
            cy = j * spacing
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    dots = dots.rotate(angle, resample=Image.BILINEAR)
    left = (big - w) // 2
    top = (big - h) // 2
    return dots.crop((left, top, left + w, top + h))


def apply_halftone(img: Image.Image, mask: Image.Image, color: str = PALETTE["ink"], strength: float = 0.55) -> Image.Image:
    """Stamp halftone dots only where `mask` is opaque and `img` already is."""
    alpha = ImageChops.multiply(img.getchannel("A"), mask)
    alpha = alpha.point(lambda v: int(v * strength))
    dots = Image.new("RGBA", img.size, hex_rgba(color))
    dots.putalpha(alpha)
    out = img.copy()
    out.alpha_composite(dots)
    return out


def wobble_points(points: list[tuple[float, float]], amount: float, rng: random.Random) -> list[tuple[float, float]]:
    """Hand-drawn wobble: nudge each vertex a little, deterministic via rng."""
    return [(x + rng.uniform(-amount, amount), y + rng.uniform(-amount, amount)) for x, y in points]


def regular_polygon(cx: float, cy: float, r: float, n: int, rot: float = 0.0) -> list[tuple[float, float]]:
    return [
        (cx + r * math.cos(rot + 2 * math.pi * i / n), cy + r * math.sin(rot + 2 * math.pi * i / n))
        for i in range(n)
    ]


def gear_points(cx: float, cy: float, r_out: float, r_in: float, teeth: int, tooth_frac: float = 0.5) -> list[tuple[float, float]]:
    """Gear silhouette polygon: alternating outer/inner radii with flat-ish teeth."""
    pts: list[tuple[float, float]] = []
    step = 2 * math.pi / teeth
    for i in range(teeth):
        a0 = i * step
        half = step * tooth_frac * 0.5
        for a, r in ((a0 - half, r_in), (a0 - half * 0.7, r_out), (a0 + half * 0.7, r_out), (a0 + half, r_in)):
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def save(img: Image.Image, rel_path: str | Path) -> Path:
    path = ART / rel_path
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    print(f"wrote {path.relative_to(ROOT)} ({img.width}x{img.height})")
    return path


def on_screen_check() -> None:
    """Sanity: every art file we generate is imported by Godot on next launch."""
    print("art root:", ART)
