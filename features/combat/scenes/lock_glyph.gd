@tool
class_name LockGlyph
extends Control
## A small padlock drawn in code, in hard pixels: the LOCKED Moonlight of the reserve meter, beside its number and on
## the silver zone of the bar ([MoonlightMeter]). [method draw_lock] draws one on any canvas item.

const ROWS: Array[String] = ["..###..", ".#...#.", ".#...#.", "#######", "#######", "###.###", "###.###", "#######"]

@export var body_color: Color = Color8(232, 230, 245):
	set(value):
		body_color = value
		queue_redraw()
@export var outline_color: Color = Color8(20, 16, 31):
	set(value):
		outline_color = value
		queue_redraw()


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	draw_lock(self, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), body_color, outline_color)


## The lock over a meter whose resource cannot be spent now: the bar [param rect] is veiled and a big red padlock, wider
## than the bar, hangs over its middle (never to be mixed up with the small silver one of LOCKED Moonlight).
static func draw_spend_lock(canvas: CanvasItem, rect: Rect2, body: Color, outline: Color) -> void:
	canvas.draw_rect(rect, Color(outline, 0.6))
	var side: float = minf(maxf(rect.size.x * 2.4, 72.0), rect.size.y)
	draw_lock(canvas, Rect2(rect.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), body, outline)


## Draws a padlock in the middle of [param rect] on [param canvas], as large as fits in whole steps of the UI's pixels (half
## ones where there is no room for that), with an outline of one pixel (none when [param outline] is clear).
static func draw_lock(canvas: CanvasItem, rect: Rect2, body: Color, outline: Color) -> void:
	var fits: float = floorf(minf(rect.size.x / 9.0, rect.size.y / 10.0) / 4.0) * 4.0
	var pixel: float = fits if fits >= 4.0 else 2.0
	var from: Vector2 = (rect.get_center() - Vector2(7.0, 8.0) * pixel * 0.5).round()
	if outline.a > 0.0:
		for step: Vector2 in [Vector2(-pixel, 0.0), Vector2(pixel, 0.0), Vector2(0.0, -pixel), Vector2(0.0, pixel)]:
			_draw_rows(canvas, from + step, pixel, outline)
	_draw_rows(canvas, from, pixel, body)


static func _draw_rows(canvas: CanvasItem, from: Vector2, pixel: float, color: Color) -> void:
	for y: int in ROWS.size():
		var start: int = -1
		for x: int in ROWS[y].length() + 1:
			var on: bool = x < ROWS[y].length() and ROWS[y][x] == "#"
			if on and start < 0:
				start = x
			elif not on and start >= 0:
				canvas.draw_rect(Rect2(from + Vector2(start, y) * pixel, Vector2(x - start, 1.0) * pixel), color)
				start = -1
