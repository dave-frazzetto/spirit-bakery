#!/usr/bin/env python3
"""Builds the Bakery Night Shift song, chart and celebration jingles (Night Shift SDD sections 13 and 14.3b).

One command, Python 3 standard library only, deterministic:

    python3 tools/music/build_song.py

It reads the designer's MIDI theme, arranges a seamless loop around it, renders it with the tiny synth in
`synth.py`, and writes (paths relative to --root, the Godot project root):

    assets/audio/music/night_shift_song.wav (+ .import, looping)   one seamless loop of `loop_bars` bars
    data/night_shift/chart.tres                                     ChartData: scored note beats of one loop
    data/night_shift/song.tres                                      SongData: audio, bpm, loop and calibration data
    assets/audio/music/jingle_good.wav / jingle_perfect.wav (+ .import)   one jingle at two tempos

See tools/music/README.md for the parameters and the approach.
"""
from __future__ import annotations

import argparse
import hashlib
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth  # noqa: E402

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DEFAULT_MIDI = "SDDs/3_rhythm_game/spirit_theme_pastry.MID"
DEFAULT_SONG_WAV = "assets/audio/music/night_shift_song.wav"
DEFAULT_JINGLE_GOOD = "assets/audio/music/jingle_good.wav"
DEFAULT_JINGLE_PERFECT = "assets/audio/music/jingle_perfect.wav"
DEFAULT_SONG_TRES = "data/night_shift/song.tres"
DEFAULT_CHART_TRES = "data/night_shift/chart.tres"
DEFAULT_MELODY_WAV = "assets/audio/music/night_shift_melody.wav"
DEFAULT_MISS_WAV = "assets/audio/sfx/rhythm_miss.wav"
BALANCE_TRES = "data/night_shift/rhythm_balance.tres"
FALLBACK_JINGLE_BPM = (130.0, 175.0)
## Designer request: the song plays 8 BPM under the MIDI theme tempo (112 -> 104).
DEFAULT_TEMPO_OFFSET = -8.0


# ================================================================================================== MIDI

class Theme:
    def __init__(self) -> None:
        self.bpm = 120.0
        self.beats_per_bar = 4
        self.notes: list[tuple[float, float, int, int]] = []  # (start beat, duration beats, pitch, velocity)
        self.end_beat = 0.0


