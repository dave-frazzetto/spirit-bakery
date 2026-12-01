"""Tiny offline synthesizer for the night shift music (Python 3 standard library only).

Every instrument is drawn from simple building blocks, so there are no samples or soundfonts to license:

- damped sine partials computed with a recursive (resonator) oscillator: piano, harp, celesta, pizzicato, mallet;
- a band-limited single-cycle wavetable played with linear interpolation: string pad and flute;
- one-pole low-pass filters for warmth and a small Schroeder/Freeverb-style reverb (4 damped combs + allpasses).

A `Bus` is a mono buffer. In loop mode every write wraps around the loop end (index % length), so note tails that
ring past the end of the loop land at its start and the loop plays back seamlessly. The reverb is warmed up on the
end of the loop before processing it, which makes its tail wrap as well.
"""
from __future__ import annotations

import math
import struct
import wave
from array import array

RATE = 44100


def midi_to_hz(note: float) -> float:
    return 440.0 * 2.0 ** ((note - 69.0) / 12.0)


class Bus:
    """Mono sample buffer. `wrap=True` makes writes past the end land at the start (seamless loop)."""

    def __init__(self, length: int, wrap: bool) -> None:
        self.length = length
        self.wrap = wrap
        self.data = array("d", bytes(8 * length))

    def add(self, start: int, samples: array | list, gain: float = 1.0) -> None:
        data = self.data
        n = self.length
        if self.wrap:
            pos = start % n
            for s in samples:
                data[pos] += s * gain
                pos += 1
                if pos == n:
                    pos = 0
        else:
            for i, s in enumerate(samples):
                j = start + i
                if 0 <= j < n:
                    data[j] += s * gain

    def lowpass(self, cutoff_hz: float) -> None:
        """One-pole low-pass in place (run twice over the loop so the filter state wraps too)."""
        a = 1.0 - math.exp(-2.0 * math.pi * cutoff_hz / RATE)
        data = self.data
        y = 0.0
        passes = 2 if self.wrap else 1
        for p in range(passes):
            for i in range(self.length):
                y += a * (data[i] - y)
                if p == passes - 1:
                    data[i] = y


# ---------------------------------------------------------------------------------------------------- note voices

def _damped_partials(freq: float, dur: float, partials: list[tuple[float, float, float]], attack: float,
                     release: float, gain: float) -> array:
    """Sum of exponentially decaying sines. partials: (frequency ratio, amplitude, decay per second).

    The note sounds for `dur` seconds, then fades out over `release` seconds.
    """
    n_hold = max(1, int(dur * RATE))
    n_rel = max(1, int(release * RATE))
    n = n_hold + n_rel
    out = array("d", bytes(8 * n))
    nyquist = RATE * 0.45
    for ratio, amp, decay in partials:
        f = freq * ratio
        if f >= nyquist or amp <= 0.0:
            continue
        w = 2.0 * math.pi * f / RATE
        r = math.exp(-decay / RATE)
        c = 2.0 * r * math.cos(w)
        r2 = r * r
        # damped sine y[n] = amp * r^n * sin(w*n) by the resonator recurrence y[n] = c*y[n-1] - r2*y[n-2],
        # seeded with y[0] = 0 and y[-1] = -amp*sin(w)/r (the first value written is y[1])
        y1, y2 = 0.0, -amp * math.sin(w) / r
        for i in range(n):
            y = c * y1 - r2 * y2
            out[i] += y
            y2 = y1
            y1 = y
    # attack and release envelope
    n_att = max(1, int(attack * RATE))
    for i in range(min(n_att, n)):
        out[i] *= i / n_att
    for i in range(n_rel):
        k = n_hold + i
        out[k] *= (1.0 - i / n_rel) ** 2
    if gain != 1.0:
        for i in range(n):
            out[i] *= gain
    return out


def piano(note: float, dur: float, velocity: float = 0.8) -> array:
    """Soft felt piano: slightly inharmonic partials, upper partials die faster."""
    f = midi_to_hz(note)
    brightness = 0.55 + 0.45 * velocity
    partials = []
    for k in range(1, 9):
        ratio = k * math.sqrt(1.0 + 0.0004 * k * k)
        amp = (brightness ** (k - 1)) / k ** 1.25
        decay = 0.9 + 0.55 * k * math.sqrt(f / 261.6)
        partials.append((ratio, amp, decay))
    # a faint detuned unison on the fundamental for warmth
    partials.append((1.0012, 0.35, 1.1))
    return _damped_partials(f, dur, partials, attack=0.006, release=0.22, gain=0.33 * velocity)


