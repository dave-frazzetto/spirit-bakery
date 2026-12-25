class_name StirTracker
extends RefCounted
## Turns a stream of pointer positions around a centre into turns of stirring (SDD 14, "Stir"). Either direction counts
## as positive, and changing direction is fine. Positions closer to the centre than the minimum radius count nothing,
## and the movement through there is never counted (re-entering starts afresh). Movement faster than the cap counts only
## up to the cap. Call [method reset] when the pointer is released.

var _min_radius: float
var _max_turns_per_sec: float
var _angle: float = 0.0
var _tracking: bool = false


## [param min_radius] is a fraction (0..1) of the stir area's radius given to [method push].
func _init(min_radius: float = 0.2, max_turns_per_sec: float = 4.0) -> void:
	_min_radius = min_radius
	_max_turns_per_sec = max_turns_per_sec


## The turns (1.0 = a full circle) made since the last call: the pointer is at [param position], [param delta] seconds
## after it, around [param centre] in a stir area of [param radius] pixels.
func push(position: Vector2, centre: Vector2, radius: float, delta: float) -> float:
	var offset: Vector2 = position - centre
	if offset.is_zero_approx() or offset.length() < _min_radius * radius:
		_tracking = false
		return 0.0
	var angle: float = offset.angle()
	var turns: float = 0.0
	if _tracking:
		turns = absf(wrapf(angle - _angle, -PI, PI)) / TAU
	_angle = angle
	_tracking = true
	return minf(turns, _max_turns_per_sec * maxf(delta, 0.0))


## Forgets the last position, so the next one does not count the jump to it.
func reset() -> void:
	_tracking = false


## The angle (radians) of the last position outside the minimum radius, for a view to aim the ladle.
func last_angle() -> float:
	return _angle
