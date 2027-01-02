@tool
class_name EspressoCup
extends Control
## The cup of the espresso mini game (PRD cafe-and-popularity FR-24, FR-27): a glass cup on a saucer drawn in code,
## showing its grounds (a low layer for a single, a tall one for a double, with the shot count written under it) and
## the espresso rising while it pours. It drags itself with the mouse or a finger (touch reaches it as emulated mouse
## events, so both work the same): it follows the pointer while held and reports where it was let go with
## [signal released]; the overlay decides what the drop means and puts the cup back in its place. Presentation only.

## The player picked the cup up.
signal grabbed
## The player let the cup go; [param at] is the pointer's global position.
signal released(at: Vector2)

## Grinds in the cup: 0 none, 1 single, 2 double.
@export_range(0, 2) var grounds: int = 0:
	set(value):
		grounds = value
		queue_redraw()
## Espresso in the cup, 0 empty to 1 full.
@export_range(0.0, 1.0, 0.01) var fill: float = 0.0:
	set(value):
		fill = clampf(value, 0.0, 1.0)
		queue_redraw()
## Stage 4: steamed oat milk on the espresso (a cappuccino).
@export var milk: bool = false:
	set(value):
		milk = value
		queue_redraw()
## Text under the cup ("" for none).
@export var caption: String = "":
	set(value):
		caption = value
		queue_redraw()
## A drink nobody orders: a red cross over the cup (it belongs in the trash).
@export var rejected: bool = false:
	set(value):
		rejected = value
		queue_redraw()
## False while the cup must stay put (pouring, no cup).
@export var draggable: bool = true

@export_group("Look")
@export var rim_colour: String = "Witch white base"
@export var saucer_colour: String = "Earth light"
@export var grounds_colour: String = "Bakery warm shadow"
@export var grounds_speck_colour: String = "Bakery warm dark"
@export var espresso_colour: String = "Earth dark"
@export var crema_colour: String = "Bakery warm base"
@export var milk_colour: String = "Bakery warm light"
@export var foam_colour: String = "Witch white light"
## Share of the cup's inside height a single's grounds fill (a double fills twice as much).
@export_range(0.05, 0.5, 0.01) var single_grounds_height: float = 0.2
@export var rejected_colour: String = "Parasite red base"
@export var caption_colour: String = "Bakery warm light"
## Scale of the cup while it is held.
@export_range(1.0, 1.5, 0.01) var held_scale: float = 1.0

var _dragging: bool = false
var _grab: Vector2 = Vector2.ZERO
var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_dragging = false
			scale = Vector2.ONE)


func is_dragging() -> bool:
	return _dragging


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and draggable and not _dragging:
			_dragging = true
			_grab = button.global_position - global_position
			pivot_offset = size * 0.5
			scale = Vector2.ONE * held_scale
			accept_event()
			grabbed.emit()
		elif not button.pressed and _dragging:
			_dragging = false
			scale = Vector2.ONE
			accept_event()
			released.emit(button.global_position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		global_position = motion.global_position - _grab
		accept_event()


## The cup's inside (glass) as top-left, top-right, bottom-right, bottom-left, in local pixels.
func _body() -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	var top: float = h * 0.12
	var bottom: float = h * 0.74
	return PackedVector2Array([Vector2(w * 0.12, top), Vector2(w * 0.78, top), Vector2(w * 0.68, bottom),
			Vector2(w * 0.22, bottom)])


## The part of the body from [param from] to [param to] (shares of its height measured from the bottom).
func _band(from: float, to: float) -> PackedVector2Array:
	var b: PackedVector2Array = _body()
	var lower_l: Vector2 = b[3].lerp(b[0], from)
	var lower_r: Vector2 = b[2].lerp(b[1], from)
	var upper_l: Vector2 = b[3].lerp(b[0], to)
	var upper_r: Vector2 = b[2].lerp(b[1], to)
	return PackedVector2Array([upper_l, upper_r, lower_r, lower_l])


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var body: PackedVector2Array = _body()
	# Saucer.
	var saucer := Rect2(Vector2(w * 0.02, h * 0.73), Vector2(w * 0.9, h * 0.07))
	_batch.add_rect(saucer, PixelBatch.colour(saucer_colour))
	_batch.add_frame(saucer, PixelBatch.colour("Earth shadow"))
	# Glass.
	_batch.add_polygon(body, PixelBatch.colour("Witch white light", 0.3))
	var ground_top: float = 0.0
	if grounds > 0:
		ground_top = single_grounds_height * grounds
		_batch.add_polygon(_band(0.0, ground_top), PixelBatch.colour(grounds_colour))
		# A few specks so the grounds read as grounds.
		var band: PackedVector2Array = _band(0.0, ground_top)
		for i: int in 7 * grounds:
			var t: float = (float(i) + 0.5) / float(7 * grounds)
			var row: float = fmod(float(i) * 0.37, 1.0)
			var left: Vector2 = band[3].lerp(band[0], row)
			var right: Vector2 = band[2].lerp(band[1], row)
			_batch.add_disc(left.lerp(right, t), maxf(w * 0.018, 1.5), PixelBatch.colour(grounds_speck_colour))
	if fill > 0.0:
		var top: float = minf(ground_top + fill * (0.9 - ground_top), 0.9)
		_batch.add_polygon(_band(ground_top, top), PixelBatch.colour(espresso_colour))
		_batch.add_polygon(_band(maxf(top - 0.06, ground_top), top), PixelBatch.colour(crema_colour))
		if milk:
			var milk_from: float = ground_top + (top - ground_top) * 0.45
			_batch.add_polygon(_band(milk_from, top), PixelBatch.colour(milk_colour))
			_batch.add_polygon(_band(maxf(top - 0.1, milk_from), top), PixelBatch.colour(foam_colour))
	# Handle and rim.
	var handle_c := Vector2(w * 0.78, h * 0.4)
	_batch.add_pie(handle_c, w * 0.14, -PI * 0.45, PI * 0.45, PixelBatch.colour(rim_colour), PixelBatch.PIXEL * 2.0)
	var outline := body.duplicate()
	outline.append(body[0])
	_batch.add_polyline(outline, PixelBatch.colour(rim_colour), 2)
	if rejected:
		var c := Vector2(w * 0.82, h * 0.1)
		var r: float = PixelBatch.snap(w * 0.14)
		_batch.add_disc(c, r, PixelBatch.colour("Witch white light"))
		_batch.add_disc(c, r - PixelBatch.PIXEL, PixelBatch.colour(rejected_colour))
		var k: float = r * 0.45
		_batch.add_line(c + Vector2(-k, -k), c + Vector2(k, k), PixelBatch.colour("Witch white light"), 2)
		_batch.add_line(c + Vector2(-k, k), c + Vector2(k, -k), PixelBatch.colour("Witch white light"), 2)
	_batch.draw_on(self)
	if caption.is_empty():
		return
	var font: Font = get_theme_default_font()
	var text_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, TextStyle.px(TextStyle.Role.BODY)).x
	var at := Vector2((w - text_w) * 0.5, h * 0.82 + font.get_ascent(TextStyle.px(TextStyle.Role.BODY)))
	var line_h: float = font.get_height(TextStyle.px(TextStyle.Role.BODY))
	_batch.add_rect(Rect2(at.x - 12.0, h * 0.82 - 4.0, text_w + 24.0, line_h + 8.0), PixelBatch.colour("Neutral dark", 0.75))
	_batch.draw_on(self)
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TextStyle.px(TextStyle.Role.BODY), PixelBatch.colour(caption_colour))
