#!/usr/bin/env python3
"""Generates the placeholder combat SFX (assets/audio/sfx/combat_*.wav) with the standard library only.

Run from the repo root:  python3 tools/sfx/generate_combat_sfx.py
Deterministic (fixed noise seed), 16-bit mono 44.1 kHz with short fades so nothing clicks. Replace the WAVs
with real sounds whenever you like: the game reads them through data/combat/combat_sfx.tres.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join("assets", "audio", "sfx")


def envelope(i: int, n: int, attack: float, decay_pow: float) -> float:
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * (1.0 - i / n) ** decay_pow


def attack_sfx() -> list[float]:
    """A swish into a punchy hit: filtered noise sweep plus a low thump."""
    rnd = random.Random(1)
    n = int(RATE * 0.32)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / RATE
        cutoff = 0.05 + 0.45 * min(1.0, t / 0.07)  # brightening swish
        lp += cutoff * (rnd.uniform(-1, 1) - lp)
        noise = lp * envelope(i, n, 0.01, 3.0)
        freq = 140.0 * math.exp(-t * 9.0) + 45.0  # falling thump
        thump = math.sin(2 * math.pi * freq * t) * (math.exp(-t * 14.0) if t > 0.05 else 0.0)
        out.append(0.75 * noise + 0.8 * thump)
    return out


def block_sfx() -> list[float]:
    """A wooden-metal clank: inharmonic partials with fast decay and a click."""
    n = int(RATE * 0.38)
    partials = [(220.0, 1.0, 10.0), (557.0, 0.6, 14.0), (1031.0, 0.35, 20.0), (1660.0, 0.2, 28.0)]
    out = []
    for i in range(n):
        t = i / RATE
        s = sum(a * math.sin(2 * math.pi * f * t) * math.exp(-t * d) for f, a, d in partials)
        click = math.exp(-t * 400.0) * (1 if i % 2 else -1) * 0.5
        out.append(0.5 * s * min(1.0, t / 0.002) + click)
    return out


def utility_sfx() -> list[float]:
    """A sparkly rising three-note chime (magic, sugar, cards)."""
    n = int(RATE * 0.45)
    notes = [(0.0, 880.0), (0.07, 1108.7), (0.14, 1318.5)]
    out = []
    for i in range(n):
        t = i / RATE
        s = 0.0
        for start, f in notes:
            if t >= start:
                u = t - start
                s += (math.sin(2 * math.pi * f * u) + 0.3 * math.sin(2 * math.pi * 2 * f * u)) * math.exp(-u * 9.0) * min(1.0, u / 0.004)
        out.append(0.35 * s)
    return out


def lock_sfx() -> list[float]:
    """A dull clunk: a low damped knock with a short muffled latch click, no ring (the Moonlight meter locks)."""
    rnd = random.Random(3)
    n = int(RATE * 0.22)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / RATE
        knock = math.sin(2 * math.pi * (95.0 * math.exp(-t * 6.0) + 55.0) * t) * math.exp(-t * 28.0)
        lp += 0.08 * (rnd.uniform(-1, 1) - lp)
        latch = lp * math.exp(-max(0.0, t - 0.018) * 90.0) * (1.0 if t >= 0.018 else 0.0)
        out.append(0.9 * knock * min(1.0, t / 0.002) + 2.2 * latch)
    return out


def write(name: str, samples: list[float]) -> None:
    peak = max(1e-9, max(abs(s) for s in samples))
    fade = int(RATE * 0.004)
    data = bytearray()
    for i, s in enumerate(samples):
        g = 0.85 / peak
        if i >= len(samples) - fade:
            g *= (len(samples) - i) / fade
        data += struct.pack("<h", int(max(-1.0, min(1.0, s * g)) * 32767))
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(data))
    print("wrote", path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("combat_attack.wav", attack_sfx())
    write("combat_block.wav", block_sfx())
    write("combat_utility.wav", utility_sfx())
    write("combat_lock.wav", lock_sfx())
