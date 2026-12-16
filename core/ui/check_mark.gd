@tool
class_name CheckMark
extends Control
## A drawn tick (ok) or cross (not ok) for the kitchen's checks (orders board, day summary). Drawn, not a font
## glyph, so it renders on the web too.

@export var ok: bool = true:
	set(value):
		ok = value
		queue_redraw()
@export var ok_color: Color = Color(0.55, 0.95, 0.5):
	set(value):
		ok_color = value
		queue_redraw()
@export var fail_color: Color = Color(1.0, 0.45, 0.4):
	set(value):
		fail_color = value
		queue_redraw()
@export_range(1.0, 8.0, 0.5) var line_width: float = 3.5:
	set(value):
		line_width = value
		queue_redraw()


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var o: Vector2 = (size - Vector2(s, s)) * 0.5
	if ok:
		draw_polyline(PackedVector2Array([o + Vector2(0.12, 0.55) * s, o + Vector2(0.4, 0.82) * s,
				o + Vector2(0.9, 0.2) * s]), ok_color, line_width, true)
	else:
		draw_line(o + Vector2(0.18, 0.18) * s, o + Vector2(0.82, 0.82) * s, fail_color, line_width, true)
		draw_line(o + Vector2(0.82, 0.18) * s, o + Vector2(0.18, 0.82) * s, fail_color, line_width, true)
