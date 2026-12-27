class_name BakeGauge
extends Control
## One of Pastry Time's two vertical gauges (SDD 14, "The scene"): a column from 0 (bottom) to 100 (top) with the
## recipe's zone green (good), its jinx area red (danger, above or below the zone), the rest dim, and a white marker at
## the level. A
## meter reads the universal way; the cauldron's jinx is red smoke too (ADR red-marks-the-parasite-and-danger). Used twice (Heat and
## Stir); [member bulb] makes the Heat one a thermometer. Purely visual: the scene gives it the zone with [method set_bake],
## moves it with [method set_level] and shakes it with [method set_trouble] while it is the one in the jinx range.

## The name under the column.
@export var title: String = "Heat":
	set(value):
		title = value
		if _title != null:
			_title.text = value

## Draws a thermometer's bulb at the foot of the column.
@export var bulb: bool = false:
	set(value):
		bulb = value
		queue_redraw()

@export_group("Trouble")
## How far the gauge shakes sideways, in pixels, as the jinx starts and when it is about to take.
@export_range(0.0, 60.0) var shake_min_px: float = 3.0
@export_range(0.0, 60.0) var shake_max_px: float = 13.0
## Shakes per second.
@export_range(1.0, 40.0) var shake_hz: float = 17.0
## Red flashes per second of the jinx range and the halo round the column.
@export_range(0.5, 12.0) var pulse_hz: float = 4.0
## How far the red halo reaches past the column at the top of a flash, in pixels.
@export_range(0.0, 40.0) var halo_px: float = 14.0

@export_group("Colours")
# Every colour is one of concept_art/color_palette/spirit-bakery.gpl.
## The bulb of a thermometer: the fire under it (moonlight yellow shadow), never red, which means danger here.
@export var bulb_color: Color = Color(0.878, 0.604, 0.122)
## Neutral dark.
@export var frame_color: Color = Color(0.078, 0.063, 0.122)
## Outside the zone and the jinx area: nothing happens (neutral shadow).
@export var low_color: Color = Color(0.227, 0.208, 0.278)
## The zone: good (Green base).
@export var zone_color: Color = Color(0.561, 0.851, 0.169)
## The jinx area: danger (Parasite red base).
@export var jinx_color: Color = Color(0.878, 0.251, 0.227)
## What the jinx range flashes to while in trouble (Parasite red light).
@export var pulse_color: Color = Color(1.0, 0.541, 0.4)
## The halo round the column while in trouble (Parasite red base).
@export var halo_color: Color = Color(0.878, 0.251, 0.227)
## Witch white light.
@export var marker_color: Color = Color(1.0, 1.0, 1.0)
## Neutral dark.
@export var marker_outline_color: Color = Color(0.078, 0.063, 0.122)

@export_group("Shape")
## Frame around the column, in pixels.
@export_range(0.0, 20.0) var frame_px: float = 6.0
## Height kept under the column for the title, in pixels.
@export_range(0.0, 120.0) var title_px: float = 56.0
## How far the marker reaches past each side of the column, in pixels.
@export_range(0.0, 60.0) var marker_overhang_px: float = 14.0

@onready var _title: Label = %Title

var _zone := Vector2(40.0, 80.0)
var _jinx := Vector2(80.0, 100.0)
var _level: float = 0.0
var _trouble: bool = false
var _strength: float = 0.0
var _time: float = 0.0
var _offset: float = 0.0


func _ready() -> void:
	_title.text = title
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	_offset = sin(_time * TAU * shake_hz) * lerpf(shake_min_px, shake_max_px, _strength)
	_title.position.x = _title_x() + _offset
	queue_redraw()


## Shakes and flashes red while [param on]; [param strength] is how full the jinx is (0..1).
func set_trouble(on: bool, strength: float = 0.0) -> void:
	_strength = clampf(strength, 0.0, 1.0)
	if on == _trouble:
		return
	_trouble = on
	set_process(on)
	if not on:
		_offset = 0.0
		_title.position.x = _title_x()
		queue_redraw()


func is_in_trouble() -> bool:
	return _trouble


func _title_x() -> float:
	return (size.x - _title.size.x) * 0.5


## The zone and the jinx area, each as (start, end), 0..100.
func set_bake(zone: Vector2, jinx: Vector2) -> void:
	_zone = zone
	_jinx = jinx
	queue_redraw()


func set_level(level: float) -> void:
	_level = clampf(level, 0.0, CauldronBakeData.LEVEL_MAX)
	queue_redraw()


func level() -> float:
	return _level


func _draw() -> void:
	draw_set_transform(Vector2(_offset, 0.0))
	var bulb_r: float = size.x * 0.6
	var column := Rect2(0.0, 0.0, size.x, size.y - title_px - (bulb_r if bulb else 0.0))
	if bulb:
		var at := Vector2(size.x * 0.5, column.end.y + bulb_r * 0.55)
		draw_circle(at, bulb_r, frame_color)
		draw_circle(at, bulb_r - frame_px, bulb_color)
		draw_circle(at + Vector2(-bulb_r * 0.3, -bulb_r * 0.2), bulb_r * 0.16, Color(1, 1, 1, 0.5))
	var inner: Rect2 = column.grow(-frame_px)
	var pulse: float = 0.5 + 0.5 * sin(_time * TAU * pulse_hz) if _trouble else 0.0
	if _trouble:
		draw_rect(column.grow(halo_px * lerpf(0.5, 1.0, pulse)), Color(halo_color, lerpf(0.35, 0.8, pulse)))
	draw_rect(column, frame_color)
	draw_rect(inner, low_color)
	draw_rect(_band(inner, _jinx.x, _jinx.y), jinx_color.lerp(pulse_color, pulse))
	draw_rect(_band(inner, _zone.x, _zone.y), zone_color)
	var y: float = _y_of(inner, _level)
	var marker := Rect2(-marker_overhang_px, y - 6.0, size.x + marker_overhang_px * 2.0, 12.0)
	draw_rect(marker.grow(4.0), marker_outline_color)
	draw_rect(marker, marker_color)


func _y_of(inner: Rect2, at: float) -> float:
	return inner.end.y - inner.size.y * at / CauldronBakeData.LEVEL_MAX


func _band(inner: Rect2, from: float, to: float) -> Rect2:
	var top: float = _y_of(inner, to)
	return Rect2(inner.position.x, top, inner.size.x, _y_of(inner, from) - top)
