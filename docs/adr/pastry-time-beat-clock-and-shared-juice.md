---
type: Architecture Decision Record
title: Pastry Time beat clock and shared juice
description: The rhythm scene drives visuals and judging from the audio playback position (latency compensated, wall-clock fallback), every (re)start goes through a beat-timed count-in, and the combat glow/fire/fireworks are extracted to core/ui/juice and shared with the baking meter and results screen.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T12:56:31Z
status: deprecated
lifecycle: superseded
superseded_by: pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe
deciders: []
---

# Pastry Time beat clock and shared juice

## Status

Superseded by `pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe` (Pastry Time is no longer a rhythm game).

## Context

Pastry Time (Night Shift SDD 11.6, 12, 13.5, 14) needs converging lines that meet the cauldron on the beat as
heard, pause/resume on the song's own beat, and a baking meter and results screen that reuse the combat glow, fire
and fireworks instead of new effects. Tests must run headless with no audio device.

## Decision

- Song time is read every frame from `AudioStreamPlayer.get_playback_position() + AudioServer.get_time_since_last_mix()
  - AudioServer.get_output_latency()` through `SongClock.sync` (loop counter on wrap), kept monotonic inside a play
  segment. When the audio position is unusable (not playing, no audio device, or more than 0.25 s off the wall clock
  right after a seek) the wall clock of the current play segment is used. Lines are drawn from this clock (they meet
  on the beat as heard); the calibration offset only shifts judgement (`RhythmJudge`).
- Amendment (main theme gating): the music is two stems mixed in one runtime `AudioStreamSynchronized` on the one
  player, so the clock above still reads a single playback position and seek/pause/count-in/fade act on both stems.
  While the audio position advances, the wall-clock fallback is re-anchored on the audio clock every frame, so the
  small drift between the audio and system clocks cannot build up to the 0.25 s threshold over the 41 s song (a stuck
  position still falls back). Gating itself: ADR `night-shift-song-pipeline-stems-and-gated-theme`.
- Every (re)start of play is a count-in: the music starts `countdown_beats` before the resume beat, softly (fading up
  to full on the resume beat), with 4-3-2-1 and a tick on each song beat; presses before the resume beat (minus one
  hit window) are ignored. Calibration starts and restarts this way from beat 0; a scored pause rewinds to the start
  of the bar. Maths in `RhythmTiming` (unit-tested). Rejected: a silent wall-clock countdown then starting the audio,
  which switches clocks at the resume beat and can jump the lines.
- Amendment (web export): the web preset has `thread_support=false`, so web audio defaults to Sample playback, which
  `AudioStreamSynchronized` does not support. The Music player sets `playback_type = Stream`
  (`AudioServer.PLAYBACK_TYPE_STREAM`) in `pastry_time.tscn`; the tick, wrong-note and jingle players play plain
  samples and keep the default.
- Amendment (review fixes): a pause during a count-in (before the beat it leads into) resumes at that same beat, so
  repeated pauses never rewind further (`RhythmTiming.resume_beat`). A scored press that matches no pending note is a
  stray press (`RhythmJudge.STRAY`): it lowers the meter like a miss, with the Miss popup and the wrong note (once per
  frame), so mashing cannot reach Perfect (SDD 12.7); the main-theme gate stays per note. Calibration discards presses
  more than `max_calibration_offset_ms` from their beat and clamps the offset to that range.
- The combat SequenceJuice effects moved to `core/ui/juice/` (`GlowFx` + `edge_glow.gdshader`, `FireFx`,
  `FireworksFx` + `firework_burst.tscn`, shared `soft_dot.tres` / `additive.tres`), plus a new `ConfettiFx`.
  SequenceJuice instances them with identical values; the baking meter and the results banner/celebration use them.
- Test API: payload `instant` / `instant_hit_fraction` or `PastryTimeScene.auto_finish_hit_fraction` resolves a
  shift with an evenly spread hit pattern, no audio needed.

## Consequences

- Visuals cannot drift from the music; output latency is handled without a user setting.
- A look change to glow, fire or fireworks applies to combat and Pastry Time together.
- The count-in replays the previous bar quietly before play resumes (also before the warm-up, which starts on the
  loop's last bar).
