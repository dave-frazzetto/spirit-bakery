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
@export var glass_color: Color = Color(1, 1, 1, 0.3)
@export var rim_color: Color = Color(0.97, 0.95, 0.9)
@export var saucer_color: Color = Color(0.92, 0.88, 0.82)
@export var grounds_color: Color = Color(0.52, 0.33, 0.18)
@export var grounds_speck_color: Color = Color(0.24, 0.13, 0.06)
@export var espresso_color: Color = Color(0.25, 0.12, 0.05)
@export var crema_color: Color = Color(0.82, 0.56, 0.3)
@export var milk_color: Color = Color(0.86, 0.72, 0.52)
@export var foam_color: Color = Color(1, 0.98, 0.92)
## Share of the cup's inside height a single's grounds fill (a double fills twice as much).
@export_range(0.05, 0.5, 0.01) var single_grounds_height: float = 0.2
@export var rejected_color: Color = Color(0.85, 0.15, 0.12)
@export var caption_color: Color = Color(1, 0.93, 0.78)
@export var caption_back_color: Color = Color(0.1, 0.06, 0.04, 0.85)
## Scale of the cup while it is held.
@export_range(1.0, 1.5, 0.01) var held_scale: float = 1.08

var _dragging: bool = false
var _grab: Vector2 = Vector2.ZERO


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
	draw_rect(saucer, saucer_color)
	draw_rect(saucer, saucer_color.darkened(0.35), false, 2.0)
	# Glass.
	draw_colored_polygon(body, glass_color)
	var ground_top: float = 0.0
	if grounds > 0:
		ground_top = single_grounds_height * grounds
		draw_colored_polygon(_band(0.0, ground_top), grounds_color)
		# A few specks so the grounds read as grounds.
		var band: PackedVector2Array = _band(0.0, ground_top)
		for i: int in 7 * grounds:
			var t: float = (float(i) + 0.5) / float(7 * grounds)
			var row: float = fmod(float(i) * 0.37, 1.0)
			var left: Vector2 = band[3].lerp(band[0], row)
			var right: Vector2 = band[2].lerp(band[1], row)
			draw_circle(left.lerp(right, t), maxf(w * 0.018, 1.5), grounds_speck_color)
	if fill > 0.0:
		var top: float = minf(ground_top + fill * (0.9 - ground_top), 0.9)
		draw_colored_polygon(_band(ground_top, top), espresso_color)
		draw_colored_polygon(_band(maxf(top - 0.06, ground_top), top), crema_color)
		if milk:
			var milk_from: float = ground_top + (top - ground_top) * 0.45
			draw_colored_polygon(_band(milk_from, top), milk_color)
			draw_colored_polygon(_band(maxf(top - 0.1, milk_from), top), foam_color)
	# Handle and rim.
	var handle_c := Vector2(w * 0.78, h * 0.4)
	draw_arc(handle_c, w * 0.12, -PI * 0.45, PI * 0.45, 16, rim_color, maxf(w * 0.05, 3.0), true)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, rim_color, maxf(w * 0.035, 2.5), true)
	if rejected:
		var c := Vector2(w * 0.82, h * 0.1)
		var r: float = w * 0.14
		draw_circle(c, r, rejected_color)
		draw_arc(c, r, 0.0, TAU, 24, Color.WHITE, maxf(w * 0.02, 2.0), true)
		var k: float = r * 0.5
		draw_line(c + Vector2(-k, -k), c + Vector2(k, k), Color.WHITE, maxf(w * 0.035, 3.0), true)
		draw_line(c + Vector2(-k, k), c + Vector2(k, -k), Color.WHITE, maxf(w * 0.035, 3.0), true)
	if caption.is_empty():
		return
	var font: Font = get_theme_default_font()
	var text_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, TextStyle.px(TextStyle.Role.BODY)).x
	var at := Vector2((w - text_w) * 0.5, h * 0.82 + font.get_ascent(TextStyle.px(TextStyle.Role.BODY)))
	var pad := Vector2(10, 3)
	draw_rect(Rect2(Vector2(at.x, h * 0.82) - pad, Vector2(text_w, font.get_height(TextStyle.px(TextStyle.Role.BODY))) + pad * 2.0),
			caption_back_color)
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TextStyle.px(TextStyle.Role.BODY), caption_color)
