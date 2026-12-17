#!/usr/bin/env python3
"""Generates the placeholder sounds of the level-up reveal (PRD level-up-crystal-ball-reveal), standard library only.

Run from the repo root:  python3 tools/sfx/generate_reveal_sfx.py
Writes assets/audio/sfx/reveal_*.wav and the looping pad assets/audio/music/reveal_ambient.wav. The game reads them
through data/dungeon/level_reveal_sounds.tres: replace a WAV, or point the resource at another file, to change a sound.
Everything is in D major pentatonic so that chimes, flips and the rare fanfare never clash with the pad.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
SFX = os.path.join("assets", "audio", "sfx")
MUSIC = os.path.join("assets", "audio", "music")
TAU = 2 * math.pi
PENTA = [0, 2, 4, 7, 9]  # semitones from D
D4 = 293.66


def note(step: int) -> float:
    """Frequency of a step of the D major pentatonic scale, 0 = D4."""
    octave, degree = divmod(step, 5)
    return D4 * 2 ** (octave + PENTA[degree] / 12)


def silence(seconds: float) -> list[float]:
    return [0.0] * int(RATE * seconds)


def add_bell(out: list[float], at: float, freq: float, amp: float, decay: float = 5.0, wrap: bool = False) -> None:
    """A glassy bell; wrap: its tail runs round to the start of a loop."""
    partials = [(1.0, 1.0, 1.0), (2.0, 0.5, 1.5), (3.01, 0.25, 2.3), (4.21, 0.14, 3.4), (5.43, 0.07, 5.0)]
    start = int(at * RATE)
    for i in range(int(RATE * min(6.5 / decay, 6.0))):
        k = start + i
        if k >= len(out):
            if not wrap:
                break
            k %= len(out)
        t = i / RATE
        s = sum(a * math.sin(TAU * freq * r * t) * math.exp(-t * decay * d) for r, a, d in partials if freq * r < 16000)
        out[k] += amp * s * min(1.0, t / 0.002)


def add_sweep(out: list[float], at: float, seconds: float, f0: float, f1: float, amp, wobble: float = 0.0) -> None:
    """A sine gliding from f0 to f1; amp is a function of progress 0..1."""
    phase = 0.0
    start = int(at * RATE)
    n = int(seconds * RATE)
    for i in range(n):
        if start + i >= len(out):
            break
        p = i / n
        freq = f0 * (f1 / f0) ** p * (1 + wobble * math.sin(TAU * 11 * i / RATE))
        phase += TAU * freq / RATE
        out[start + i] += amp(p) * math.sin(phase)


def noise_band(seconds: float, centre, width: float, rng: random.Random) -> list[float]:
    """Noise through a band-pass whose centre (Hz) is a function of progress."""
    n = int(seconds * RATE)
    low = band = 0.0
    out = []
    for i in range(n):
        f = 2 * math.sin(math.pi * min(centre(i / n), 7000) / RATE)
        high = rng.uniform(-1, 1) - low - width * band
        band += f * high
        low += f * band
        out.append(band)
    return out


def flip_plain() -> list[float]:
    out = silence(0.16)
    air = noise_band(0.16, lambda p: 1400 + 2600 * p, 0.7, random.Random(3))
    for i, s in enumerate(air):
        out[i] += 0.25 * s * math.sin(math.pi * i / len(air)) ** 2
    add_bell(out, 0.03, note(10), 0.3, 22)
    return out


def flip_common() -> list[float]:
    out = silence(0.7)
    add_bell(out, 0.0, note(12), 0.8, 8)
    add_bell(out, 0.055, note(15), 0.5, 9)
    return out


def flip_uncommon() -> list[float]:
    out = silence(1.5)
    for i, step in enumerate([7, 10, 12, 15]):
        add_bell(out, i * 0.06, note(step), 0.75 - i * 0.08, 4.5)
    for i in range(7):
        add_bell(out, 0.26 + i * 0.045, note(17 + i % 4), 0.14, 10)
    return out


def shake_uncommon() -> list[float]:
    out = silence(0.55)
    rng = random.Random(5)
    for i in range(10):  # a rising shimmer of little glasses
        add_bell(out, i * 0.045, note(7 + i), 0.16 + i * 0.03, 16)
    for i, s in enumerate(noise_band(0.5, lambda p: 900 + 2200 * p, 0.5, rng)):
        p = i / (0.5 * RATE)
        out[i] += 0.18 * s * p * (0.6 + 0.4 * math.sin(TAU * 13.7 * i / RATE)) * min(1, (1 - p) * 12)
    return out


def shake_rare() -> list[float]:
    """Begins like the uncommon shake, then does not stop: faster, higher, with a rumble underneath."""
    seconds = 1.6
    out = silence(seconds)
    at, i = 0.0, 0
    while at < seconds - 0.1:
        p = at / seconds
        add_bell(out, at, note(7 + int(p * 17)), 0.14 + 0.3 * p, 15)
        at += 0.05 - 0.022 * p
        i += 1
    add_sweep(out, 0, seconds, 48, 110, lambda p: 0.9 * p ** 1.6 * min(1, (1 - p) * 25), 0.03)
    add_sweep(out, 0.3, seconds - 0.3, 220, 880, lambda p: 0.16 * p ** 2 * min(1, (1 - p) * 25), 0.02)
    for k, s in enumerate(noise_band(seconds, lambda p: 180 + 1500 * p * p, 0.4, random.Random(6))):
        p = k / len(out)
        out[k] += 0.3 * s * p ** 1.4 * (0.55 + 0.45 * math.sin(TAU * (12 + 10 * p) * k / RATE)) * min(1, (1 - p) * 25)
    return out


def rare_fly() -> tuple[list[float], list[float]]:
    """A whoosh that goes round the listener: right, behind (dull and quiet), left, home."""
    seconds = 2.1
    rng = random.Random(8)
    air = noise_band(seconds, lambda p: 350 + 1500 * (0.5 + 0.5 * math.cos(TAU * p)) + 900 * p, 0.35, rng)
    bells = silence(seconds)
    for i in range(26):
        add_bell(bells, i * 0.075, note(10 + (i * 3) % 11), 0.12, 9)
    add_sweep(bells, 0, seconds, 180, 520, lambda p: 0.14 * math.sin(math.pi * p) ** 2, 0.015)
    left, right = [], []
    for i in range(len(bells)):
        p = i / len(bells)
        pan = math.sin(TAU * p)  # +1 right, -1 left
        near = 0.65 + 0.35 * math.cos(TAU * p)
        edge = min(1, p * 14, (1 - p) * 10)
        s = (0.75 * air[i] + 0.8 * bells[i]) * near * edge
        left.append(s * math.sqrt(0.5 - 0.42 * pan))
        right.append(s * math.sqrt(0.5 + 0.42 * pan))
    return left, right


def rare_boom() -> list[float]:
    """The jackpot: a low boom, a big struck chord, and a cascade of chimes that keeps on giving."""
    out = silence(4.2)
    phase = 0.0
    for i in range(int(1.3 * RATE)):
        t = i / RATE
        phase += TAU * (38 + 95 * math.exp(-t * 16)) / RATE
        out[i] += 1.5 * math.sin(phase) * math.exp(-t * 3.6) * min(1, t / 0.002)
    for i, s in enumerate(noise_band(0.5, lambda p: 3200 * (1 - p) ** 2 + 200, 0.6, random.Random(9))):
        out[i] += 0.5 * s * math.exp(-i / RATE * 9)
    for step, amp in [(0, 0.55), (3, 0.45), (5, 0.6), (7, 0.45), (10, 0.5), (12, 0.35)]:
        add_bell(out, 0.0, note(step), amp, 1.8)
    for i in range(16):  # up the scale, quicker and quicker
        add_bell(out, 0.1 + 0.9 * (i / 16) ** 0.8, note(7 + i), 0.36, 5)
    rng = random.Random(10)
    for i in range(34):  # coins of light, thinning out
        add_bell(out, 0.95 + 2.1 * (i / 34) ** 1.2, note(rng.choice([15, 17, 18, 20, 22, 24])), 0.2 * (1 - i / 40), 9)
    for i, step in enumerate([10, 12, 15, 20]):
        add_bell(out, 1.05 + i * 0.09, note(step), 0.42, 2.6)
    # Driven into soft saturation: dense and loud without clipping, the loudest moment of the reveal.
    peak = max(abs(s) for s in out)
    return [math.tanh(4.5 * s / peak) for s in out]


def chime_soft() -> list[float]:
    out = silence(2.2)
    add_bell(out, 0.0, note(10), 0.5, 2.8)
    add_bell(out, 0.09, note(13), 0.22, 3.2)
    return out


def ambient() -> list[float]:
    """A pad that breathes: it swells from silence and sinks back, because the web build restarts a loop a few
    hundredths of a second late, which would click in a pad that plays through the seam."""
    tempo = 1.5  # 1 = the first version, 16 s long; the pitch does not change
    seconds = 16.0 / tempo
    out = silence(seconds)
    voices = [(-5, 1.0), (-2, 0.7), (0, 0.6), (3, 0.42), (5, 0.3), (7, 0.16)]
    for v, (step, amp) in enumerate(voices):
        for detune in (-1, 1):
            cycles = round(note(step) * seconds) + detune * (1 + v % 2)
            swell = 1 + v % 3
            for i in range(len(out)):
                x = i / len(out)
                out[i] += amp * 0.5 * math.sin(TAU * cycles * x) * (0.65 + 0.35 * math.sin(TAU * (swell * x + v / 6)))
    for at, step, amp in [(1.2, 15, 0.22), (4.7, 12, 0.18), (7.9, 17, 0.2), (11.3, 14, 0.18), (13.8, 20, 0.14)]:
        add_bell(out, at / tempo, note(step), amp, 1.5 * tempo, wrap=True)
    fade = 2.0 / tempo * RATE
    for i in range(len(out)):
        out[i] *= math.sin(math.pi / 2 * min(1.0, i / fade, (len(out) - i) / fade)) ** 2
    return out


def write(folder: str, name: str, *channels: list[float], peak_to: float = 0.85, fade: float = 0.03) -> None:
    peak = max(abs(s) for c in channels for s in c) or 1.0
    n = len(channels[0])
    tail = int(RATE * fade)
    path = os.path.join(folder, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(len(channels))
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for i in range(n):
            end = min(1.0, (n - i) / tail) if tail else 1.0
            for c in channels:
                frames += struct.pack("<h", int(c[i] * peak_to / peak * end * 32767))
        w.writeframes(bytes(frames))
    print("wrote", path)


if __name__ == "__main__":
    os.makedirs(SFX, exist_ok=True)
    os.makedirs(MUSIC, exist_ok=True)
    write(SFX, "reveal_chime_soft.wav", chime_soft(), fade=0.2)
    write(SFX, "reveal_flip_plain.wav", flip_plain())
    write(SFX, "reveal_flip_common.wav", flip_common())
    write(SFX, "reveal_flip_uncommon.wav", flip_uncommon(), fade=0.15)
    write(SFX, "reveal_shake_uncommon.wav", shake_uncommon())
    write(SFX, "reveal_shake_rare.wav", shake_rare())
    write(SFX, "reveal_rare_fly.wav", *rare_fly(), fade=0.1)
    write(SFX, "reveal_rare_boom.wav", rare_boom(), fade=0.6)
    write(MUSIC, "reveal_ambient.wav", ambient(), fade=0)
