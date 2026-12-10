@tool
class_name Hourglass
extends Control
## The cafe's countdown (PRD cafe-and-popularity, ADR cafe-session-is-a-fixed-time-window): an hourglass whose top
## bulb empties into the bottom one as the session's window runs out, with a thin stream of falling sand. In the last
## [member warning_seconds] the sand turns [member warning_color] and the glass pulses. Drawn in code, no texture;
## presentation only: the shop front calls [method set_time] every frame.

## Seconds left from which the hourglass warns (red sand, pulse).
@export_range(0.0, 60.0, 0.5) var warning_seconds: float = 10.0
## Pulses per second while warning.
@export_range(0.1, 6.0, 0.1) var pulse_speed: float = 2.0
## Extra scale at the top of a pulse.
@export_range(0.0, 0.5, 0.01) var pulse_scale: float = 0.12
@export var frame_color: Color = Color(0.45, 0.28, 0.14)
@export var frame_edge_color: Color = Color(0.25, 0.14, 0.06)
@export var glass_color: Color = Color(0.85, 0.92, 1.0, 0.22)
@export var glass_edge_color: Color = Color(0.9, 0.95, 1.0, 0.85)
@export var sand_color: Color = Color(0.98, 0.8, 0.38)
@export var warning_color: Color = Color(1.0, 0.3, 0.22)
## Share of the bulb width the neck keeps open.
@export_range(0.02, 0.3, 0.01) var neck_ratio: float = 0.08

## Shifts the drawing away from its place (the host moves it aside while a panel needs the spot).
var offset: Vector2 = Vector2.ZERO:
	set(value):
		offset = value
		pivot_offset = size * 0.5 + offset
		queue_redraw()

var _ratio: float = 1.0
var _seconds_left: float = INF
var _pulse_time: float = 0.0


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5 + offset)
	pivot_offset = size * 0.5 + offset


## [param seconds_left] of [param total]: the sand left on top, the warning in the last [member warning_seconds].
func set_time(seconds_left: float, total: float) -> void:
	_seconds_left = maxf(seconds_left, 0.0)
	_ratio = clampf(seconds_left / total, 0.0, 1.0) if total > 0.0 else 0.0
	queue_redraw()


## Share of the sand still on top, 1 full to 0 empty.
func ratio() -> float:
	return _ratio


## True while the last seconds are running (red sand, pulse).
func is_warning() -> bool:
	return _seconds_left <= warning_seconds and _ratio > 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if is_warning():
		_pulse_time += delta
		var wave: float = 0.5 + 0.5 * sin(_pulse_time * TAU * pulse_speed)
		scale = Vector2.ONE * (1.0 + pulse_scale * wave)
	elif scale != Vector2.ONE:
		_pulse_time = 0.0
		scale = Vector2.ONE


func _draw() -> void:
	draw_set_transform(offset)
	var w: float = size.x
	var h: float = size.y
	var cap: float = h * 0.09
	var inset: float = w * 0.12
	var top: float = cap
	var bottom: float = h - cap
	var mid: float = (top + bottom) * 0.5
	var bulb: float = mid - top
	var left: float = inset
	var right: float = w - inset
	var cx: float = w * 0.5
	var neck: float = (right - left) * neck_ratio * 0.5
	var sand: Color = warning_color if is_warning() else sand_color
	# Glass.
	var glass := PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(cx + neck, mid),
			Vector2(right, bottom), Vector2(left, bottom), Vector2(cx - neck, mid)])
	draw_colored_polygon(glass, glass_color)
	# Top sand: the bulb narrows to the neck, the level sinks towards it as time runs out.
	if _ratio > 0.0:
		# The bulb is a triangle: its sand area grows with the square of the height, so the level follows sqrt.
		var height: float = sqrt(_ratio)
		var level: float = mid - bulb * height
		var half: float = lerpf(neck, (right - left) * 0.5, height)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - half, level), Vector2(cx + half, level),
				Vector2(cx + neck, mid), Vector2(cx - neck, mid)]), sand)
	# Bottom sand: a pile that rises from the base.
	var filled: float = 1.0 - _ratio
	if filled > 0.0:
		var pile: float = bulb * filled
		var half_base: float = (right - left) * 0.5
		var half_top: float = lerpf(half_base, neck, filled)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - half_base, bottom), Vector2(cx + half_base, bottom),
				Vector2(cx + half_top, bottom - pile * 0.8), Vector2(cx, bottom - pile),
				Vector2(cx - half_top, bottom - pile * 0.8)]), sand)
	# The falling stream while sand is left on top.
	if _ratio > 0.0 and filled < 1.0:
		draw_line(Vector2(cx, mid), Vector2(cx, bottom - bulb * filled), sand, maxf(w * 0.035, 1.5))
	# Glass edge.
	var edge := glass.duplicate()
	edge.append(glass[0])
	draw_polyline(edge, glass_edge_color, maxf(w * 0.03, 1.5), true)
	# Wooden caps and posts.
	var post: float = w * 0.06
	draw_rect(Rect2(inset * 0.4, top - post * 0.2, post, bottom - top + post * 0.4), frame_color)
	draw_rect(Rect2(w - inset * 0.4 - post, top - post * 0.2, post, bottom - top + post * 0.4), frame_color)
	for y: float in [0.0, h - cap]:
		var rect := Rect2(0.0, y, w, cap)
		draw_rect(rect, frame_color)
		draw_rect(rect, frame_edge_color, false, maxf(w * 0.025, 1.0))
