class_name StirTracker
extends RefCounted
## Turns a stream of pointer positions around a centre into turns of stirring (SDD 14, "Stir"). Either direction counts
## as positive, and changing direction is fine. Positions closer to the centre than the minimum radius count nothing,
## and a movement that passes through there is not counted either, even when no position was reported inside it
## (stirring starts afresh from the new position). Call [method reset] when the pointer is released.
##
## That is the rule of the mouse on the pot ([method push]). A thumb on the touch pad has a forgiving one
## ([method push_travel]): the way travelled counts, whatever its shape.
##
## The speed cap holds over time, not per call: every call earns the turns the cap allows for its time and a movement
## spends them, so a pointer that reports less often than the screen redraws loses nothing.

## Seconds of unused allowance kept for a later movement: longer than the gap between two reports of a slow pointer.
const ALLOWANCE_SEC: float = 0.1

var _min_radius: float
var _max_turns_per_sec: float
var _angle: float = 0.0
## The last position, relative to the centre.
var _offset := Vector2.ZERO
var _tracking: bool = false
## Turns that may still be counted now.
var _allowance: float = 0.0


## [param min_radius] is a fraction (0..1) of the stir area's radius given to [method push].
func _init(min_radius: float = 0.2, max_turns_per_sec: float = 4.0) -> void:
	_min_radius = min_radius
	_max_turns_per_sec = max_turns_per_sec


## The turns (1.0 = a full circle) made since the last call: the pointer is at [param position], [param delta] seconds
## after it, around [param centre] in a stir area of [param radius] pixels.
func push(position: Vector2, centre: Vector2, radius: float, delta: float) -> float:
	var offset: Vector2 = position - centre
	var inner: float = _min_radius * radius
	if offset.is_zero_approx() or offset.length() < inner:
		reset()
		return 0.0
	if _tracking and _passes_middle(_offset, offset, inner):
		reset()
	var angle: float = offset.angle()
	var turns: float = 0.0
	if _tracking:
		turns = _capped(absf(wrapf(angle - _angle, -PI, PI)) / TAU, delta)
	_angle = angle
	_offset = offset
	_tracking = true
	return turns


## The touch pad's turns since the last call: one for every circumference travelled of a circle of
## [param circle_ratio] times [param radius], so circles, ovals and scribbles all stir, anywhere, with no dead centre.
## The same speed cap as [method push].
func push_travel(position: Vector2, centre: Vector2, radius: float, circle_ratio: float, delta: float) -> float:
	var offset: Vector2 = position - centre
	var circumference: float = TAU * circle_ratio * radius
	var turns: float = 0.0
	if _tracking and circumference > 0.0:
		turns = _capped(offset.distance_to(_offset) / circumference, delta)
	if not offset.is_zero_approx():
		_angle = offset.angle()
	_offset = offset
	_tracking = true
	return turns


## Forgets the last position, so the next one does not count the jump to it.
func reset() -> void:
	_tracking = false
	_allowance = 0.0


## The angle (radians) of the last position outside the minimum radius, for a view to aim the ladle.
func last_angle() -> float:
	return _angle


## As much of [param turns] as the speed cap allows after [param delta] more seconds.
func _capped(turns: float, delta: float) -> float:
	var time: float = maxf(delta, 0.0)
	_allowance = minf(_allowance + _max_turns_per_sec * time, _max_turns_per_sec * maxf(ALLOWANCE_SEC, time))
	var counted: float = minf(turns, _allowance)
	_allowance -= counted
	return counted


## The straight way between two positions (relative to the centre) comes closer to the centre than [param inner].
static func _passes_middle(from: Vector2, to: Vector2, inner: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, to).length() < inner
