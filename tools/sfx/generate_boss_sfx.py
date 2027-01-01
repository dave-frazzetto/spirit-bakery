#!/usr/bin/env python3
"""Generates the PLACEHOLDER scream of the boss (assets/audio/sfx/boss_scream.wav) with the standard library only.

Run from the repo root:  python3 tools/sfx/generate_boss_sfx.py
A rough monster scream: three detuned saw voices that leap up and fall again, shaken fast so they sound torn, breath
noise over them, all through the three resonances of a wide open throat, with a low growl under it. 16-bit mono 44.1 kHz,
the same file every run. Replace the WAV with a real recording whenever you like: the game reads it from `scream` in
data/dungeon/boss_summon.tres.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join("assets", "audio", "sfx")
SECONDS = 2.2


def glide(t: float, points: list[tuple[float, float]]) -> float:
    """The value at t of a line through (time, value) points, eased between them."""
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0)
            return v0 + (v1 - v0) * (0.5 - 0.5 * math.cos(math.pi * k))
    return points[-1][1]


def resonate(samples: list[float], freq: float, q: float) -> list[float]:
    """A band-pass (RBJ cookbook, peak gain 1)."""
    w = 2 * math.pi * freq / RATE
    alpha = math.sin(w) / (2 * q)
    a0 = 1 + alpha
    b0, a1, a2 = alpha / a0, -2 * math.cos(w) / a0, (1 - alpha) / a0
    x1 = x2 = y1 = y2 = 0.0
    out = []
    for x in samples:
        y = b0 * (x - x2) - a1 * y1 - a2 * y2
        x1, x2, y1, y2 = x, x1, y, y1
        out.append(y)
    return out


def scream() -> list[float]:
    rng = random.Random(197)
    n = int(RATE * SECONDS)
    pitch = [(0.0, 150.0), (0.16, 430.0), (0.9, 520.0), (1.5, 330.0), (SECONDS, 95.0)]
    loudness = [(0.0, 0.0), (0.07, 1.0), (1.1, 0.95), (1.6, 0.5), (SECONDS, 0.0)]
    phases = [0.0, 0.33, 0.71]
    detune = [1.0, 1.013, 0.744]
    growl = wobble = 0.0
    raw, low = [], []
    for i in range(n):
        t = i / RATE
        if i % 200 == 0:
            wobble = 0.8 * wobble + 0.2 * rng.uniform(-0.25, 0.25)
        f = glide(t, pitch) * (1.0 + 0.03 * math.sin(2 * math.pi * 7.0 * t) + wobble)
        voice = 0.0
        for v in range(3):
            phases[v] = (phases[v] + f * detune[v] / RATE) % 1.0
            voice += 2.0 * phases[v] - 1.0
        torn = 0.6 + 0.4 * math.sin(2 * math.pi * 43.0 * t + 2.0 * math.sin(2 * math.pi * 11.0 * t))
        raw.append((voice / 3.0 * torn + 0.45 * rng.uniform(-1.0, 1.0)) * glide(t, loudness))
        growl = (growl + f * 0.25 / RATE) % 1.0
        low.append(math.sin(2 * math.pi * growl) * torn * glide(t, loudness))
    throat = [resonate(raw, 850.0, 3.0), resonate(raw, 1500.0, 4.0), resonate(raw, 2900.0, 4.0)]
    out = []
    for i in range(n):
        body = 1.6 * throat[0][i] + 1.3 * throat[1][i] + 0.9 * throat[2][i] + 0.15 * raw[i] + 0.35 * low[i]
        out.append(math.tanh(2.2 * body))
    # A short echo of the abyss, and an end that does not click.
    for delay, gain in ((0.11, 0.28), (0.23, 0.16)):
        d = int(RATE * delay)
        for i in range(n - 1, d - 1, -1):
            out[i] += gain * out[i - d]
    return [s * min(1.0, (n - i) / (RATE * 0.25)) for i, s in enumerate(out)]


def write(name: str, samples: list[float]) -> None:
    peak = max(abs(s) for s in samples) or 1.0
    gain = 0.85 / peak
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("wrote", path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("boss_scream.wav", scream())