def parse_midi(path: str) -> Theme:
    """Minimal Standard MIDI File reader (format 0 or 1): tempo, time signature and note on/off events."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:4] != b"MThd":
        raise ValueError(f"{path}: not a MIDI file")
    hlen = int.from_bytes(data[4:8], "big")
    ntracks = int.from_bytes(data[10:12], "big")
    division = int.from_bytes(data[12:14], "big")
    if division & 0x8000:
        raise ValueError("SMPTE time division is not supported")
    tpb = division
    theme = Theme()
    tempo_set = False
    pos = 8 + hlen
    end_tick = 0
    for _ in range(ntracks):
        if data[pos:pos + 4] != b"MTrk":
            raise ValueError("bad track chunk")
        tlen = int.from_bytes(data[pos + 4:pos + 8], "big")
        i = pos + 8
        end = i + tlen
        pos = end
        tick = 0
        status = 0
        active: dict[tuple[int, int], tuple[int, int]] = {}

        def vlq() -> int:
            nonlocal i
            v = 0
            while True:
                b = data[i]
                i += 1
                v = (v << 7) | (b & 0x7F)
                if b < 0x80:
                    return v

        while i < end:
            tick += vlq()
            b = data[i]
            if b == 0xFF:
                mtype = data[i + 1]
                i += 2
                ln = vlq()
                payload = data[i:i + ln]
                i += ln
                if mtype == 0x51 and not tempo_set:
                    theme.bpm = 60_000_000.0 / int.from_bytes(payload, "big")
                    tempo_set = True
                elif mtype == 0x58:
                    theme.beats_per_bar = payload[0] * 4 // (2 ** payload[1])
                continue
            if b in (0xF0, 0xF7):
                i += 1
                i += vlq()
                continue
            if b & 0x80:
                status = b
                i += 1
            kind = status & 0xF0
            ch = status & 0x0F
            if kind in (0xC0, 0xD0):
                i += 1
                continue
            a, v = data[i], data[i + 1]
            i += 2
            if kind == 0x90 and v > 0:
                active[(ch, a)] = (tick, v)
            elif kind in (0x80, 0x90) and (ch, a) in active:
                s, vel = active.pop((ch, a))
                theme.notes.append((s / tpb, (tick - s) / tpb, a, vel))
        end_tick = max(end_tick, tick)
    theme.notes.sort()
    last_off = max((s + d for s, d, _, _ in theme.notes), default=0.0)
    theme.end_beat = max(end_tick / tpb, last_off)
    return theme


# ================================================================================================== harmony

MAJOR_SCALE = (0, 2, 4, 5, 7, 9, 11)


def infer_chords(theme: Theme, bars: int, bpb: int, tonic: int) -> list[tuple[int, str]]:
    """One triad per bar, chosen from the melody notes sounding in that bar.

    Score = weight of melody notes that are chord tones - half the weight of the others, plus a prior that
    favours the major key of the tonic (diatonic chords first, then chords borrowed from the parallel minor),
    so the result stays mostly major. Weights are note durations; notes starting on beats 1 and 3 count 1.5x.
    """
    diatonic = {((tonic + d) % 12, q) for d, q in ((0, "maj"), (2, "min"), (4, "min"), (5, "maj"), (7, "maj"),
                                                       (9, "min"))}
    borrowed = {((tonic + d) % 12, q) for d, q in ((0, "min"), (3, "maj"), (5, "min"), (8, "maj"), (10, "maj"))}
    chords = []
    for bar in range(bars):
        b0, b1 = bar * bpb, (bar + 1) * bpb
        w = [0.0] * 12
        for s, d, p, _ in theme.notes:
            overlap = min(b1, s + d) - max(b0, s)
            if overlap <= 0:
                continue
            strong = 1.5 if s >= b0 and (s - b0) % 2 == 0 else 1.0
            w[p % 12] += overlap * strong
        total = sum(w)
        if total == 0.0:
            chords.append((tonic, "maj"))
            continue
        best = None
        for root in range(12):
            for q, third in (("maj", 4), ("min", 3)):
                tones = {root, (root + third) % 12, (root + 7) % 12}
                inside = sum(w[t] for t in tones)
                score = inside - 0.5 * (total - inside)
                if (root, q) in diatonic:
                    score += 0.25 * total
                elif (root, q) in borrowed:
                    score += 0.12 * total
                if root == tonic and q == "maj":
                    score += 0.05 * total  # tie-break towards home
                if best is None or score > best[0] + 1e-9:
                    best = (score, root, q)
        chords.append((best[1], best[2]))
    return chords


def chord_tones(root: int, quality: str) -> tuple[int, int, int]:
    return root % 12, (root + (4 if quality == "maj" else 3)) % 12, (root + 7) % 12


def voice_chord(pcs: tuple[int, int, int], prev: list[int] | None, low: int = 55, high: int = 74) -> list[int]:
    """Close three-note voicing in [low, high] that moves least from the previous voicing."""
    options = []
    cands = [[p for p in range(low, high + 1) if p % 12 == pc] for pc in pcs]
    for a in cands[0]:
        for b in cands[1]:
            for c in cands[2]:
                v = sorted((a, b, c))
                if v[2] - v[0] <= 12:
                    options.append(v)
    if prev is None:
        return min(options, key=lambda v: (abs(sum(v) / 3 - 64), v))
    return min(options, key=lambda v: (sum(abs(x - y) for x, y in zip(v, prev)), v))


def bass_pitch(pc: int) -> int:
    return 39 + (pc - 3) % 12  # Eb2..D3


# ================================================================================================== arrangement

class Event:
    __slots__ = ("inst", "beat", "dur", "pitch", "vel", "voice", "stem")

    def __init__(self, inst: str, beat: float, dur: float, pitch: int, vel: float, voice: int = 0,
                 stem: str = "backing") -> None:
        self.inst, self.beat, self.dur, self.pitch, self.vel, self.voice = inst, beat, dur, pitch, vel, voice
        ## "melody" (the main theme, gated by the player's hits in game) or "backing" (always plays)
        self.stem = stem


def harmony_below(pitch: int, pcs: tuple[int, int, int]) -> int:
    """Highest chord tone at least a minor third under `pitch` (a sweet parallel second voice)."""
    for p in range(pitch - 3, pitch - 10, -1):
        if p % 12 in pcs:
            return p
    return pitch - 5


def b_section_chords(chords: list[tuple[int, str]], tonic: int) -> list[tuple[int, str]]:
    """The development's harmony: the A chords recoloured (vi for repeated tonics) and a V turnaround at the end."""
    out = list(chords)
    for i in range(1, len(out) - 1):
        if out[i] == (tonic % 12, "maj") and out[i - 1] == (tonic % 12, "maj"):
            out[i] = ((tonic + 9) % 12, "min")  # vi instead of a second tonic bar
    out[-1] = ((tonic + 7) % 12, "maj")  # V leads back to the top of the loop
    if len(out) >= 2 and out[-2] == out[-1]:
        out[-2] = ((tonic + 5) % 12, "maj")
    return out


