@tool
class_name LatteArtCanvas
extends Control
## The latte art step of the espresso mini game (PRD cafe-and-popularity FR-25, FR-27; stage 4, unscored): the
## cappuccino's top seen from above, where the player drags (mouse or finger, touch arrives as emulated mouse events)
## to draw foam lines. Purely visual: nothing is measured or reported, the overlay's Confirm button ends the step.

## The foam strokes drawn so far, in local pixels.
var _strokes: Array[PackedVector2Array] = []
var _drawing: bool = false

@export_group("Look")
@export var rim_color: Color = Color(0.97, 0.95, 0.9)
@export var crema_color: Color = Color(0.62, 0.38, 0.18)
@export var milk_color: Color = Color(0.86, 0.72, 0.52)
@export var foam_color: Color = Color(1, 0.98, 0.92)
@export_range(1.0, 40.0, 0.5) var stroke_width: float = 12.0
## Pixels the pointer must move before a new point is added to a stroke.
@export_range(1.0, 30.0, 0.5) var min_step: float = 4.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS


## Wipes the drawing (a new cup).
func clear() -> void:
	_strokes.clear()
	_drawing = false
	queue_redraw()


## Draws at [param at] (local) as a finger would: [param new_stroke] starts a stroke (the onboarding demo).
func add_point(at: Vector2, new_stroke: bool) -> void:
	if new_stroke or _strokes.is_empty():
		_strokes.append(PackedVector2Array([at]))
	else:
		var stroke: PackedVector2Array = _strokes[-1]
		stroke.append(at)
		_strokes[-1] = stroke
	queue_redraw()


func stroke_count() -> int:
	return _strokes.size()


func _centre() -> Vector2:
	return size * 0.5


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 * 0.92


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and button.position.distance_to(_centre()) <= _radius():
			_drawing = true
			_strokes.append(PackedVector2Array([button.position]))
			queue_redraw()
		elif not button.pressed:
			_drawing = false
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _drawing and not _strokes.is_empty():
		var at: Vector2 = motion.position
		var off: Vector2 = at - _centre()
		var limit: float = _radius() - stroke_width * 0.5
		if off.length() > limit:
			at = _centre() + off.normalized() * limit
		var stroke: PackedVector2Array = _strokes[-1]
		if stroke[stroke.size() - 1].distance_to(at) >= min_step:
			stroke.append(at)
			_strokes[-1] = stroke
			queue_redraw()
		accept_event()


func _draw() -> void:
	var c: Vector2 = _centre()
	var r: float = _radius()
	draw_circle(c, r + 10.0, rim_color)
	draw_circle(c, r, crema_color)
	draw_circle(c, r * 0.62, milk_color)
	for stroke: PackedVector2Array in _strokes:
		if stroke.size() == 1:
			draw_circle(stroke[0], stroke_width * 0.5, foam_color)
		else:
			draw_polyline(stroke, foam_color, stroke_width, true)
			draw_circle(stroke[0], stroke_width * 0.5, foam_color)
			draw_circle(stroke[stroke.size() - 1], stroke_width * 0.5, foam_color)