def harp(note: float, velocity: float = 0.7) -> array:
    """Plucked harp: rounded tone that rings about two seconds."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 1.6), (2.0, 0.42, 2.6), (3.0, 0.18, 3.8), (4.0, 0.08, 5.0), (5.0, 0.04, 6.5)]
    return _damped_partials(f, 1.6, partials, attack=0.004, release=0.5, gain=0.26 * velocity)


def celesta(note: float, velocity: float = 0.6) -> array:
    """Music-box / celesta sparkle: pure fundamental plus a bright, quickly fading inharmonic overtone."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 2.2), (4.0, 0.25, 9.0), (6.8, 0.07, 16.0)]
    return _damped_partials(f, 1.1, partials, attack=0.002, release=0.4, gain=0.2 * velocity)


def pizzicato(note: float, velocity: float = 0.8) -> array:
    """Short plucked string for the beat pulse."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 7.0), (2.0, 0.5, 11.0), (3.0, 0.22, 16.0), (4.0, 0.1, 22.0)]
    return _damped_partials(f, 0.32, partials, attack=0.003, release=0.12, gain=0.42 * velocity)


def mallet(note: float, velocity: float = 0.7) -> array:
    """Soft marimba-like knock: fundamental with the typical 4x and 10x overtones, very short."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 9.0), (3.93, 0.3, 30.0), (9.2, 0.06, 60.0)]
    return _damped_partials(f, 0.25, partials, attack=0.0015, release=0.08, gain=0.22 * velocity)


# ---------------------------------------------------------------------------------------------------- arcade voices
# Used by the slot-machine celebration jingle: bright, busy and synthetic on purpose.

class _Lcg:
    """Deterministic noise source (the build must be byte-identical on every run)."""

    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF

    def next(self) -> float:
        self.state = (1664525 * self.state + 1013904223) & 0xFFFFFFFF
        return self.state / 2147483648.0 - 1.0


def blip(note: float, velocity: float = 0.8, length: float = 0.07) -> array:
    """Square-ish arcade blip (odd harmonics) with a fast decay: the spinning reels."""
    f = midi_to_hz(note)
    partials = [(float(k), 1.0 / k, 18.0 + 4.0 * k) for k in (1, 3, 5, 7, 9)]
    return _damped_partials(f, length, partials, attack=0.001, release=0.03, gain=0.22 * velocity)


