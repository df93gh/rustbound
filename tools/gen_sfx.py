"""Synthesize Rustbound's SFX as WAV files (stdlib only, deterministic).

Run: python3 tools/gen_sfx.py
Output: assets/audio/sfx/<name>.wav (mono, 22050 Hz, 16-bit)
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio" / "sfx"
SR = 22050


def _write(name: str, samples: list[float], peak: float = 0.9) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    top = max((abs(s) for s in samples), default=1.0) or 1.0
    gain = peak / top
    data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print(f"wrote sfx/{name}.wav ({len(samples) / SR:.2f}s)")


def _n(dur: float) -> int:
    return int(dur * SR)


def _lowpass(samples: list[float], alpha: float) -> list[float]:
    out, prev = [], 0.0
    for s in samples:
        prev += alpha * (s - prev)
        out.append(prev)
    return out


def _sine(dur: float, f0: float, f1: float | None = None, phase: float = 0.0) -> list[float]:
    f1 = f0 if f1 is None else f1
    out, ph = [], phase
    for i in range(_n(dur)):
        t = i / _n(dur)
        f = f0 + (f1 - f0) * t
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph))
    return out


def _saw(dur: float, f0: float, f1: float) -> list[float]:
    out, ph = [], 0.0
    for i in range(_n(dur)):
        t = i / _n(dur)
        f = f0 + (f1 - f0) * t
        ph = (ph + f / SR) % 1.0
        out.append(2.0 * ph - 1.0)
    return out


def _noise(dur: float, rng: random.Random) -> list[float]:
    return [rng.uniform(-1.0, 1.0) for _ in range(_n(dur))]


def _env(samples: list[float], attack: float, decay: float) -> list[float]:
    """attack/decay are time constants in seconds (exponential)."""
    out = []
    n = len(samples)
    for i, s in enumerate(samples):
        t = i / SR
        a = min(1.0, t / attack) if attack > 0 else 1.0
        d = math.exp(-t / decay) if decay > 0 else 1.0
        out.append(s * a * d)
    return out


def _mix(*layers: list[float]) -> list[float]:
    n = max(len(x) for x in layers)
    out = [0.0] * n
    for lay in layers:
        for i, s in enumerate(lay):
            out[i] += s
    return out


def _cat(*layers: list[float]) -> list[float]:
    out: list[float] = []
    for lay in layers:
        out.extend(lay)
    return out


def _pad(layer: list[float], seconds: float) -> list[float]:
    return layer + [0.0] * _n(seconds)


def main() -> None:
    rng = random.Random(1234)

    # Gunshot: noise crack + pitched-down body thump
    crack = _env(_lowpass(_noise(0.14, rng), 0.55), 0.0005, 0.035)
    body = _env(_sine(0.14, 240, 70), 0.001, 0.05)
    _write("shoot", _mix([s * 0.9 for s in crack], [s * 0.7 for s in body]), 0.85)

    # Enemy hit: short bright click + tiny noise tick
    click = _env(_sine(0.05, 1100, 700), 0.0005, 0.012)
    tick = _env(_lowpass(_noise(0.05, rng), 0.8), 0.0005, 0.008)
    _write("hit", _mix(click, [s * 0.5 for s in tick]), 0.75)

    # Enemy death: descending saw + noise burst, short tail
    saw = _env(_saw(0.34, 320, 55), 0.002, 0.11)
    burst = _env(_lowpass(_noise(0.2, rng), 0.35), 0.001, 0.05)
    _write("enemy_die", _mix([s * 0.8 for s in saw], burst), 0.85)

    # Player hurt: low square-ish growl
    growl = _env([math.copysign(abs(s) ** 0.6, s) for s in _saw(0.26, 170, 80)], 0.002, 0.09)
    _write("hurt", growl, 0.8)

    # Dash: whoosh = band-limited noise with a swell
    whoosh = _lowpass(_noise(0.26, rng), 0.18)
    swelled = []
    for i, s in enumerate(whoosh):
        t = i / len(whoosh)
        swelled.append(s * math.sin(math.pi * t) ** 1.5)
    _write("dash", swelled, 0.6)

    # Reload: two mechanical clicks 0.12s apart
    def clack(pitch: float) -> list[float]:
        return _mix(_env(_sine(0.03, pitch, pitch * 0.6), 0.0005, 0.008),
                    [s * 0.6 for s in _env(_lowpass(_noise(0.03, rng), 0.9), 0.0005, 0.006)])

    _write("reload", _cat(clack(520.0), _pad([], 0.10), clack(380.0)), 0.55)

    # Reload done: clack + rising blip
    blip = _env(_sine(0.12, 620, 940), 0.002, 0.05)
    _write("reload_done", _cat(clack(430.0), _pad(blip, 0.0)), 0.6)

    # UI click
    _write("ui_click", _env(_sine(0.05, 760, 520), 0.001, 0.016), 0.5)

    # Wave start: low two-tone horn
    horn = _mix(_sine(0.55, 110.0), [s * 0.6 for s in _sine(0.55, 165.0)])
    _write("wave", _env(horn, 0.05, 0.35), 0.7)

    # Wave cleared: rising three-note chime
    notes = []
    for f in (440.0, 554.0, 659.0):
        notes += _env(_sine(0.12, f), 0.004, 0.07)
        notes += _n(0.02) * [0.0]
    _write("wave_clear", notes, 0.5)


if __name__ == "__main__":
    main()
