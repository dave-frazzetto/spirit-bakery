class_name MusicMix
extends RefCounted
## Node-free maths of the dungeon music's crossfade: a mix of 0 is the exploration loop alone, 1 the combat loop alone.

const SILENT_DB: float = -80.0


## [param value] moved toward [param target] by [param delta] seconds of a fade that takes [param seconds] for the
## whole 0..1 range. No duration: the target at once.
static func toward(value: float, target: float, delta: float, seconds: float) -> float:
	if seconds <= 0.0:
		return target
	return move_toward(value, target, delta / seconds)


## Gains of the two loops for a mix: x exploration, y combat. Equal power, so the loudness stays even halfway.
static func gains(mix: float) -> Vector2:
	var angle: float = clampf(mix, 0.0, 1.0) * PI * 0.5
	return Vector2(cos(angle), sin(angle))


## A gain in dB, floored at silence (a gain of 0 has no dB value).
static func to_db(gain: float) -> float:
	if gain <= 0.0:
		return SILENT_DB
	return maxf(linear_to_db(gain), SILENT_DB)
