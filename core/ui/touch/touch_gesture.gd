class_name TouchGesture
extends RefCounted
## Node-free classifier of one finger's gesture: tap, double tap, long press or drag. Feed it the press, the
## moves and the release with their times (seconds); each call returns what the gesture just became. A long
## press fires while the finger is still down ([method update]); a gesture that became a drag or a long press
## never also ends in a tap.

enum Kind { NONE, TAP, DOUBLE_TAP, LONG_PRESS, DRAG }

var long_press_sec: float = 0.42
var tap_slop: float = 22.0
var double_tap_sec: float = 0.32

var _down: bool = false
var _start: Vector2 = Vector2.ZERO
var _start_time: float = 0.0
var _dragged: bool = false
var _long_pressed: bool = false
var _last_tap_time: float = -INF
var _last_tap_pos: Vector2 = Vector2.INF


static func from_settings(settings: TouchSettings) -> TouchGesture:
	var gesture := TouchGesture.new()
	if settings != null:
		gesture.long_press_sec = settings.long_press_sec
		gesture.tap_slop = settings.tap_slop
		gesture.double_tap_sec = settings.double_tap_sec
	return gesture


func press(position: Vector2, time: float) -> Kind:
	_down = true
	_start = position
	_start_time = time
	_dragged = false
	_long_pressed = false
	return Kind.NONE


## Returns [constant DRAG] once, when the finger first leaves the slop circle.
func move(position: Vector2, time: float) -> Kind:
	if not _down or _dragged:
		return Kind.NONE
	if position.distance_to(_start) > tap_slop:
		_dragged = true
		return Kind.DRAG
	return update(time)


## Call every frame while the finger is down: returns [constant LONG_PRESS] once when it has rested long enough.
func update(time: float) -> Kind:
	if not _down or _dragged or _long_pressed:
		return Kind.NONE
	if time - _start_time >= long_press_sec:
		_long_pressed = true
		return Kind.LONG_PRESS
	return Kind.NONE


func release(position: Vector2, time: float) -> Kind:
	if not _down:
		return Kind.NONE
	var moved: Kind = move(position, time)
	_down = false
	if _dragged or _long_pressed or moved == Kind.DRAG:
		_last_tap_time = -INF
		return Kind.NONE
	if time - _last_tap_time <= double_tap_sec and position.distance_to(_last_tap_pos) <= tap_slop:
		_last_tap_time = -INF
		return Kind.DOUBLE_TAP
	_last_tap_time = time
	_last_tap_pos = position
	return Kind.TAP


## Forgets the finger (for example when a scene takes the gesture over).
func cancel() -> void:
	_down = false
	_dragged = false


func is_down() -> bool:
	return _down


func is_dragging() -> bool:
	return _down and _dragged


func did_long_press() -> bool:
	return _long_pressed


func get_start() -> Vector2:
	return _start
