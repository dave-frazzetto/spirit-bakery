@tool
class_name HudIcon
extends Control
## A small code-drawn HUD glyph (placeholder art): the heart left of the health bar, the ankh left of Obi's EXP
## bar. Real art later: replace the drawing with a TextureRect.

enum Shape { HEART, ANKH }

@export var shape: Shape = Shape.HEART:
	set(value):
		shape = value
		queue_redraw()
@export var fill_color: Color = Color(0.9, 0.25, 0.3):
	set(value):
		fill_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.1, 0.05, 0.08)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match shape:
		Shape.HEART:
			_draw_heart()
		Shape.ANKH:
			_draw_ankh()


func _draw_heart() -> void:
	var w: float = size.x
	var h: float = size.y
	var r: float = w * 0.26
	var lobes: Array[Vector2] = [Vector2(w * 0.5 - r * 0.92, h * 0.36), Vector2(w * 0.5 + r * 0.92, h * 0.36)]
	var tip := PackedVector2Array([Vector2(w * 0.5 - r * 1.9, h * 0.42), Vector2(w * 0.5 + r * 1.9, h * 0.42),
			Vector2(w * 0.5, h * 0.92)])
	var grown := PackedVector2Array([Vector2(w * 0.5 - r * 1.9 - 3.0, h * 0.4), Vector2(w * 0.5 + r * 1.9 + 3.0, h * 0.4),
			Vector2(w * 0.5, h * 0.92 + 4.0)])
	for c: Vector2 in lobes:
		draw_circle(c, r + 3.0, outline_color)
	draw_colored_polygon(grown, outline_color)
	for c: Vector2 in lobes:
		draw_circle(c, r, fill_color)
	draw_colored_polygon(tip, fill_color)
	draw_circle(lobes[0] + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, 0.5))


func _draw_ankh() -> void:
	var w: float = size.x
	var h: float = size.y
	var loop_center := Vector2(w * 0.5, h * 0.24)
	var loop_r := Vector2(w * 0.2, h * 0.18)
	var t: float = maxf(w * 0.13, 3.0)
	for pass_i: int in 2:
		var col: Color = outline_color if pass_i == 0 else fill_color
		var grow: float = 3.0 if pass_i == 0 else 0.0
		var points := PackedVector2Array()
		for i: int in 33:
			var a: float = TAU * i / 32.0
			points.append(loop_center + Vector2(cos(a) * loop_r.x, sin(a) * loop_r.y))
		draw_polyline(points, col, t + grow * 2.0, true)
		draw_rect(Rect2(w * 0.5 - t * 0.5 - grow, h * 0.4 - grow, t + grow * 2.0, h * 0.56 + grow * 2.0), col)
		draw_rect(Rect2(w * 0.12 - grow, h * 0.46 - grow, w * 0.76 + grow * 2.0, t + grow * 2.0), col)
