class_name SongData
extends Resource
## The night shift song (Night Shift SDD 13.3). Written by `tools/music` as
## `data/night_shift/song.tres`; editable in the Inspector.
##
## Song timeline in beats: [0, calibration_bars * beats_per_bar) is calibration
## (one press per beat, never scored), then [member scored_bars] scored bars that play
## the chart once. The audio is one seamless loop the game keeps looping, so the scored
## part may be shorter or longer than one audio loop.

## ONE seamless loop of [member loop_bars] bars: the backing (everything but the main theme).
@export var audio: AudioStream
## The main theme as a separate stem, sample-aligned with [member audio] (same length, same loop). The game plays
## it only while the player is hitting: a missed note mutes it until the next chart note.
@export var melody_audio: AudioStream
## Muffled "wrong note" played when a scored note is missed.
@export var miss_sound: AudioStream
@export var bpm: float = 100.0
@export var beats_per_bar: int = 4
## Seconds from the start of the audio to the first beat.
@export var first_beat_offset_sec: float = 0.0
## Length of one audio loop in bars.
@export var loop_bars: int = 4
## Length of the scored part (after calibration) in bars; the chart spans it once.
@export var scored_bars: int = 8
## Calibration bars at the start (one expected press per beat, never scored).
@export var calibration_bars: int = 2
@export var chart: ChartData


func seconds_per_beat() -> float:
	return 60.0 / bpm if bpm > 0.0 else 0.0
