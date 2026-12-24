---
type: Architecture Decision Record
title: 'Night shift song pipeline: own synth, two stems and hit-gated main theme'
description: tools/music renders the song with a Python stdlib synth to WAV in Git LFS as a seamless loop plus a beat-position chart; backing and main theme are separate stems played in sync and the theme is gated by hits; the celebration is one slot-machine jingle at two tempos.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T13:10:44Z
status: deprecated
lifecycle: superseded
superseded_by: pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe
deciders: []
---

# Night shift song pipeline: own synth, two stems and hit-gated main theme

## Status

Superseded by `pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe` (Pastry Time is no longer a rhythm game).

## Context

SDD 13 asks for a looping song built from the designer's MIDI theme, a chart in beat positions and tempo changes
without code changes. FluidSynth, soundfonts and numpy were not available, and the designer later asked for the
main theme to play only when the player hits notes (a miss mutes it and plays a muffled wrong note) and for a
"crazier, slot-machine" celebration jingle.

## Decision

- `tools/music/build_song.py` with its own `synth.py` (Python standard library only: decaying sine partials,
  wavetables, noise, one-pole filters, a small Freeverb) parses the MIDI, arranges an A/B loop (16 bars at 104 BPM by
  default) and writes deterministic outputs. Audio is 44.1 kHz 16-bit WAV stored in Git LFS with committed `.import`
  files (forward loop). No third-party audio assets, so no licence constraints.
- The audio is ONE seamless loop (note tails wrap, filters and reverb warmed around the loop) that the game keeps
  looping; `SongData` holds bpm, offset, loop bars, scored bars and calibration bars, and `ChartData.note_beats` stores
  the beats of the scored part, played once, so a rebuild at another tempo needs no code. The scored length is
  independent of the audio loop (2026-12-02: 8 scored bars over the 16-bar loop, half the earlier one-loop shift; the
  chart is the hand-designed `CHART_PATTERN` table in `build_song.py`).
- Two sample-aligned stems: `SongData.audio` (backing) and `SongData.melody_audio` (main theme), plus
  `SongData.miss_sound`. The Pastry Time scene mixes them in one runtime `AudioStreamSynchronized` on one
  `AudioStreamPlayer` (built per scene, never mutating the shared SongData), so seek, pause, count-in duck and end fade
  act on both and the beat clock reads one playback position (verified: it wraps with the loop). Rejected: two players
  started together, which can drift and need re-syncing.
- Gating rule, node-free in `MelodyGate`: before the scored part the theme always plays; in the scored part note k
  owns the theme from `t_k - window` to `t_(k+1) - window`, audible while HIT or PENDING, muted (fade
  `melody_fade_sec` to `melody_muted_db`) once MISS. Each frame with new misses plays `miss_sound` once
  (`miss_sound_db`, pitch +/- `miss_pitch_spread`). Tunables in `RhythmBalance`, group "Main theme gating".
- The celebration is one slot-machine jingle arrangement rendered at two tempos (Good 130, Perfect 175 BPM).

## Consequences

- Rebuilding is one command and byte-identical; the sound is placeholder quality and can be replaced by recordings
  that keep the same stem split and loop length.
- A missed note's onset is still heard (it is PENDING until its window closes), then the theme cuts and the wrong
  note covers it.
- Replaying a rewound bar keeps earlier misses muted, as the rule says.
