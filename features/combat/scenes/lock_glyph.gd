@tool
class_name LockGlyph
extends Control
## A small padlock drawn in code (placeholder art): the LOCKED Moonlight of the reserve meter, beside its number and on
## the silver zone of the bar ([MoonlightMeter]). [method draw_lock] draws one on any canvas item.

@export var body_color: Color = Color(0.82, 0.84, 0.88):
	set(value):
		body_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.08, 0.07, 0.12, 0.95):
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


## Draws a padlock filling the square [param rect] on [param canvas]: a shackle arc over a body with a keyhole.
static func draw_lock(canvas: CanvasItem, rect: Rect2, body: Color, outline: Color) -> void:
	var s: float = minf(rect.size.x, rect.size.y)
	var o: Vector2 = rect.position + (rect.size - Vector2(s, s)) * 0.5
	var line: float = maxf(1.5, s * 0.14)
	var centre := Vector2(o.x + s * 0.5, o.y + s * 0.44)
	var radius: float = s * 0.22
	canvas.draw_arc(centre, radius, PI, TAU, 12, outline, line + 2.0, true)
	canvas.draw_arc(centre, radius, PI, TAU, 12, body, line, true)
	var body_rect := Rect2(o.x + s * 0.18, o.y + s * 0.44, s * 0.64, s * 0.5)
	canvas.draw_rect(body_rect.grow(1.0), outline)
	canvas.draw_rect(body_rect, body)
	canvas.draw_circle(body_rect.get_center() - Vector2(0.0, s * 0.04), maxf(1.0, s * 0.07), outline)
	canvas.draw_rect(Rect2(body_rect.get_center().x - maxf(0.5, s * 0.025), body_rect.get_center().y - s * 0.02,
			maxf(1.0, s * 0.05), s * 0.14), outline)
