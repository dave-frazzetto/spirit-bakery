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

## Redraws per second of the smoke.
const SMOKE_FRAMES := 15.0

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
		set_process(scalded and ruined)
		queue_redraw()
## Ruined by heat rather than by overfilling: a scorched brown milk with smoke over the jug (otherwise a ruined jug
## shows milk overflowing the rim).
@export var scalded: bool = false:
	set(value):
		scalded = value
		set_process(scalded and ruined)
		queue_redraw()
## False while the jug must stay put (pouring, steaming, no steamer).
@export var draggable: bool = true

@export_group("Look")
@export var steel_colour: String = "Dungeon cold light"
@export var steel_shade_colour: String = "Dungeon cold base"
@export var milk_colour: String = "Witch white base"
@export var warm_milk_colour: String = "Bakery warm light"
@export var foam_colour: String = "Witch white light"
@export var ruined_colour: String = "Witch white base"
@export var scalded_colour: String = "Bakery warm shadow"
## Scale of the jug while it is held.
@export_range(1.0, 1.5, 0.01) var held_scale: float = 1.0

var _dragging: bool = false
var _grab: Vector2 = Vector2.ZERO
var _smoke_time: float = 0.0
var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	set_process(scalded and ruined)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_dragging = false
			scale = Vector2.ONE)


func _process(delta: float) -> void:
	# Smoke in hard pixels moves in steps, so it is drawn again only then.
	var before: int = floori(_smoke_time * SMOKE_FRAMES)
	_smoke_time += delta
	if floori(_smoke_time * SMOKE_FRAMES) != before:
		queue_redraw()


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
	_batch.add_polygon(body, PixelBatch.colour(steel_shade_colour))
	if fill > 0.0:
		var milk: Color = PixelBatch.colour(warm_milk_colour) if warmth >= 0.5 else PixelBatch.colour(milk_colour)
		if ruined:
			milk = PixelBatch.colour(scalded_colour) if scalded else PixelBatch.colour(ruined_colour)
		_batch.add_polygon(_band(0.0, fill), milk)
		if foamed:
			_batch.add_polygon(_band(maxf(fill - 0.12, 0.0), fill), PixelBatch.colour(foam_colour))
	# A steel front band so the jug reads as metal with a window of milk.
	_batch.add_polygon(_band(0.0, 0.08), PixelBatch.colour(steel_colour))
	# Spout and handle.
	_batch.add_polygon(PackedVector2Array([body[0], Vector2(w * 0.02, h * 0.02), Vector2(w * 0.24, h * 0.2)]),
			PixelBatch.colour(steel_colour))
	_batch.add_pie(Vector2(w * 0.8, h * 0.45), w * 0.2, -PI * 0.45, PI * 0.45, PixelBatch.colour(steel_colour), PixelBatch.PIXEL * 2.0)
	if ruined and not scalded:
		# Milk overflowing the rim, running down both sides into a puddle.
		var milk_w: float = PixelBatch.PIXEL * 2.0
		_batch.add_disc(Vector2(w * 0.46, h * 0.08), w * 0.22, PixelBatch.colour(ruined_colour))
		_batch.add_line(Vector2(w * 0.2, h * 0.08), Vector2(w * 0.12, h * 0.8), PixelBatch.colour(ruined_colour), 2)
		_batch.add_line(Vector2(w * 0.72, h * 0.08), Vector2(w * 0.8, h * 0.62), PixelBatch.colour(ruined_colour), 2)
		_batch.add_disc(Vector2(w * 0.12, h * 0.8), milk_w * 0.7, PixelBatch.colour(ruined_colour))
		_batch.add_rect(Rect2(Vector2(-w * 0.05, h * 0.95), Vector2(w * 0.9, h * 0.05)), PixelBatch.colour(ruined_colour))
	elif ruined:
		# Smoke curling up from the scorched milk.
		for i: int in 3:
			var t: float = fmod(_smoke_time * 0.6 + float(i) / 3.0, 1.0)
			var at := Vector2(w * (0.3 + 0.18 * float(i)) + sin(t * TAU + float(i)) * w * 0.06, h * 0.05 - t * h * 0.45)
			_batch.add_disc(at, w * (0.08 + 0.1 * t), PixelBatch.colour("Neutral shadow", 0.75 if t < 0.5 else 0.4))
	var outline := body.duplicate()
	outline.append(body[0])
	_batch.add_polyline(outline, PixelBatch.colour("Witch white base"), 1)
	_batch.draw_on(self)
