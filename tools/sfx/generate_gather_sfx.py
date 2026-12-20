#!/usr/bin/env python3
"""Generates the gathering sounds (assets/audio/sfx/gather_*.wav) with the standard library only.

Run from the repo root:  python3 tools/sfx/generate_gather_sfx.py
One reaction per kind of gathering spot, Obi's two moves and the bag landing:
  gather_rustle.wav  a bush: a short burst of leafy noise, shaken twice
  gather_creak.wav   a tree: a low wooden creak, then a soft thud
  gather_knock.wav   a barrel: two hollow knocks with a wooden rattle
  gather_bolt.wav    Obi's magic bolt: a quick rising sparkle
  gather_hop.wav     Obi's hop and stomp: a soft boing and a small thump
  gather_bag.wav     an ingredient lands in the bag: a soft leather pop
16-bit mono 44.1 kHz with short fades so nothing clicks. Placeholders: replace the WAVs with real sounds whenever you
like; the game reads them through data/dungeon/gather_fx_settings.tres.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join("assets", "audio", "sfx")


def envelope(i: int, n: int, attack: float = 0.002, release: float = 0.03) -> float:
    t = i / RATE
    return min(1.0, t / attack) * min(1.0, (n - i) / (RATE * release))


def lowpass(samples: list[float], k: float) -> list[float]:
    out, y = [], 0.0
    for s in samples:
        y += k * (s - y)
        out.append(y)
    return out


def rustle() -> list[float]:
    rng = random.Random(11)
    n = int(RATE * 0.42)
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    # Leaves: bright noise (the difference of two low-passes is a band-pass), in two shaking swells.
    a = lowpass(noise, 0.55)
    b = lowpass(noise, 0.08)
    out = []
    for i in range(n):
        t = i / RATE
        swell = math.exp(-((t - 0.06) / 0.05) ** 2) + 0.7 * math.exp(-((t - 0.22) / 0.07) ** 2)
        crackle = 1.0 + 0.6 * math.sin(2 * math.pi * 38 * t)
        out.append((a[i] - b[i]) * swell * crackle * envelope(i, n))
    return out


def creak() -> list[float]:
    rng = random.Random(23)
    n = int(RATE * 0.75)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        # Creak: a low buzzy tone whose pitch wobbles, made of little stick-slip pulses.
        f = 95 + 25 * math.sin(2 * math.pi * 2.3 * t) + 10 * t
        phase += f / RATE
        pulse = (phase % 1.0) ** 6
        creak_part = pulse * math.exp(-((t - 0.22) / 0.16) ** 2) * 1.4
        # Thud: a low sine knock near the end with a little noise.
        td = t - 0.48
        thud = 0.0
        if td >= 0:
            thud = (math.sin(2 * math.pi * 70 * td) + 0.3 * rng.uniform(-1, 1) * math.exp(-td * 60)) * math.exp(-td * 14)
        out.append((creak_part + thud) * envelope(i, n))
    return lowpass(out, 0.35)


def knock() -> list[float]:
    rng = random.Random(5)
    n = int(RATE * 0.5)
    out = []
    for i in range(n):
        t = i / RATE
        s = 0.0
        # Two hollow knocks: a body resonance with a short click on the hit.
        for start, amp in ((0.0, 1.0), (0.13, 0.8)):
            tk = t - start
            if tk >= 0:
                s += amp * (math.sin(2 * math.pi * 180 * tk) + 0.5 * math.sin(2 * math.pi * 415 * tk)) * math.exp(-tk * 22)
                s += amp * rng.uniform(-1, 1) * math.exp(-tk * 400) * 0.6
        # A small rattle of loose staves after the knocks.
        tr = t - 0.22
        if tr >= 0:
            s += 0.25 * rng.uniform(-1, 1) * math.exp(-tr * 18) * (1 if int(tr * 60) % 2 == 0 else 0.2)
        out.append(s * envelope(i, n))
    return lowpass(out, 0.5)


def bolt() -> list[float]:
    n = int(RATE * 0.3)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 700 + 2200 * (t / 0.3) ** 0.7
        phase += f / RATE
        tone = math.sin(2 * math.pi * phase) + 0.3 * math.sin(4 * math.pi * phase)
        shimmer = 0.6 + 0.4 * math.sin(2 * math.pi * 31 * t)
        out.append(tone * shimmer * math.exp(-t * 6) * envelope(i, n, 0.004, 0.05))
    return out


def hop() -> list[float]:
    n = int(RATE * 0.32)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 220 + 260 * math.exp(-t * 9) * (1 + 0.15 * math.sin(2 * math.pi * 18 * t))
        phase += f / RATE
        boing = math.sin(2 * math.pi * phase) * math.exp(-t * 9)
        thump = math.sin(2 * math.pi * 90 * t) * math.exp(-t * 40)
        out.append((0.7 * boing + 0.6 * thump) * envelope(i, n))
    return out


def bag() -> list[float]:
    rng = random.Random(3)
    n = int(RATE * 0.16)
    out = []
    for i in range(n):
        t = i / RATE
        pop = math.sin(2 * math.pi * (330 - 600 * t) * t) * math.exp(-t * 35)
        flap = rng.uniform(-1, 1) * math.exp(-t * 120) * 0.4
        out.append((pop + flap) * envelope(i, n, 0.001, 0.02))
    return lowpass(out, 0.4)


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
    write("gather_rustle.wav", rustle())
    write("gather_creak.wav", creak())
    write("gather_knock.wav", knock())
    write("gather_bolt.wav", bolt())
    write("gather_hop.wav", hop())
    write("gather_bag.wav", bag())
