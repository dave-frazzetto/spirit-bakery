class_name TimingBarView
extends Control
## Draws one Pastry Time timing bar (PRD pastry-time-timing-bar): its zones from the recipe's [TimingBarData]
## (normal, Good, Perfect in gold, Good, Jinxed in red, normal) and the pointer, a little spoon. Purely visual: the
## scene moves the pointer with [method set_pointer] from [method TimingBar.pointer_at]; [method mark] freezes it
## where the press landed with a flash of the zone's colour.

@export var frame_color: Color = Color(0.1, 0.06, 0.24, 0.95)
@export var normal_color: Color = Color(0.32, 0.25, 0.52)
@export var good_color: Color = Color(0.55, 0.82, 0.55)
@export var perfect_color: Color = Color(1.0, 0.83, 0.3)
@export var jinxed_color: Color = Color(0.9, 0.2, 0.25)
@export var pointer_color: Color = Color(0.97, 0.95, 1.0)
@export var pointer_outline: Color = Color(0.1, 0.05, 0.22)
## Frame around the bar, in pixels.
@export_range(0.0, 20.0) var frame_px: float = 6.0
## How far the spoon reaches above and below the bar, in pixels.
@export_range(0.0, 80.0) var pointer_overhang_px: float = 22.0

var _bar: TimingBarData
var _pointer: float = 0.0
var _flash: float = 0.0
var _flash_color: Color = Color.WHITE
var _flash_tween: Tween


func setup(bar: TimingBarData) -> void:
	_bar = bar
	_pointer = 0.0
	_flash = 0.0
	queue_redraw()


func set_pointer(position: float) -> void:
	_pointer = clampf(position, 0.0, 1.0)
	queue_redraw()


func pointer() -> float:
	return _pointer


## The colour of [param zone] on the bar.
func zone_color(zone: TimingBarData.Zone) -> Color:
	match zone:
		TimingBarData.Zone.GOOD:
			return good_color
		TimingBarData.Zone.PERFECT:
			return perfect_color
		TimingBarData.Zone.JINXED:
			return jinxed_color
	return normal_color


## Freezes the pointer at [param position] and flashes the bar in [param zone]'s colour.
func mark(position: float, zone: TimingBarData.Zone) -> void:
	set_pointer(position)
	_flash_color = zone_color(zone)
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.6)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	var inner := Rect2(Vector2(frame_px, frame_px), size - Vector2(frame_px, frame_px) * 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), frame_color)
	draw_rect(inner, normal_color)
	if _bar != null:
		for zone: Array in _bar.zones():
			var x0: float = inner.position.x + inner.size.x * float(zone[0])
			var x1: float = inner.position.x + inner.size.x * float(zone[1])
			draw_rect(Rect2(x0, inner.position.y, x1 - x0, inner.size.y), zone_color(zone[2] as TimingBarData.Zone))
	if _flash > 0.0:
		var glow: Color = _flash_color
		glow.a = 0.55 * _flash
		draw_rect(Rect2(Vector2.ZERO, size).grow(10.0 * _flash), glow, false, 8.0 * _flash)
	# The spoon: a handle across the bar with a round bowl on top.
	var x: float = inner.position.x + inner.size.x * _pointer
	var top := Vector2(x, -pointer_overhang_px)
	var bottom := Vector2(x, size.y + pointer_overhang_px * 0.6)
	draw_line(top, bottom, pointer_outline, 12.0)
	draw_line(top, bottom, pointer_color, 6.0)
	draw_circle(top, 15.0, pointer_outline)
	draw_circle(top, 11.0, pointer_color)
