@tool
class_name LatteArtCanvas
extends Control
## The latte art step of the espresso mini game (PRD cafe-and-popularity FR-25, FR-27; stage 4, unscored): the
## cappuccino's top seen from above, where the player drags (mouse or finger, touch arrives as emulated mouse events)
## to draw foam lines. Purely visual: nothing is measured or reported, the overlay's Confirm button ends the step.
## The cup and its foam are one small picture, and a new point only adds its own bit of line to it, so a full cup costs no
## more to draw on than an empty one.

var _stroke_count: int = 0
## Where the newest stroke ends, in local pixels.
var _last := Vector2.ZERO
var _drawing: bool = false
## One pixel per drawn pixel; null until the cup is first drawn.
var _picture: Image
var _texture: ImageTexture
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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(clear)


## Wipes the drawing (a new cup).
func clear() -> void:
	_stroke_count = 0
	_drawing = false
	_picture = null
	queue_redraw()


## Draws at [param at] (local) as a finger would: [param new_stroke] starts a stroke (the onboarding demo).
func add_point(at: Vector2, new_stroke: bool) -> void:
	if _picture == null:
		_pour()
	if new_stroke or _stroke_count == 0:
		_stroke_count += 1
		_add_foam_dot(at)
	else:
		_batch.add_line(_last, at, PixelBatch.colour(foam_colour), roundi(stroke_width / PixelBatch.PIXEL))
		_batch.stamp_on(_picture)
	_last = at
	queue_redraw()


func stroke_count() -> int:
	return _stroke_count


func _centre() -> Vector2:
	return size * 0.5


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 * 0.92


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and button.position.distance_to(_centre()) <= _radius():
			_drawing = true
			add_point(button.position, true)
		elif not button.pressed and _drawing:
			_drawing = false
			if _stroke_count > 0:
				_add_foam_dot(_last)
				queue_redraw()
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _drawing and _stroke_count > 0:
		var at: Vector2 = motion.position
		var off: Vector2 = at - _centre()
		var limit: float = _radius() - stroke_width * 0.5
		if off.length() > limit:
			at = _centre() + off.normalized() * limit
		if _last.distance_to(at) >= min_step:
			add_point(at, false)
		accept_event()


func _draw() -> void:
	if _picture == null:
		_pour()
	# Once a frame, however many points came in since the last one.
	if _texture == null or _texture.get_size() != Vector2(_picture.get_size()):
		_texture = ImageTexture.create_from_image(_picture)
	else:
		_texture.update(_picture)
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, Vector2(_picture.get_size()) * PixelBatch.PIXEL), false)


## A new picture with the cup and no foam.
func _pour() -> void:
	var pixels := Vector2i((size / PixelBatch.PIXEL).ceil()).maxi(1)
	_picture = Image.create_empty(pixels.x, pixels.y, false, Image.FORMAT_RGBA8)
	var c: Vector2 = _centre()
	var r: float = _radius()
	_batch.add_disc(c, r + 10.0, PixelBatch.colour(rim_colour))
	_batch.add_disc(c, r, PixelBatch.colour(crema_colour))
	_batch.add_disc(c, r * 0.62, PixelBatch.colour(milk_colour))
	_batch.stamp_on(_picture)


## The round end of a stroke.
func _add_foam_dot(at: Vector2) -> void:
	_batch.add_disc(at, stroke_width * 0.5, PixelBatch.colour(foam_colour))
	_batch.stamp_on(_picture)
