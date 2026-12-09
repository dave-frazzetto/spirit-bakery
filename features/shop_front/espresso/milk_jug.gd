@tool
class_name MilkJug
extends Control
## The milk jug of the espresso mini game (PRD cafe-and-popularity FR-25, FR-27; stage 4): a steel jug drawn in code
## showing its oat milk level, its foam once steamed and a spilled or scalded look once ruined. Like [EspressoCup] it
## drags itself with the mouse or a finger (touch arrives as emulated mouse events): it follows the pointer while
## held and reports where it was let go with [signal released]; the overlay decides what the drop means (pour onto
## the cup, the trash) and puts the jug back in its place. Presentation only.

## The player picked the jug up.
signal grabbed
## The player let the jug go; [param at] is the pointer's global position.
signal released(at: Vector2)

## Milk in the jug, 0 empty to 1 full.
@export_range(0.0, 1.0, 0.01) var fill: float = 0.0:
	set(value):
		fill = clampf(value, 0.0, 1.0)
		queue_redraw()
## Heat of the milk, 0 cold to 1 at the top of the target range (tints it warmer).
@export_range(0.0, 1.5, 0.01) var warmth: float = 0.0:
	set(value):
		warmth = value
		queue_redraw()
## Steamed: a foam cap on the milk.
@export var foamed: bool = false:
	set(value):
		foamed = value
		queue_redraw()
## Overfilled or scalded: milk runs down the side.
@export var ruined: bool = false:
	set(value):
		ruined = value
		queue_redraw()
## False while the jug must stay put (pouring, steaming, no steamer).
@export var draggable: bool = true

@export_group("Look")
@export var steel_color: Color = Color(0.74, 0.76, 0.8)
@export var steel_shade_color: Color = Color(0.5, 0.52, 0.57)
@export var milk_color: Color = Color(0.96, 0.94, 0.86)
@export var warm_milk_color: Color = Color(0.98, 0.88, 0.74)
@export var foam_color: Color = Color(1, 1, 0.97)
@export var ruined_color: Color = Color(0.86, 0.5, 0.35)
## Scale of the jug while it is held.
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


## The jug's inside as top-left, top-right, bottom-right, bottom-left (slightly wider at the bottom).
func _body() -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	return PackedVector2Array([Vector2(w * 0.2, h * 0.1), Vector2(w * 0.72, h * 0.1), Vector2(w * 0.78, h * 0.96),
			Vector2(w * 0.14, h * 0.96)])


func _band(from: float, to: float) -> PackedVector2Array:
	var b: PackedVector2Array = _body()
	return PackedVector2Array([b[3].lerp(b[0], to), b[2].lerp(b[1], to), b[2].lerp(b[1], from), b[3].lerp(b[0], from)])


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var body: PackedVector2Array = _body()
	draw_colored_polygon(body, steel_shade_color)
	if fill > 0.0:
		var milk: Color = ruined_color if ruined else milk_color.lerp(warm_milk_color, clampf(warmth, 0.0, 1.0))
		draw_colored_polygon(_band(0.0, fill), milk)
		if foamed:
			draw_colored_polygon(_band(maxf(fill - 0.12, 0.0), fill), foam_color)
	# A steel front band so the jug reads as metal with a window of milk.
	draw_colored_polygon(_band(0.0, 0.08), steel_color)
	# Spout and handle.
	draw_colored_polygon(PackedVector2Array([body[0], Vector2(w * 0.02, h * 0.02), Vector2(w * 0.24, h * 0.2)]),
			steel_color)
	draw_arc(Vector2(w * 0.8, h * 0.45), w * 0.16, -PI * 0.45, PI * 0.45, 16, steel_color, maxf(w * 0.07, 3.0), true)
	if ruined:
		# Milk running down the side.
		draw_line(Vector2(w * 0.25, h * 0.1), Vector2(w * 0.2, h * 0.7), ruined_color, maxf(w * 0.05, 3.0))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, steel_color.lightened(0.3), maxf(w * 0.03, 2.0), true)
