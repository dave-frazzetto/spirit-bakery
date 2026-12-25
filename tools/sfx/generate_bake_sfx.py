#!/usr/bin/env python3
"""Generates Pastry Time's bake sounds (assets/audio/sfx/bake_*.wav) with the standard library only.

Run from the repo root:  python3 tools/sfx/generate_bake_sfx.py
  bake_hum.wav     loop: a soft warm hum while the ring fills (the scene raises its pitch)
  bake_hiss.wav    loop: a hiss with a spit while a gauge is in its jinx range
  bake_jinx.wav    the sour note of a jinxed batch: two clashing tones sliding down
  bake_done.wav    the warm chime of a baked batch
  bake_fire.wav    the fire's puff on a heat press
16-bit mono 44.1 kHz. The two loops are cut to whole cycles (hum) or cross-faded end to start (hiss); their .import
files loop them forward. Placeholders: replace the WAVs with real sounds whenever you like; the game reads them through
data/night_shift/pastry_time_settings.tres.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join("assets", "audio", "sfx")


def envelope(i: int, n: int, attack: float = 0.004, release: float = 0.05) -> float:
    t = i / RATE
    return min(1.0, t / attack) * min(1.0, (n - i) / (RATE * release))


def lowpass(samples: list[float], k: float) -> list[float]:
    out, y = [], 0.0
    for s in samples:
        y += k * (s - y)
        out.append(y)
    return out


def hum() -> list[float]:
    # Exactly one second, every partial and the wobble a whole number of cycles: it loops without a seam.
    out = []
    for i in range(RATE):
        t = i / RATE
        wobble = 1.0 + 0.18 * math.sin(2 * math.pi * 6 * t)
        tone = (math.sin(2 * math.pi * 165 * t) + 0.45 * math.sin(2 * math.pi * 248 * t)
                + 0.2 * math.sin(2 * math.pi * 330 * t))
        out.append(tone * wobble)
    return out


def hiss() -> list[float]:
    rng = random.Random(7)
    n, fade = RATE, RATE // 10
    noise = [rng.uniform(-1, 1) for _ in range(n + fade)]
    low = lowpass(noise, 0.25)
    bright = [a - b for a, b in zip(noise, low)]
    spat = []
    for i, s in enumerate(bright):
        t = i / RATE
        spat.append(s * (0.75 + 0.25 * math.sin(2 * math.pi * 23 * t) * math.sin(2 * math.pi * 7 * t)))
    out = spat[:n]
    for i in range(fade):
        k = i / fade
        out[i] = spat[i] * k + spat[n + i] * (1.0 - k)
    return out


def jinx() -> list[float]:
    n = int(RATE * 0.85)
    out = []
    a = b = 0.0
    for i in range(n):
        t = i / RATE
        slide = 1.0 - 0.28 * (t / 0.85) ** 1.5
        a += 233.0 * slide / RATE
        b += 247.0 * slide * (1.0 + 0.012 * math.sin(2 * math.pi * 7 * t)) / RATE
        saw = (a % 1.0) * 2 - 1 + (b % 1.0) * 2 - 1
        out.append(saw * math.exp(-t * 2.6) * envelope(i, n, 0.008, 0.12))
    return lowpass(out, 0.18)


def done() -> list[float]:
    n = int(RATE * 0.9)
    out = [0.0] * n
    # A major chord rolled upwards, each note a soft bell.
    for start, f in ((0.0, 523.25), (0.07, 659.25), (0.14, 783.99), (0.22, 1046.5)):
        s0 = int(start * RATE)
        for i in range(s0, n):
            t = (i - s0) / RATE
            out[i] += (math.sin(2 * math.pi * f * t) + 0.25 * math.sin(2 * math.pi * 2 * f * t) * math.exp(-t * 6)) \
                * math.exp(-t * 4.2) * min(1.0, t / 0.005)
    return [s * envelope(i, n, 0.001, 0.1) for i, s in enumerate(out)]


def fire() -> list[float]:
    rng = random.Random(17)
    n = int(RATE * 0.22)
    out = []
    for i in range(n):
        t = i / RATE
        puff = rng.uniform(-1, 1) * math.exp(-((t - 0.05) / 0.045) ** 2)
        thump = math.sin(2 * math.pi * 95 * t) * math.exp(-t * 30) * 0.35
        out.append((puff + thump) * envelope(i, n))
    return lowpass(out, 0.12)


def write(name: str, samples: list[float]) -> None:
    peak = max(abs(s) for s in samples) or 1.0
    gain = 0.8 / peak
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("wrote", path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("bake_hum.wav", hum())
    write("bake_hiss.wav", hiss())
    write("bake_jinx.wav", jinx())
    write("bake_done.wav", done())
    write("bake_fire.wav", fire())
