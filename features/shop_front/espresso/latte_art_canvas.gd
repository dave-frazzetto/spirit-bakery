@tool
class_name LatteArtCanvas
extends Control
## The latte art step of the espresso mini game (PRD cafe-and-popularity FR-25, FR-27; stage 4, unscored): the
## cappuccino's top seen from above, where the player drags (mouse or finger, touch arrives as emulated mouse events)
## to draw foam lines. Purely visual: nothing is measured or reported, the overlay's Confirm button ends the step.

## The foam strokes drawn so far, in local pixels.
var _strokes: Array[PackedVector2Array] = []
var _drawing: bool = false
var _batch := PixelBatch.new()

@export_group("Look")
@export var rim_colour: String = "Witch white base"
@export var crema_colour: String = "Bakery warm shadow"
@export var milk_colour: String = "Bakery warm base"
@export var foam_colour: String = "Witch white light"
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
	_batch.add_disc(c, r + 10.0, PixelBatch.colour(rim_colour))
	_batch.add_disc(c, r, PixelBatch.colour(crema_colour))
	_batch.add_disc(c, r * 0.62, PixelBatch.colour(milk_colour))
	for stroke: PackedVector2Array in _strokes:
		if stroke.size() == 1:
			_batch.add_disc(stroke[0], stroke_width * 0.5, PixelBatch.colour(foam_colour))
		else:
			_batch.add_polyline(stroke, PixelBatch.colour(foam_colour), roundi(stroke_width / PixelBatch.PIXEL))
			_batch.add_disc(stroke[0], stroke_width * 0.5, PixelBatch.colour(foam_colour))
			_batch.add_disc(stroke[stroke.size() - 1], stroke_width * 0.5, PixelBatch.colour(foam_colour))
	_batch.draw_on(self)