def bell(note: float, velocity: float = 0.8) -> array:
    """Bright inharmonic bell: the 'ding ding ding' of a payout."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 2.5), (2.0, 0.6, 3.5), (2.76, 0.5, 5.0), (5.4, 0.3, 9.0), (8.93, 0.15, 14.0)]
    return _damped_partials(f, 0.9, partials, attack=0.001, release=0.3, gain=0.2 * velocity)


def coin(note: float, velocity: float = 0.8) -> array:
    """Classic two-step coin pickup: a short blip and then the same blip a fourth higher."""
    a = blip(note, velocity, 0.045)
    b = blip(note + 5, velocity, 0.16)
    gap = int(0.05 * RATE)
    out = array("d", bytes(8 * max(len(a), gap + len(b))))
    for i, v in enumerate(a):
        out[i] += v
    for i, v in enumerate(b):
        out[gap + i] += v
    return out


def glide(note: float, semitones: float, dur: float, velocity: float = 0.7, vibrato_hz: float = 9.0) -> array:
    """Whistle sliding by `semitones` over `dur` seconds, with a fast vibrato (siren / slide whistle)."""
    n = max(1, int(dur * RATE))
    rel = int(0.06 * RATE)
    out = array("d", bytes(8 * (n + rel)))
    phase = 0.0
    for i in range(n + rel):
        t = min(i, n) / n
        st = note + semitones * t + 0.35 * math.sin(2.0 * math.pi * vibrato_hz * i / RATE)
        phase += 2.0 * math.pi * midi_to_hz(st) / RATE
        env = min(1.0, i / (0.01 * RATE))
        if i >= n:
            env *= 1.0 - (i - n) / rel
        out[i] = (math.sin(phase) + 0.25 * math.sin(2.0 * phase)) * env * 0.18 * velocity
    return out


def snare(velocity: float = 0.8, seed: int = 1) -> array:
    """Short noise burst with a little body: drum roll and the final crash."""
    rng = _Lcg(seed)
    n = int(0.12 * RATE)
    out = array("d", bytes(8 * n))
    w = 2.0 * math.pi * 190.0 / RATE
    for i in range(n):
        env = math.exp(-i / (0.035 * RATE))
        out[i] = (0.8 * rng.next() + 0.4 * math.sin(w * i)) * env * 0.3 * velocity
    return out


def crash(velocity: float = 0.9, seed: int = 7) -> array:
    """Long bright noise wash for the jackpot hit."""
    rng = _Lcg(seed)
    n = int(1.4 * RATE)
    out = array("d", bytes(8 * n))
    prev = 0.0
    for i in range(n):
        x = rng.next()
        hp = x - prev  # crude high-pass makes it hiss like a cymbal
        prev = x
        out[i] = hp * math.exp(-i / (0.45 * RATE)) * 0.2 * velocity
    return out


# ---------------------------------------------------------------------------------------------------- hand percussion
# The song's pulse: playful hand percussion instead of a metronome tick (designer request).

def _noise_burst(n: int, seed: int, decay_sec: float, attack_sec: float, highpass: bool) -> array:
    rng = _Lcg(seed)
    out = array("d", bytes(8 * n))
    prev = 0.0
    n_att = max(1, int(attack_sec * RATE))
    for i in range(n):
        x = rng.next()
        v = x - prev if highpass else x
        prev = x
        env = math.exp(-i / (decay_sec * RATE)) * min(1.0, i / n_att)
        out[i] = v * env
    return out


def woodblock(note: float, velocity: float = 0.8) -> array:
    """Hollow temple-block knock, pitched."""
    f = midi_to_hz(note)
    partials = [(1.0, 1.0, 28.0), (2.48, 0.35, 45.0), (4.1, 0.12, 70.0)]
    return _damped_partials(f, 0.12, partials, attack=0.0008, release=0.04, gain=0.3 * velocity)


def bongo(note: float, velocity: float = 0.8, seed: int = 3) -> array:
    """Small hand drum: a pitch-dropping membrane tone plus a fingertip click."""
    f0 = midi_to_hz(note)
    n = int(0.28 * RATE)
    out = array("d", bytes(8 * n))
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = f0 * (1.0 + 0.35 * math.exp(-t / 0.012))
        phase += 2.0 * math.pi * f / RATE
        out[i] = math.sin(phase) * math.exp(-t / 0.07)
    click = _noise_burst(int(0.01 * RATE), seed, 0.003, 0.0005, True)
    for i, v in enumerate(click):
        out[i] += 0.5 * v
    for i in range(n):
        out[i] *= 0.32 * velocity
    return out


def frame_drum(velocity: float = 0.8) -> array:
    """Soft low frame drum thump (the 'kick' of the arrangement, no hard attack)."""
    n = int(0.45 * RATE)
    out = array("d", bytes(8 * n))
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 62.0 + 55.0 * math.exp(-t / 0.03)
        phase += 2.0 * math.pi * f / RATE
        env = math.exp(-t / 0.16) * min(1.0, i / (0.004 * RATE))
        out[i] = math.sin(phase) * env * 0.55 * velocity
    return out


def shaker(velocity: float = 0.6, seed: int = 11) -> array:
    """Seed shaker: a soft swell of bright noise."""
    out = _noise_burst(int(0.09 * RATE), seed, 0.035, 0.018, True)
    for i in range(len(out)):
        out[i] *= 0.22 * velocity
    return out


def tambourine(velocity: float = 0.7, seed: int = 21) -> array:
    """Jingles: bright noise plus a few metallic partials."""
    n = int(0.25 * RATE)
    out = _noise_burst(n, seed, 0.06, 0.001, True)
    metal = _damped_partials(midi_to_hz(100), 0.15, [(1.0, 1.0, 25.0), (1.41, 0.8, 28.0), (1.83, 0.6, 32.0)],
                             attack=0.001, release=0.05, gain=0.5)
    for i in range(min(n, len(metal))):
        out[i] = 0.6 * out[i] + 0.4 * metal[i]
    for i in range(n):
        out[i] *= 0.26 * velocity
    return out


def triangle(velocity: float = 0.6) -> array:
    """Orchestral triangle 'ting' with a long shimmer."""
    f = midi_to_hz(100)
    partials = [(1.0, 1.0, 1.6), (2.76, 0.5, 2.2), (5.1, 0.35, 3.0), (7.3, 0.2, 4.0)]
    return _damped_partials(f, 1.4, partials, attack=0.001, release=0.4, gain=0.08 * velocity)


# ---------------------------------------------------------------------------------------------------- wavetables

TABLE_SIZE = 2048


def _make_table(harmonics: list[float]) -> array:
    t = array("d", bytes(8 * (TABLE_SIZE + 1)))
    for k, amp in enumerate(harmonics, start=1):
        if amp == 0.0:
            continue
        for i in range(TABLE_SIZE):
            t[i] += amp * math.sin(2.0 * math.pi * k * i / TABLE_SIZE)
    peak = max(abs(v) for v in t) or 1.0
    for i in range(TABLE_SIZE):
        t[i] /= peak
    t[TABLE_SIZE] = t[0]
    return t


# soft, darkened saw for strings; flute is nearly a sine with a touch of 2nd/3rd harmonic
STRING_TABLE = _make_table([1.0 / k * (0.82 ** (k - 1)) for k in range(1, 11)])
FLUTE_TABLE = _make_table([1.0, 0.18, 0.06, 0.02])


def _wavetable_note(table: array, freq: float, dur: float, attack: float, release: float, gain: float,
                    vibrato_hz: float = 0.0, vibrato_depth: float = 0.0, phase0: float = 0.0) -> array:
    n_hold = max(1, int(dur * RATE))
    n_rel = max(1, int(release * RATE))
    n = n_hold + n_rel
    n_att = max(1, int(attack * RATE))
    out = array("d", bytes(8 * n))
    inc = freq * TABLE_SIZE / RATE
    ph = phase0 * TABLE_SIZE
    # vibrato LFO by a recursive undamped oscillator (cheap); it fades in after the attack
    if vibrato_depth > 0.0:
        lw = 2.0 * math.pi * vibrato_hz / RATE
        lc = 2.0 * math.cos(lw)
        l1, l2 = 0.0, -math.sin(lw)
    else:
        lc = l1 = l2 = 0.0
    size = TABLE_SIZE
    for i in range(n):
        if vibrato_depth > 0.0:
            lv = lc * l1 - l2
            l2 = l1
            l1 = lv
            depth = vibrato_depth * min(1.0, i / (n_att * 2.0))
            ph += inc * (1.0 + depth * lv)
        else:
            ph += inc
        if ph >= size:
            ph -= size * int(ph / size)
        k = int(ph)
        frac = ph - k
        a = table[k]
        v = a + (table[k + 1] - a) * frac
        if i < n_att:
            env = i / n_att
        elif i >= n_hold:
            env = 1.0 - (i - n_hold) / n_rel
            env *= env
        else:
            env = 1.0
        out[i] = v * env * gain
    return out


def strings(note: float, dur: float, velocity: float = 0.6, voice_index: int = 0) -> array:
    """Light string pad: two slightly detuned soft saws with slow attack and release."""
    f = midi_to_hz(note)
    a = _wavetable_note(STRING_TABLE, f * 1.0023, dur, 0.45, 0.7, 0.07 * velocity, 5.1, 0.0016,
                        phase0=0.13 * voice_index)
    b = _wavetable_note(STRING_TABLE, f * 0.9977, dur, 0.45, 0.7, 0.07 * velocity, 4.7, 0.0016,
                        phase0=0.57 + 0.11 * voice_index)
    for i in range(len(a)):
        a[i] += b[i]
    return a


def flute(note: float, dur: float, velocity: float = 0.6) -> array:
    """Breathy-free soft flute: near sine with gentle delayed vibrato."""
    f = midi_to_hz(note)
    return _wavetable_note(FLUTE_TABLE, f, dur, 0.06, 0.18, 0.13 * velocity, 5.3, 0.004)


# ---------------------------------------------------------------------------------------------------- reverb

class _Comb:
    def __init__(self, delay: int, feedback: float, damp: float) -> None:
        self.buf = array("d", bytes(8 * delay))
        self.idx = 0
        self.feedback = feedback
        self.damp = damp
        self.store = 0.0


def reverb(signal: array, wrap: bool, room: float = 0.82, damp: float = 0.35) -> tuple[array, array]:
    """Mono in, stereo wet out. Freeverb-style: 4 lowpass-feedback combs, then 2 allpasses per side.

    With wrap=True the filters first run over the last seconds of the signal (warm-up), so the wet tail of the
    loop end flows into the loop start exactly as it would during looped playback.
    """
    n = len(signal)
    comb_delays = [1116, 1188, 1277, 1356]
    combs = [_Comb(d, room, damp) for d in comb_delays]
    ap_l = [[array("d", bytes(8 * d)), 0] for d in (556, 441)]
    ap_r = [[array("d", bytes(8 * d)), 0] for d in (579, 464)]
    warm = min(n, int(4.0 * RATE)) if wrap else 0
    out_l = array("d", bytes(8 * n))
    out_r = array("d", bytes(8 * n))
    total = warm + n
    start = n - warm
    for t in range(total):
        x = signal[(start + t) % n] if t < warm else signal[t - warm]
        acc = 0.0
        for c in combs:
            buf = c.buf
            i = c.idx
            o = buf[i]
            c.store = o * (1.0 - c.damp) + c.store * c.damp
            buf[i] = x + c.store * c.feedback
            i += 1
            c.idx = 0 if i == len(buf) else i
            acc += o
        yl = acc
        for ap in ap_l:
            buf, i = ap
            bo = buf[i]
            buf[i] = yl + bo * 0.5
            yl = bo - yl
            i += 1
            ap[1] = 0 if i == len(buf) else i
        yr = acc
        for ap in ap_r:
            buf, i = ap
            bo = buf[i]
            buf[i] = yr + bo * 0.5
            yr = bo - yr
            i += 1
            ap[1] = 0 if i == len(buf) else i
        if t >= warm:
            out_l[t - warm] = yl * 0.25
            out_r[t - warm] = yr * 0.25
    return out_l, out_r


# ---------------------------------------------------------------------------------------------------- mixdown

def mix(buses: list[tuple[Bus, float, float, float]], length: int, wrap: bool, peak: float = 0.89,
        fade_out_sec: float = 0.0, normalize: bool = True) -> tuple[array, array]:
    """buses: (bus, gain, pan -1..1, reverb send). Returns stereo, normalized to `peak` unless `normalize` is False
    (stems are normalized together by the caller so they keep their balance when summed in the game)."""
    left = array("d", bytes(8 * length))
    right = array("d", bytes(8 * length))
    send = array("d", bytes(8 * length))
    for bus, gain, pan, rev in buses:
        gl = gain * math.cos((pan + 1.0) * math.pi / 4.0) * math.sqrt(2.0)
        gr = gain * math.sin((pan + 1.0) * math.pi / 4.0) * math.sqrt(2.0)
        d = bus.data
        for i in range(length):
            v = d[i]
            left[i] += v * gl
            right[i] += v * gr
            send[i] += v * gain * rev
    wet_l, wet_r = reverb(send, wrap)
    for i in range(length):
        left[i] += wet_l[i]
        right[i] += wet_r[i]
    if fade_out_sec > 0.0:
        nf = min(length, int(fade_out_sec * RATE))
        for k in range(nf):
            g = (k / nf) ** 2
            left[length - 1 - k] *= g
            right[length - 1 - k] *= g
    if not normalize:
        return left, right
    m = max(max(abs(v) for v in left), max(abs(v) for v in right)) or 1.0
    scale = peak / m
    for i in range(length):
        left[i] *= scale
        right[i] *= scale
    return left, right


def write_wav(path: str, left: array, right: array) -> None:
    pcm = array("h", bytes(2 * 2 * len(left)))
    for i in range(len(left)):
        pcm[2 * i] = max(-32767, min(32767, int(round(left[i] * 32767.0))))
        pcm[2 * i + 1] = max(-32767, min(32767, int(round(right[i] * 32767.0))))
    if struct.pack("=h", 1) != struct.pack("<h", 1):
        pcm.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def normalize_together(stems: list[tuple[array, array]], peak: float = 0.89) -> None:
    """Scales every stem by one factor so that their SUM peaks at `peak` (the game plays them together)."""
    n = len(stems[0][0])
    m = 0.0
    for i in range(n):
        lv = sum(st[0][i] for st in stems)
        rv = sum(st[1][i] for st in stems)
        m = max(m, abs(lv), abs(rv))
    scale = peak / (m or 1.0)
    for left, right in stems:
        for i in range(n):
            left[i] *= scale
            right[i] *= scale


def wrong_note(note: float) -> tuple[array, array]:
    """Muffled 'wrong note' for a missed hit: a dull minor-second piano cluster under a heavy low-pass, with a thud."""
    n = int(0.6 * RATE)
    bus = Bus(n, False)
    for p, v in ((note, 0.9), (note + 1, 0.8), (note - 6, 0.6)):  # minor second + tritone: unmistakably wrong
        bus.add(0, piano(p, 0.22, v))
    bus.add(0, frame_drum(0.5))
    bus.lowpass(650.0)
    bus.lowpass(900.0)
    d = bus.data
    m = max(abs(v) for v in d) or 1.0
    left = array("d", (v / m * 0.7 for v in d))
    right = array("d", left)
    return left, right
