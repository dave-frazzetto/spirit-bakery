class_name RhythmBalance
extends Resource
## Tunables of the Pastry Time rhythm game, grading and results screen (Night
## Shift SDD 12.6, 14.3b, 14.5). Saved as `data/night_shift/rhythm_balance.tres`.

@export_group("Grading")
## Final meter level from which the shift is Good.
@export_range(0.0, 1.0, 0.01) var good_threshold: float = 0.5
## Final meter level from which the shift is Perfect.
@export_range(0.0, 1.0, 0.01) var perfect_threshold: float = 0.7
## Extra pastries per batch on Good, as a fraction of the base yield (rounded, at least 1).
@export_range(0.0, 2.0, 0.01) var good_bonus: float = 0.15
## Extra pastries per batch on Perfect, as a fraction of the base yield (rounded, at least 1).
@export_range(0.0, 2.0, 0.01) var perfect_bonus: float = 0.30

@export_group("Judging")
## Half-width of the hit window in milliseconds: a press within +/- this of a note is a hit.
@export_range(10.0, 500.0, 1.0) var hit_window_ms: float = 140.0
## Meter gained per hit note. Tuning (default 0.04 fill, 0.02 drop): reaching the
## 0.7 Perfect line from empty takes 18 net hits (hits*fill - misses*drop), so on a
## ~40-note chart a player can miss about a third of the notes and still finish
## Perfect, and a clean run fills the meter by note 25 (fire shows from 0.85).
## Raise the fill or lower the drop to make it easier; keep drop near fill / 2.
@export_range(0.0, 1.0, 0.005) var meter_fill_per_hit: float = 0.04
## Meter lost per missed note (about half the fill, SDD 12.5).
@export_range(0.0, 1.0, 0.005) var meter_drop_per_miss: float = 0.02
## Meter level where the "fire" VFX starts (inside the Perfect zone).
@export_range(0.0, 1.0, 0.01) var fire_threshold: float = 0.85

@export_group("Main theme gating")
## Seconds to fade the main-theme stem out after a miss (and back in after a hit).
@export_range(0.0, 0.5, 0.005) var melody_fade_sec: float = 0.04
## Volume of the main-theme stem while muted by a miss (-80 = silent).
@export_range(-80.0, 0.0, 1.0) var melody_muted_db: float = -80.0
## Volume of the muffled wrong-note sound on a miss.
@export_range(-40.0, 12.0, 0.5) var miss_sound_db: float = -4.0
## Random pitch spread of the wrong-note sound (0.06 = +/- 6%), so repeated misses do not sound identical.
@export_range(0.0, 0.5, 0.01) var miss_pitch_spread: float = 0.06

@export_group("Calibration and visuals")
## Calibration presses needed for a valid offset; fewer falls back to the last offset.
@export_range(0, 16) var min_calibration_presses: int = 4
## Largest calibration offset in milliseconds: warm-up presses further than this from their beat are discarded as
## outliers, and the measured offset is clamped to +/- this.
@export_range(0.0, 500.0, 1.0) var max_calibration_offset_ms: float = 150.0
## Beats ahead of a note at which the converging lines appear at the screen edges.
@export_range(0.25, 8.0, 0.25) var lead_time_beats: float = 2.0
## Seconds the meter holds its final level before the results screen.
@export_range(0.0, 5.0, 0.1) var meter_hold_sec: float = 1.5
## Countdown beats after resuming from pause.
@export_range(1, 8) var countdown_beats: int = 4

@export_group("Results screen")
## Seconds after the results screen opens during which all input is ignored (leftover rhythm taps).
@export_range(0.0, 3.0, 0.05) var results_input_grace_sec: float = 0.8
## Seconds each pastry line takes to count up.
@export_range(0.05, 3.0, 0.05) var reveal_line_sec: float = 0.6
## Scale of the pop when a line or the banner appears.
@export_range(1.0, 3.0, 0.05) var reveal_pop_scale: float = 1.3
## Colour of the bonus part of a line.
@export var bonus_color: Color = Color(1.0, 0.82, 0.25)
## Confetti particles on Good / Perfect.
@export_range(0, 2000) var confetti_good: int = 80
@export_range(0, 2000) var confetti_perfect: int = 200
## Fireworks bursts on Good / Perfect.
@export_range(0, 50) var fireworks_good: int = 3
@export_range(0, 50) var fireworks_perfect: int = 8
## Celebration jingle rendered at the Good / Perfect tempo (one source, two tempos).
@export var jingle_good: AudioStream
@export var jingle_perfect: AudioStream
## BPM the jingle tool rendered for Good / Perfect (documentation; the tool reads them as defaults).
@export_range(40.0, 300.0, 1.0) var jingle_good_bpm: float = 130.0
@export_range(40.0, 300.0, 1.0) var jingle_perfect_bpm: float = 175.0