def arrange_song(theme: Theme, chords: list[tuple[int, str]], bpb: int, transpose: int, tonic: int) -> list[Event]:
    """Two sections around the designer's theme, so the loop develops instead of repeating.

    A (theme bars): soft piano theme, rolling harp, string pad, pizzicato bass on 1 and 3.
    B (same length): the theme moves to the flute an octave up with the piano harmonising a third below, richer
    add9 chords recoloured towards vi with a V turnaround, a walking pizzicato bass, celesta answers in the long
    notes and fuller percussion.
    Pulse: playful hand percussion (frame drum, temple blocks, bongos, shaker, tambourine, triangle) instead of
    a metronome tick, with a small fill at the end of every 4-bar phrase. Every beat still has an audible hit.
    """
    ev: list[Event] = []
    bars = len(chords)
    sec_beats = bars * bpb
    b_chords = b_section_chords(chords, tonic)
    # -------- melody
    for s, d, p, v in theme.notes:
        vel = 0.6 + 0.3 * v / 127.0
        pitch = p + transpose
        bar = int(s // bpb)
        ev.append(Event("piano", s, max(d, 0.5), pitch, vel, stem="melody"))  # A: piano theme
        pcs_b = chord_tones(*b_chords[min(bar, bars - 1)])
        # B: flute up the octave, piano harmonising below and doubling softly
        ev.append(Event("flute", sec_beats + s, max(d, 0.5) * 0.95, pitch + 12, 0.6, stem="melody"))
        ev.append(Event("piano", sec_beats + s, max(d, 0.5), harmony_below(pitch, pcs_b), vel * 0.8, stem="melody"))
        ev.append(Event("piano", sec_beats + s, max(d, 0.5), pitch, vel * 0.55, stem="melody"))
        if d >= 1.5:  # B: celesta answers the long notes with a little chord-tone figure
            figure = sorted({84 + pc for pc in pcs_b})
            for k, fp in enumerate((figure[0], figure[1], figure[2], figure[1])):
                t = s + 0.5 + 0.5 * k
                if t < s + d:
                    ev.append(Event("celesta", sec_beats + t, 0.5, fp, 0.42))
    # -------- harmony, bass and percussion per bar of both sections
    prev = None
    for section, chord_list in ((0, chords), (1, b_chords)):
        for bar, (root, q) in enumerate(chord_list):
            b0 = section * sec_beats + bar * bpb
            pcs = chord_tones(root, q)
            voicing = voice_chord(pcs, prev)
            prev = voicing
            for k, pitch in enumerate(voicing):
                ev.append(Event("strings", b0, bpb, pitch, 0.6 if section == 0 else 0.75, k))
            if section == 1:  # add9 colour on top
                ninth = 60 + (root + 2) % 12
                ev.append(Event("strings", b0, bpb, ninth + (12 if ninth < voicing[-1] else 0), 0.45, 3))
            bass = bass_pitch(root)
            third = (pcs[1] - pcs[0]) % 12
            ladder = [bass, bass + 7, bass + 12, bass + 12 + third, bass + 19]
            steps = [0, 1, 2, 3, 4, 3, 2, 1] if section == 0 else [0, 2, 1, 3, 2, 4, 3, 1]
            for e in range(bpb * 2):
                ev.append(Event("harp", b0 + e * 0.5, 0.5, ladder[steps[e % len(steps)]] + 12 * section,
                                0.7 if e == 0 else 0.5))
            # bass: root on 1, fifth on 3 (A); walking towards the next chord (B)
            if section == 0:
                ev.append(Event("pizz", b0, 1.0, bass, 0.95))
                ev.append(Event("pizz", b0 + 2, 1.0, bass + 7, 0.8))
            else:
                nxt = bass_pitch(chord_list[(bar + 1) % bars][0])
                approach = nxt - 1 if nxt > bass else nxt + 1
                for beat, p in enumerate((bass, bass + third, bass + 7, approach)):
                    ev.append(Event("pizz", b0 + beat, 1.0, p, 0.9 if beat == 0 else 0.72))
            # percussion
            phrase_end = bar % 4 == 3
            ev.append(Event("frame", b0, 1.0, 0, 1.0))
            ev.append(Event("frame", b0 + 2, 1.0, 0, 0.8))
            if section == 1:
                ev.append(Event("frame", b0 + 3.5, 0.5, 0, 0.5))
            # temple blocks on every beat, two pitches and a lilting accent (tock-tick-tock-tick)
            for beat in range(bpb):
                if phrase_end and beat == bpb - 1:
                    break  # the fill takes the last beat
                ev.append(Event("block", b0 + beat, 0.5, 79 if beat % 2 == 0 else 84, 0.8 if beat == 0 else 0.6))
            # bongos: a light 'and-a' pattern
            for off, p, v in ((1.5, 64, 0.55), (2.5, 69, 0.5), (3.0, 64, 0.6)):
                if not (phrase_end and off >= 3.0):
                    ev.append(Event("bongo", b0 + off, 0.5, p, v + 0.1 * section))
            # shaker on every eighth, offbeats louder (a swing-free lilt)
            for e in range(bpb * 2):
                ev.append(Event("shaker", b0 + e * 0.5, 0.5, 0, 0.75 if e % 2 else 0.4, bar * 8 + e))
            if section == 1:  # tambourine backbeat in the development
                for beat in (1, 3):
                    ev.append(Event("tamb", b0 + beat, 0.5, 0, 0.7, bar * 4 + beat))
            if bar % 4 == 0:
                ev.append(Event("triangle", b0, 1.0, 0, 0.8))
            if phrase_end:  # little fill: descending bongos and blocks into the next phrase
                for k, (inst, p) in enumerate((("bongo", 69), ("bongo", 66), ("block", 84), ("block", 79))):
                    ev.append(Event(inst, b0 + 3.0 + 0.25 * k, 0.25, p, 0.7 + 0.05 * k))
    return ev


def arrange_jingle(tonic: int) -> tuple[list[Event], float]:
    """Slot-machine jackpot: reels spin up, coins pour out, bells ring, whistles fly, one big final hit.

    Lots happens at once on purpose (designer note: "crazier, like a slot machine"). Beats, so the same source
    renders at the Good and the Perfect tempo. Glide events store their pitch bend in semitones in `voice`.
    """
    t5 = 72 + tonic % 12
    if t5 > 78:
        t5 -= 12
    I, IV, V = chord_tones(tonic, "maj"), chord_tones(tonic + 5, "maj"), chord_tones(tonic + 7, "maj")
    ev: list[Event] = []
    rng = 12345

    def rand() -> float:
        nonlocal rng
        rng = (1103515245 * rng + 12345) & 0x7FFFFFFF
        return rng / 0x7FFFFFFF

    # 1. reels spinning (beats 0-2): a 32nd-note blip arpeggio that climbs and speeds up, over a snare roll
    arp = [0, 4, 7, 12, 16, 19, 24]
    k = 0
    beat = 0.0
    while beat < 2.0:
        step = 0.125 if beat < 1.0 else 0.0625
        ev.append(Event("blip", beat, step, t5 - 12 + arp[k % len(arp)] + 12 * (k // (len(arp) * 2)), 1.0))
        if k % 4 == 0:  # stray coins already rattling while the reels spin
            ev.append(Event("coin", beat, step, t5 + 12 + arp[(k * 3) % len(arp)], 0.35))
        ev.append(Event("snare", beat, step, 0, 0.7 + 0.3 * beat / 2.0, k))
        k += 1
        beat += step
    ev.append(Event("glide", 0.0, 2.0, t5 - 5, 1.0, 24))  # rising siren under the spin
    # 2. reels stop: three bell 'clunks' landing on the tonic chord (beats 2, 2.5, 3)
    for j, iv in enumerate((0, 4, 7)):
        ev.append(Event("bell", 2.0 + 0.5 * j, 0.5, t5 + 12 + iv, 0.9))
        ev.append(Event("snare", 2.0 + 0.5 * j, 0.5, 0, 0.9, 100 + j))
        ev.append(Event("pizz", 2.0 + 0.5 * j, 0.5, bass_pitch(tonic), 1.0))
    # 3. JACKPOT (beat 3.5 - 7): payout bells ding-ding-ding, a coin cascade, whistles up and down, fanfare
    for j in range(12):  # 'ding ding ding' alternating two notes, the classic payout bell
        ev.append(Event("bell", 3.5 + 0.25 * j, 0.25, t5 + 24 + (0 if j % 2 == 0 else 4), 0.75))
    for j in range(36):  # coins pouring out, random pitches from the major chord, random timing
        b = 3.5 + 3.4 * rand()
        ev.append(Event("coin", b, 0.2, t5 + 12 + [0, 4, 7, 12][int(rand() * 4)], 0.4 + 0.4 * rand()))
    for j, (b, bend) in enumerate(((3.5, 12), (4.25, -12), (5.0, 12), (5.75, 19))):
        ev.append(Event("glide", b, 0.7, t5 + (0 if bend > 0 else 12), 0.55, bend))
    fanfare = [(3.5, 0.5, 12), (4.0, 0.25, 7), (4.25, 0.25, 12), (4.5, 0.5, 16), (5.0, 0.5, 14),
               (5.5, 0.25, 16), (5.75, 0.25, 17), (6.0, 1.5, 19)]
    for b, d, iv in fanfare:
        ev.append(Event("piano", b, d, t5 + iv, 1.0))
        ev.append(Event("blip", b, d, t5 + 12 + iv, 0.6))
    for b, d, ch in ((3.5, 1.0, I), (4.5, 0.5, IV), (5.0, 1.0, V), (6.0, 1.5, I)):
        for v, pitch in enumerate(voice_chord(ch, None, 60, 76)):
            ev.append(Event("strings", b, d, pitch, 0.9, v))
        ev.append(Event("pizz", b, d, bass_pitch(ch[0]), 1.0))
    for j in range(8):  # driving snare on every half beat through the payout
        ev.append(Event("snare", 3.5 + 0.5 * j, 0.5, 0, 0.6 + (0.3 if j % 2 == 0 else 0.0), 200 + j))
    # 4. final hit: crash, a trilled top note and a harp sweep up to the sky
    ev.append(Event("crash", 6.0, 1.0, 0, 1.0))
    for j in range(12):
        ev.append(Event("celesta", 6.0 + j * 0.0625, 0.0625, t5 + 24 + (7 if j % 2 == 0 else 9), 0.6))
    b0 = bass_pitch(tonic) + 12
    for j, iv in enumerate((0, 4, 7, 12, 16, 19, 24, 28, 31, 36)):
        ev.append(Event("harp", 6.0 + j * 0.0625, 0.5, b0 + iv, 0.7))
    return ev, 7.5


# ================================================================================================== render

# instrument: (gain, pan, reverb send, low-pass Hz)
MIX = {
    "piano": (0.85, -0.05, 0.30, 7000.0),
    "flute": (0.85, 0.25, 0.35, 6000.0),
    "strings": (0.9, 0.0, 0.45, 3200.0),
    "harp": (0.75, -0.35, 0.40, 5000.0),
    "celesta": (0.7, 0.4, 0.50, 9000.0),
    "pizz": (1.0, 0.15, 0.18, 2500.0),
    "mallet": (0.85, -0.2, 0.20, 6000.0),
    # song percussion
    "frame": (1.0, 0.0, 0.10, 2500.0),
    "block": (0.8, 0.35, 0.18, 9000.0),
    "bongo": (0.85, -0.3, 0.15, 7000.0),
    "shaker": (0.55, 0.45, 0.10, 12000.0),
    "tamb": (0.6, -0.4, 0.15, 12000.0),
    "triangle": (0.7, 0.3, 0.40, 14000.0),
    # slot-machine jingle voices
    "blip": (0.8, 0.3, 0.15, 9000.0),
    "bell": (0.9, -0.3, 0.30, 12000.0),
    "coin": (0.7, 0.5, 0.20, 12000.0),
    "glide": (0.7, -0.45, 0.25, 8000.0),
    "snare": (0.8, 0.1, 0.15, 9000.0),
    "crash": (0.8, 0.0, 0.30, 14000.0),
}


def render(events: list[Event], bpm: float, length_samples: int, wrap: bool, fade_out_sec: float = 0.0,
           normalize: bool = True):
    spb = 60.0 / bpm
    used = {e.inst for e in events}
    buses = {name: synth.Bus(length_samples, wrap) for name in MIX if name in used}
    for e in events:
        start = int(round(e.beat * spb * synth.RATE))
        dur = e.dur * spb
        if e.inst == "piano":
            s = synth.piano(e.pitch, dur, e.vel)
        elif e.inst == "flute":
            s = synth.flute(e.pitch, dur, e.vel)
        elif e.inst == "strings":
            s = synth.strings(e.pitch, dur + 0.05, e.vel, e.voice)
        elif e.inst == "harp":
            s = synth.harp(e.pitch, e.vel)
        elif e.inst == "celesta":
            s = synth.celesta(e.pitch, e.vel)
        elif e.inst == "pizz":
            s = synth.pizzicato(e.pitch, e.vel)
        elif e.inst == "mallet":
            s = synth.mallet(e.pitch, e.vel)
        elif e.inst == "frame":
            s = synth.frame_drum(e.vel)
        elif e.inst == "block":
            s = synth.woodblock(e.pitch, e.vel)
        elif e.inst == "bongo":
            s = synth.bongo(e.pitch, e.vel)
        elif e.inst == "shaker":
            s = synth.shaker(e.vel, e.voice + 11)
        elif e.inst == "tamb":
            s = synth.tambourine(e.vel, e.voice + 21)
        elif e.inst == "triangle":
            s = synth.triangle(e.vel)
        elif e.inst == "blip":
            s = synth.blip(e.pitch, e.vel, max(0.03, dur * 0.8))
        elif e.inst == "bell":
            s = synth.bell(e.pitch, e.vel)
        elif e.inst == "coin":
            s = synth.coin(e.pitch, e.vel)
        elif e.inst == "glide":
            s = synth.glide(e.pitch, e.voice, dur, e.vel)
        elif e.inst == "snare":
            s = synth.snare(e.vel, e.voice + 1)
        elif e.inst == "crash":
            s = synth.crash(e.vel)
        else:
            raise ValueError(e.inst)
        buses[e.inst].add(start, s)
    chain = []
    for name, (gain, pan, rev, lp) in MIX.items():
        if name not in buses:
            continue
        bus = buses[name]
        bus.lowpass(lp)
        chain.append((bus, gain, pan, rev))
    return synth.mix(chain, length_samples, wrap, fade_out_sec=fade_out_sec, normalize=normalize)


# ================================================================================================== chart

def build_chart(theme: Theme, loop_bars: int, bpb: int, density: float, calibration_bars: int) -> list[float]:
    """Hits on beats 1 and 3 of every bar plus round(density * loop_bars) upbeats (x.5), spread evenly.

    The game maps chart beat k of every scored loop to audio beat (calibration_beats + k) mod loop_beats (the
    scored part starts right after calibration while the audio keeps looping), so upbeats are chosen where the
    melody has a note on that audio position when possible, otherwise on the beat-4 pickup.
    """
    loop_beats = loop_bars * bpb
    shift = calibration_bars * bpb
    notes = []
    for bar in range(loop_bars):
        for beat in range(0, bpb, 2):  # beats 1 and 3 (0-based 0 and 2)
            notes.append(float(bar * bpb + beat))
    onsets = {round(s * 2) / 2 % loop_beats for s, _, _, _ in theme.notes}
    count = max(0, min(loop_bars, int(round(density * loop_bars))))
    upbeats = []
    if count:
        step = loop_bars / count
        for k in range(count):
            bar = int(math.floor(step * k + step - 1 + 1e-9))  # last bar of each group (bars 2, 4, 6, 8 ...)
            b0 = bar * bpb
            # x.5 positions between two chart hits (after beat 2 or beat 4), matching a melody onset
            candidates = [b0 + off + 0.5 for off in range(1, bpb, 2)]
            preferred = [c for c in candidates if (c + shift) % loop_beats in onsets]
            choice = preferred[0] if preferred else b0 + bpb - 0.5
            upbeats.append(choice)
    return sorted(set(notes) | set(upbeats))


# ================================================================================================== Godot files

_UID_CHARS = "abcdefghijklmnopqrstuvwxy012345678"  # Godot ResourceUID text form: base 34, a-y then 0-8


def make_uid(seed: str) -> str:
    """Deterministic Godot-style uid text from a seed (the res:// path)."""
    v = int.from_bytes(hashlib.sha256(seed.encode()).digest()[:8], "big") & ((1 << 63) - 1)
    out = ""
    while True:
        out = _UID_CHARS[v % 34] + out
        v //= 34
        if v == 0:
            break
    return "uid://" + out


def res_path(rel: str) -> str:
    return "res://" + rel.replace(os.sep, "/")


def fmt_float(x: float) -> str:
    return str(int(x)) if float(x).is_integer() else repr(float(x))


def write_text(path: str, text: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def write_import(root: str, rel_wav: str, loop: bool) -> None:
    res = res_path(rel_wav)
    digest = hashlib.md5(res.encode()).hexdigest()
    name = os.path.basename(rel_wav)
    dest = f"res://.godot/imported/{name}-{digest}.sample"
    text = f"""[remap]

importer="wav"
type="AudioStreamWAV"
uid="{make_uid(res)}"
path="{dest}"

[deps]

source_file="{res}"
dest_files=["{dest}"]

[params]

force/8_bit=false
force/mono=false
force/max_rate=false
force/max_rate_hz=44100
edit/trim=false
edit/normalize=false
edit/loop_mode={2 if loop else 0}
edit/loop_begin=0
edit/loop_end=-1
compress/mode=0
"""
    write_text(os.path.join(root, rel_wav + ".import"), text)


def write_chart(root: str, rel: str, beats: list[float]) -> None:
    values = ", ".join(fmt_float(b) for b in beats)
    text = f"""[gd_resource type="Resource" script_class="ChartData" format=3 uid="{make_uid(res_path(rel))}"]

[ext_resource type="Script" path="res://core/data_types/chart_data.gd" id="1"]

[resource]
script = ExtResource("1")
note_beats = PackedFloat32Array({values})
"""
    write_text(os.path.join(root, rel), text)


def write_song(root: str, rel: str, rel_wav: str, rel_chart: str, bpm: float, bpb: int, loop_bars: int,
               loop_count: int, calibration_bars: int, rel_melody: str, rel_miss: str) -> None:
    text = f"""[gd_resource type="Resource" script_class="SongData" format=3 uid="{make_uid(res_path(rel))}"]

[ext_resource type="Script" path="res://core/data_types/song_data.gd" id="1"]
[ext_resource type="AudioStream" uid="{make_uid(res_path(rel_wav))}" path="{res_path(rel_wav)}" id="2"]
[ext_resource type="Resource" uid="{make_uid(res_path(rel_chart))}" path="{res_path(rel_chart)}" id="3"]
[ext_resource type="AudioStream" uid="{make_uid(res_path(rel_melody))}" path="{res_path(rel_melody)}" id="4"]
[ext_resource type="AudioStream" uid="{make_uid(res_path(rel_miss))}" path="{res_path(rel_miss)}" id="5"]

[resource]
script = ExtResource("1")
audio = ExtResource("2")
melody_audio = ExtResource("4")
miss_sound = ExtResource("5")
bpm = {float(bpm)!r}
beats_per_bar = {bpb}
first_beat_offset_sec = 0.0
loop_bars = {loop_bars}
loop_count = {loop_count}
calibration_bars = {calibration_bars}
chart = ExtResource("3")
"""
    write_text(os.path.join(root, rel), text)


def balance_jingle_bpms(root: str) -> tuple[float, float]:
    """Jingle tempos default to jingle_good_bpm / jingle_perfect_bpm in the rhythm balance resource."""
    good, perfect = FALLBACK_JINGLE_BPM
    path = os.path.join(root, BALANCE_TRES)
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            text = f.read()
        m = re.search(r"^jingle_good_bpm\s*=\s*([0-9.]+)", text, re.M)
        if m:
            good = float(m.group(1))
        m = re.search(r"^jingle_perfect_bpm\s*=\s*([0-9.]+)", text, re.M)
        if m:
            perfect = float(m.group(1))
    return good, perfect


# ================================================================================================== main

def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default=REPO_ROOT, help="Godot project root the output paths are relative to")
    ap.add_argument("--midi", default=None, help=f"designer MIDI theme (default {DEFAULT_MIDI} under the repo)")
    ap.add_argument("--bpm", type=float, default=None, help="tempo override (default: MIDI tempo + --tempo-offset)")
    ap.add_argument("--tempo-offset", type=float, default=DEFAULT_TEMPO_OFFSET,
                    help="BPM added to the MIDI tempo when --bpm is not given (designer: 8 BPM slower)")
    ap.add_argument("--loops", type=int, default=1, help="scored loops per shift (SongData.loop_count)")
    ap.add_argument("--density", type=float, default=0.5,
                    help="chart upbeats per bar on top of beats 1 and 3 (0 = none, 1 = one in every bar)")
    ap.add_argument("--calibration-bars", type=int, default=2)
    ap.add_argument("--transpose", type=int, default=12, help="semitones added to the melody (piano register)")
    ap.add_argument("--out-wav", default=DEFAULT_SONG_WAV)
    ap.add_argument("--out-melody-wav", default=DEFAULT_MELODY_WAV)
    ap.add_argument("--out-miss-wav", default=DEFAULT_MISS_WAV)
    ap.add_argument("--out-song", default=DEFAULT_SONG_TRES)
    ap.add_argument("--out-chart", default=DEFAULT_CHART_TRES)
    ap.add_argument("--out-jingle-good", default=DEFAULT_JINGLE_GOOD)
    ap.add_argument("--out-jingle-perfect", default=DEFAULT_JINGLE_PERFECT)
    ap.add_argument("--jingle-good-bpm", type=float, default=None,
                    help=f"default: jingle_good_bpm in {BALANCE_TRES} (else {FALLBACK_JINGLE_BPM[0]})")
    ap.add_argument("--jingle-perfect-bpm", type=float, default=None,
                    help=f"default: jingle_perfect_bpm in {BALANCE_TRES} (else {FALLBACK_JINGLE_BPM[1]})")
    ap.add_argument("--skip-song", action="store_true", help="only build the jingles")
    ap.add_argument("--skip-jingles", action="store_true", help="only build the song and chart")
    args = ap.parse_args(argv)

    root = os.path.abspath(args.root)
    midi = args.midi or os.path.join(REPO_ROOT, DEFAULT_MIDI)
    theme = parse_midi(midi)
    tonic = theme.notes[-1][2] % 12 if theme.notes else 0
    bpb = theme.beats_per_bar

    if not args.skip_song:
        bpm = args.bpm or round(round(theme.bpm) + args.tempo_offset, 3)
        section_bars = max(1, math.ceil(theme.end_beat / bpb - 1e-6))
        theme.notes = [n for n in theme.notes if n[0] < section_bars * bpb]  # trim anything past the section
        chords = infer_chords(theme, section_bars, bpb, tonic)
        events = arrange_song(theme, chords, bpb, args.transpose, tonic)
        loop_bars = section_bars * 2  # A (theme) + B (development)
        loop_beats = loop_bars * bpb
        chords = chords + b_section_chords(chords, tonic)
        loop_samples = int(round(loop_beats * 60.0 / bpm * synth.RATE))
        # two synced stems of the same loop: backing (always plays) and the main theme (gated by hits in game)
        backing = render([e for e in events if e.stem == "backing"], bpm, loop_samples, wrap=True, normalize=False)
        melody = render([e for e in events if e.stem == "melody"], bpm, loop_samples, wrap=True, normalize=False)
        synth.normalize_together([backing, melody])
        wav = os.path.join(root, args.out_wav)
        os.makedirs(os.path.dirname(wav), exist_ok=True)
        synth.write_wav(wav, *backing)
        write_import(root, args.out_wav, loop=True)
        synth.write_wav(os.path.join(root, args.out_melody_wav), *melody)
        write_import(root, args.out_melody_wav, loop=True)
        # muffled wrong note around the middle of the theme's register (the game varies its pitch a little)
        pitches = sorted(p + args.transpose for _, _, p, _ in theme.notes)
        miss = os.path.join(root, args.out_miss_wav)
        os.makedirs(os.path.dirname(miss), exist_ok=True)
        synth.write_wav(miss, *synth.wrong_note(pitches[len(pitches) // 2] if pitches else 72))
        write_import(root, args.out_miss_wav, loop=False)
        both = Theme()  # the melody rhythm sounds in both sections (piano in A, flute in B)
        both.notes = theme.notes + [(st + section_bars * bpb, d, p, v) for st, d, p, v in theme.notes]
        beats = build_chart(both, loop_bars, bpb, args.density, args.calibration_bars)
        write_chart(root, args.out_chart, beats)
        write_song(root, args.out_song, args.out_wav, args.out_chart, bpm, bpb, loop_bars, args.loops,
                   args.calibration_bars, args.out_melody_wav, args.out_miss_wav)
        names = "C C# D Eb E F F# G Ab A Bb B".split()
        print(f"song: {bpm} BPM, {bpb}/4, {loop_bars} bars/loop = {loop_samples / synth.RATE:.3f} s, "
              f"{args.loops} scored loops + {args.calibration_bars} calibration bars = "
              f"{(args.loops * loop_beats + args.calibration_bars * bpb) * 60.0 / bpm:.2f} s")
        print("chords: " + " | ".join(names[r] + ("m" if q == "min" else "") for r, q in chords))
        print(f"chart: {len(beats)} notes per loop: {', '.join(fmt_float(b) for b in beats)}")
        print(f"wrote {wav}")

    if not args.skip_jingles:
        good_bpm, perfect_bpm = balance_jingle_bpms(root)
        good_bpm = args.jingle_good_bpm or good_bpm
        perfect_bpm = args.jingle_perfect_bpm or perfect_bpm
        events, beats_len = arrange_jingle(tonic)
        for rel, jbpm in ((args.out_jingle_good, good_bpm), (args.out_jingle_perfect, perfect_bpm)):
            length = int(round((beats_len * 60.0 / jbpm + 1.2) * synth.RATE))
            left, right = render(events, jbpm, length, wrap=False, fade_out_sec=0.25)
            path = os.path.join(root, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            synth.write_wav(path, left, right)
            write_import(root, rel, loop=False)
            print(f"jingle: {jbpm} BPM, {length / synth.RATE:.2f} s -> {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
