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
@export_range(0.0, 40.0, 4.0) var halo_px: float = 16.0

@export_group("Colours")
# Names of colours in concept_art/color_palette/spirit-bakery.gpl.
## The bulb of a thermometer: the fire under it, never red, which means danger here.
@export var bulb_colour: String = "Moonlight yellow shadow"
## Outside the zone and the jinx area: nothing happens.
@export var low_colour: String = "Neutral shadow"
## The zone: good.
@export var zone_colour: String = "Green base"
@export var zone_light_colour: String = "Green light"
## The jinx area: danger; what it flashes to while in trouble, which is also the halo round the column.
@export var jinx_colour: String = "Parasite red base"
@export var pulse_colour: String = "Parasite red light"
@export var marker_colour: String = "Witch white light"

@export_group("Shape")
## Frame around the column, in pixels: a dark line, brown, a dark line.
@export_range(0.0, 20.0, 4.0) var frame_px: float = 12.0
## Height kept under the column for the title, in pixels.
@export_range(0.0, 120.0) var title_px: float = 56.0
## How far the marker reaches past each side of the column, in pixels.
@export_range(0.0, 60.0, 4.0) var marker_overhang_px: float = 12.0

@onready var _title: Label = %Title

var _zone := Vector2(40.0, 80.0)
var _jinx := Vector2(80.0, 100.0)
var _level: float = 0.0
var _trouble: bool = false
var _strength: float = 0.0
var _time: float = 0.0
var _offset: float = 0.0
var _batch := PixelBatch.new()


func _ready() -> void:
	_title.text = title
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	_offset = PixelBatch.snap(sin(_time * TAU * shake_hz) * lerpf(shake_min_px, shake_max_px, _strength))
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
	var before: float = PixelBatch.snap(_y_of(_inner(), _level))
	_level = clampf(level, 0.0, CauldronBakeData.LEVEL_MAX)
	if PixelBatch.snap(_y_of(_inner(), _level)) != before:
		queue_redraw()


func level() -> float:
	return _level


func _bulb_radius() -> float:
	return PixelBatch.snap(size.x * 0.6)


func _column() -> Rect2:
	return Rect2(0.0, 0.0, size.x, PixelBatch.snap(size.y - title_px - (_bulb_radius() if bulb else 0.0)))


func _inner() -> Rect2:
	return _column().grow(-frame_px)


func _draw() -> void:
	draw_set_transform(Vector2(_offset, 0.0))
	var px: float = PixelBatch.PIXEL
	var dark: Color = PixelBatch.colour("Neutral dark")
	var column: Rect2 = _column()
	var inner: Rect2 = _inner()
	# Two hard steps, on and off, instead of a soft pulse.
	var flash: bool = _trouble and fposmod(_time * pulse_hz, 1.0) < 0.5
	if _trouble:
		_batch.add_rect(column.grow(halo_px if flash else halo_px * 0.5), PixelBatch.colour(jinx_colour, 0.7 if flash else 0.4))
	if bulb:
		var bulb_r: float = _bulb_radius()
		var at := Vector2(size.x * 0.5, PixelBatch.snap(column.end.y + bulb_r * 0.55))
		_batch.add_disc(at, bulb_r, dark)
		_batch.add_disc(at, bulb_r - px, PixelBatch.colour("Bakery warm base"))
		_batch.add_disc(at, bulb_r - px * 2.0, dark)
		_batch.add_disc(at, bulb_r - px * 3.0, PixelBatch.colour(bulb_colour))
		_batch.add_rect(Rect2(at + Vector2(-bulb_r * 0.45, -bulb_r * 0.3), Vector2(px, px) * 2.0), PixelBatch.colour("Moonlight yellow light"))
	_batch.add_rect(column, dark)
	_batch.add_rect(column.grow(-px), PixelBatch.colour("Bakery warm base"))
	_batch.add_rect(column.grow(-px * 2.0), dark)
	_batch.add_rect(inner, PixelBatch.colour(low_colour))
	_batch.add_rect(_band(inner, _jinx.x, _jinx.y), PixelBatch.colour(pulse_colour if flash else jinx_colour))
	var zone: Rect2 = _band(inner, _zone.x, _zone.y)
	_batch.add_rect(zone, PixelBatch.colour(zone_colour))
	_batch.add_rect(Rect2(zone.position, Vector2(px, zone.size.y)), PixelBatch.colour(zone_light_colour))
	var y: float = PixelBatch.snap(_y_of(inner, _level))
	var marker := Rect2(-marker_overhang_px, y - px, size.x + marker_overhang_px * 2.0, px * 2.0)
	_batch.add_rect(marker.grow(px), dark)
	_batch.add_rect(marker, PixelBatch.colour(marker_colour))
	_batch.draw_on(self)


func _y_of(inner: Rect2, at: float) -> float:
	return inner.end.y - inner.size.y * at / CauldronBakeData.LEVEL_MAX


func _band(inner: Rect2, from: float, to: float) -> Rect2:
	var top: float = _y_of(inner, to)
	return Rect2(inner.position.x, top, inner.size.x, _y_of(inner, from) - top)
