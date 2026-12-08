@tool
class_name CandleRow
extends Control
## A row of lit candles, one per night slot a recipe burns (PRD spell-book-planning FR-3). Placeholder art drawn in
## [method _draw]: wax, wick and flame, centred in the control. Set [member count]; the candles shrink to fit.

## Candles to draw.
@export_range(0, 24) var count: int = 1:
	set(value):
		count = maxi(value, 0)
		queue_redraw()
## Widest a candle gets, in pixels.
@export_range(4.0, 64.0, 1.0) var candle_width: float = 16.0:
	set(value):
		candle_width = value
		queue_redraw()
## Gap between candles as a fraction of a candle's width.
@export_range(0.0, 2.0, 0.05) var gap_ratio: float = 0.55:
	set(value):
		gap_ratio = value
		queue_redraw()
@export var wax_color: Color = Color(0.97, 0.92, 0.78):
	set(value):
		wax_color = value
		queue_redraw()
@export var wax_shade_color: Color = Color(0.78, 0.68, 0.5):
	set(value):
		wax_shade_color = value
		queue_redraw()
@export var wick_color: Color = Color(0.2, 0.12, 0.08):
	set(value):
		wick_color = value
		queue_redraw()
@export var flame_color: Color = Color(1.0, 0.6, 0.15):
	set(value):
		flame_color = value
		queue_redraw()
@export var flame_core_color: Color = Color(1.0, 0.93, 0.55):
	set(value):
		flame_core_color = value
		queue_redraw()
@export var halo_color: Color = Color(1.0, 0.8, 0.35, 0.22):
	set(value):
		halo_color = value
		queue_redraw()


func _draw() -> void:
	if count <= 0:
		return
	var w: float = minf(candle_width, size.x / (count + (count - 1) * gap_ratio))
	var gap: float = w * gap_ratio
	var total: float = count * w + (count - 1) * gap
	var x: float = (size.x - total) * 0.5
	var flame_h: float = minf(size.y * 0.32, w * 2.0)
	var top: float = flame_h + 4.0
	for i: int in count:
		# Candles step down a little left to right, like a candelabra row.
		var body_top: float = top + (i % 2) * size.y * 0.06
		var body := Rect2(x, body_top, w, size.y - body_top)
		draw_rect(body, wax_color)
		draw_rect(Rect2(x + w * 0.65, body_top, w * 0.35, body.size.y), wax_shade_color)
		draw_circle(Vector2(x + w * 0.3, body_top + 2.0), w * 0.18, wax_color.lightened(0.3))
		var wick := Vector2(x + w * 0.5, body_top)
		draw_line(wick, wick - Vector2(0.0, 4.0), wick_color, maxf(w * 0.12, 1.0))
		var base := wick - Vector2(0.0, 3.0)
		draw_circle(base - Vector2(0.0, flame_h * 0.45), flame_h * 0.6, halo_color)
		_flame(base, w * 0.38, flame_h, flame_color)
		_flame(base, w * 0.2, flame_h * 0.55, flame_core_color)
		x += w + gap


func _flame(base: Vector2, half_width: float, height: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-half_width, 0.0),
		base + Vector2(-half_width * 0.8, -height * 0.4),
		base + Vector2(0.0, -height),
		base + Vector2(half_width * 0.8, -height * 0.4),
		base + Vector2(half_width, 0.0),
		base + Vector2(0.0, half_width * 0.5),
	]), color)
