class_name LevelRevealSounds
extends Resource
## The sounds of the level-up reveal and how loud they play. Edit `data/dungeon/level_reveal_sounds.tres`; the placeholder
## WAVs come from `tools/sfx/generate_reveal_sfx.py`. Played by [RevealAudio].

@export_group("Ambient")
## Quiet loop from the moment the ball appears until the screen closes (Music bus).
@export var ambient: AudioStream
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var ambient_db: float = -24.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var ambient_fade_in: float = 1.7
@export_range(0.0, 10.0, 0.1, "suffix:s") var ambient_fade_out: float = 0.8
@export_group("Chimes")
## Soft chime that rings now and then while the viewer sinks into the ball.
@export var chime: AudioStream
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var chime_db: float = -16.0
## Seconds between two chimes, picked at random between x and y.
@export var chime_every: Vector2 = Vector2(0.33, 0.87)
## The pitches a chime picks from, in semitones.
@export var chime_pitches: Array[float] = [-3.0, 0.0, 4.0]
@export_group("Cards")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var card_db: float = -9.0
## A reroll's quick flips.
@export var flip_plain: AudioStream
@export var flip_common: AudioStream
@export var shake_uncommon: AudioStream
@export var flip_uncommon: AudioStream
@export var shake_rare: AudioStream
@export var rare_fly: AudioStream
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var rare_boom_db: float = -4.5
## The landing of a rare card.
@export var rare_boom: AudioStream
