#!/usr/bin/env python3
"""Generates the bone pickup "dlin" (assets/audio/sfx/bone_dlin.wav) with the standard library only.

Run from the repo root:  python3 tools/sfx/generate_bone_sfx.py
A bright little bell with a bony "tok" on the attack, short enough to repeat quickly: the dungeon's
BoneBurst plays it once per landing bone and raises the pitch each time, so many bones ring as a rising
cascade. 16-bit mono 44.1 kHz with a short fade so nothing clicks. Replace the WAV with a real sound whenever
you like: the game reads it through features/dungeon/ui/bone_burst.tscn.
"""
import math
import os
import struct
import wave

RATE = 44100
OUT = os.path.join("assets", "audio", "sfx")


def dlin() -> list[float]:
    n = int(RATE * 0.42)
    base = 1318.5  # E6: bright, sits above the music
    # (frequency ratio, amplitude, decay per second): a bell with a slightly inharmonic shimmer.
    partials = [(1.0, 1.0, 7.0), (2.0, 0.45, 10.0), (3.01, 0.22, 15.0), (4.2, 0.12, 22.0)]
    out = []
    for i in range(n):
        t = i / RATE
        bell = sum(a * math.sin(2 * math.pi * base * r * t) * math.exp(-t * d) for r, a, d in partials)
        # The "tok": a very short low knock, like two little bones touching.
        tok = math.sin(2 * math.pi * 620.0 * t) * math.exp(-t * 180.0)
        attack = min(1.0, t / 0.0015)
        fade = min(1.0, (n - i) / (RATE * 0.03))
        out.append((0.42 * bell + 0.5 * tok) * attack * fade)
    return out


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
    write("bone_dlin.wav", dlin())
